class_name Player
extends CharacterBody2D

const GameplayRules = preload("res://scripts/gameplay_rules.gd")
const WeaponLibraryScript = preload("res://scripts/weapon_library.gd")
const CombatResolverScript = preload("res://scripts/combat_resolver.gd")
const WeaponLoadoutScript = preload("res://scripts/weapon_loadout.gd")
const AimVisualsScript = preload("res://scripts/aim_visuals.gd")
const DashAfterimagePoolScript = preload("res://scripts/dash_afterimage_pool.gd")
const InventoryScript = preload("res://scripts/inventory.gd")
const WeaponFeedbackScript = preload("res://scripts/weapon_feedback.gd")

signal health_changed(current: int, maximum: int)
signal movement_status(dash_ready: bool, grip_ratio: float)
signal weapon_status_changed(status: Dictionary)
signal inventory_changed(snapshot: Dictionary)
signal inventory_visibility_changed(is_open: bool)
signal interaction_prompt_changed(prompt: String, is_visible: bool)
signal died

@export var max_health := 3
@export var run_speed := 360.0
@export var ground_acceleration := 2200.0
@export var ground_deceleration := 2600.0
@export var air_acceleration := 1250.0
@export var gravity := 1700.0
@export var jump_speed := 650.0
@export var wall_slide_speed := 140.0
@export var wall_pull_deceleration := 1500.0
@export var wall_pull_vertical_deceleration := 900.0
@export var dash_speed := 850.0
@export var dash_duration := 0.16
@export var max_air_jumps := 1
@export var double_jump_speed := 620.0
@export var hover_duration := 0.5
@export var hover_gravity_scale := 0.18
@export var hover_start_velocity := -80.0
@export var wall_jump_rearm_cooldown := 0.45
@export var max_wall_climb_jumps := 2
@export var aim_guide_range := 3400.0
@export var aim_center_deadzone := 32.0

var health := 3
var dashes_available := 1
var air_jumps_available := 1
var current_state := "airborne"
var aim_direction := Vector2.RIGHT
var facing := 1
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var dash_timer := 0.0
var hover_remaining := 0.5
var wall_jump_rearm_timer := 0.0
var wall_climb_jumps_remaining := 2
var dead := false
var weapon_ready := false
var weapon_definition: Dictionary = {}
var weapon_errors: Array[String] = []

var muzzle: Marker2D
var projectile_script := preload("res://scripts/projectile.gd")
var weapon_library
var weapon_runtime
var weapon_loadout
var combat_resolver
var aim_visuals
var dash_afterimage_pool
var aim_visual_context: Dictionary = {}
var queued_switch_direction := 0
var inventory
var inventory_open := false
var nearby_interactable: Node
var camera: Camera2D
var weapon_feedback
var weapon_audio: AudioStreamPlayer
var reload_audio: AudioStreamPlayer
var last_reload_sequence := 0

func _ready() -> void:
    health = max_health
    air_jumps_available = max_air_jumps
    wall_climb_jumps_remaining = max_wall_climb_jumps
    hover_remaining = hover_duration
    inventory = InventoryScript.new()
    inventory.changed.connect(_on_inventory_changed)
    add_to_group("player")
    z_index = 10
    collision_layer = 1
    collision_mask = 2 | 4 | 8
    _create_collision()
    _create_camera()
    weapon_feedback = WeaponFeedbackScript.new()
    weapon_feedback.name = "WeaponFeedback"
    add_child(weapon_feedback)
    weapon_feedback.configure(camera)
    _create_weapon_audio()
    muzzle = Marker2D.new()
    muzzle.name = "Muzzle"
    muzzle.position = Vector2(28, -4)
    add_child(muzzle)
    aim_visuals = AimVisualsScript.new()
    aim_visuals.name = "AimVisuals"
    add_child(aim_visuals)
    aim_visuals.configure(self, muzzle, aim_guide_range)
    dash_afterimage_pool = DashAfterimagePoolScript.new()
    dash_afterimage_pool.name = "DashAfterimagePool"
    add_child(dash_afterimage_pool)
    dash_afterimage_pool.configure(8, 8, 0.025, 20.0, 0.30)
    Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
    _load_weapon_library()
    health_changed.emit(health, max_health)
    movement_status.emit(true, 1.0)
    inventory_changed.emit(inventory.get_snapshot())
    inventory_visibility_changed.emit(false)
    queue_redraw()

func _create_collision() -> void:
    if get_node_or_null("CollisionShape2D") != null:
        return
    var shape_node := CollisionShape2D.new()
    shape_node.name = "CollisionShape2D"
    var capsule := CapsuleShape2D.new()
    capsule.radius = 15.0
    capsule.height = 48.0
    shape_node.shape = capsule
    add_child(shape_node)

func _create_camera() -> void:
    camera = get_node_or_null("Camera2D") as Camera2D
    if camera != null:
        return
    camera = Camera2D.new()
    camera.name = "Camera2D"
    camera.position = Vector2(155, -55)
    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = 7.0
    camera.limit_left = 0
    camera.limit_top = 0
    camera.limit_right = 3200
    camera.limit_bottom = 900
    add_child(camera)

func _create_weapon_audio() -> void:
    weapon_audio = get_node_or_null("WeaponAudio") as AudioStreamPlayer
    if weapon_audio == null:
        weapon_audio = AudioStreamPlayer.new()
        weapon_audio.name = "WeaponAudio"
        add_child(weapon_audio)
    reload_audio = get_node_or_null("ReloadAudio") as AudioStreamPlayer
    if reload_audio == null:
        reload_audio = AudioStreamPlayer.new()
        reload_audio.name = "ReloadAudio"
        add_child(reload_audio)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("toggle_backpack"):
        toggle_inventory()
        get_viewport().set_input_as_handled()
        return
    if event.is_action_pressed("interact") and not inventory_open:
        try_interact()
        get_viewport().set_input_as_handled()
        return
    if event.is_action_pressed("reset_level"):
        get_tree().reload_current_scene()
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        get_tree().quit()
    if event is InputEventMouseButton and event.pressed:
        if event.button_index == MOUSE_BUTTON_WHEEL_UP:
            request_weapon_switch(-1)
        elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
            request_weapon_switch(1)

func _process(delta: float) -> void:
    if weapon_ready:
        tick_weapon_system(delta)
    var mouse_world := get_global_mouse_position()
    refresh_aim_snapshot(mouse_world)
    if (
        weapon_ready
        and _is_shoot_input_active()
        and weapon_loadout != null
        and weapon_loadout.can_fire()
        and not inventory_open
        and GameplayRules.can_act(current_state, "shoot")
    ):
        _shoot()
    queue_redraw()

func _is_shoot_input_active() -> bool:
    if str(weapon_definition.get("fire_mode", "semi")) == "semi":
        return Input.is_action_just_pressed("shoot")
    return Input.is_action_pressed("shoot")

func _physics_process(delta: float) -> void:
    if inventory_open:
        current_state = "inventory"
        velocity = Vector2.ZERO
        if dash_afterimage_pool != null:
            dash_afterimage_pool.interrupt()
        _emit_status()
        return
    if dead or not weapon_ready:
        if dash_afterimage_pool != null:
            if dead:
                dash_afterimage_pool.clear_all()
            else:
                dash_afterimage_pool.interrupt()
        velocity = Vector2.ZERO
        return
    if Input.is_action_just_pressed("jump"):
        jump_buffer_timer = 0.10
    else:
        jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
    if is_on_floor():
        coyote_timer = 0.10
        dashes_available = 1
        air_jumps_available = max_air_jumps
        wall_climb_jumps_remaining = max_wall_climb_jumps
        hover_remaining = hover_duration
        wall_jump_rearm_timer = 0.0
    else:
        coyote_timer = maxf(0.0, coyote_timer - delta)

    if dash_timer > 0.0:
        dash_timer -= delta
        current_state = "dash"
        var continuing_dash_direction := signf(velocity.x)
        move_and_slide()
        push_collided_rigid_bodies(
            continuing_dash_direction,
            dash_speed,
            is_on_floor()
        )
        _update_dash_afterimages(delta, true)
        _emit_status()
        return
    _update_dash_afterimages(delta, false)

    var input_axis := Input.get_axis("move_left", "move_right")
    var wall_side := _wall_side()
    var pressing_wall := wall_side != 0 and signf(input_axis) == float(wall_side)
    var on_usable_wall := not is_on_floor() and pressing_wall
    if not on_usable_wall:
        wall_jump_rearm_timer = maxf(0.0, wall_jump_rearm_timer - delta)

    if Input.is_action_just_pressed("dash") and dashes_available > 0 and GameplayRules.can_act(current_state, "dash"):
        _start_dash(input_axis)
        var starting_dash_direction := signf(velocity.x)
        move_and_slide()
        push_collided_rigid_bodies(
            starting_dash_direction,
            dash_speed,
            is_on_floor()
        )
        _update_dash_afterimages(delta, true)
        _emit_status()
        return

    if on_usable_wall:
        apply_wall_pull(
            delta,
            wall_side,
            pressing_wall,
            jump_buffer_timer > 0.0,
            Input.is_action_pressed("jump")
        )
    else:
        current_state = "grounded" if is_on_floor() else "airborne"
        var acceleration := ground_acceleration if is_on_floor() else air_acceleration
        if absf(input_axis) > 0.01:
            velocity.x = move_toward(velocity.x, input_axis * run_speed, acceleration * delta)
            facing = 1 if input_axis > 0.0 else -1
        else:
            velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
        if not is_on_floor():
            var gravity_multiplier := (
                1.6
                if Input.is_action_pressed("move_down")
                else apply_air_hold(delta, Input.is_action_pressed("jump"))
            )
            velocity.y += gravity * gravity_multiplier * delta
        if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
            velocity.y = -jump_speed
            jump_buffer_timer = 0.0
            coyote_timer = 0.0
        elif jump_buffer_timer > 0.0 and try_double_jump(is_on_floor(), false):
            jump_buffer_timer = 0.0
        if Input.is_action_just_released("jump") and velocity.y < -180.0:
            velocity.y *= 0.48

    move_and_slide()
    push_collided_rigid_bodies(
        input_axis,
        absf(input_axis) * run_speed,
        is_on_floor()
    )
    if global_position.y > 980.0:
        _die()
    _emit_status()


func push_collided_rigid_bodies(
    requested_direction: float,
    requested_speed: float,
    is_grounded_now: bool
) -> int:
    if absf(requested_direction) < 0.01:
        return 0
    var pushed_count := 0
    var intended_direction := signf(requested_direction)
    for collision_index in get_slide_collision_count():
        var collision := get_slide_collision(collision_index)
        var collision_normal := collision.get_normal()
        if (
            absf(collision_normal.x) < 0.65
            or absf(collision_normal.y) > 0.65
        ):
            continue
        var push_direction := -signf(collision_normal.x)
        if push_direction != intended_direction:
            continue
        var collider: Object = collision.get_collider()
        if (
            collider is Node
            and collider.is_in_group("pushable_rigidbody")
            and collider.has_method("receive_character_push")
            and bool(
                collider.receive_character_push(
                    push_direction,
                    requested_speed,
                    is_grounded_now
                )
            )
        ):
            pushed_count += 1
    return pushed_count

func _wall_side() -> int:
    if not is_inside_tree():
        return 0
    for side in [-1, 1]:
        for height_offset in [-18.0, 0.0, 18.0]:
            var start := global_position + Vector2(0.0, height_offset)
            var finish := start + Vector2(float(side) * 23.0, 0.0)
            var query := PhysicsRayQueryParameters2D.create(start, finish, 2)
            query.exclude = [get_rid()]
            var hit := get_world_2d().direct_space_state.intersect_ray(query)
            if hit.is_empty():
                continue
            var collider: Object = hit.get("collider")
            if (
                collider is Node
                and collider.is_in_group("wall_interactable")
            ):
                return side
    return 0

func _start_dash(input_axis: float) -> void:
    velocity = calculate_dash_velocity(
        input_axis,
        Input.is_action_pressed("move_up"),
        Input.is_action_pressed("move_down")
    )
    dash_timer = dash_duration
    dashes_available -= 1
    current_state = "dash"

func apply_air_hold(delta: float, jump_held: bool) -> float:
    var normal_gravity_scale := 1.45 if velocity.y > 0.0 else 1.0
    if not jump_held or hover_remaining <= 0.0 or velocity.y < hover_start_velocity:
        return normal_gravity_scale
    hover_remaining = maxf(0.0, hover_remaining - delta)
    return hover_gravity_scale

func try_double_jump(is_grounded_now: bool, on_wall_now: bool) -> bool:
    if is_grounded_now or on_wall_now or air_jumps_available <= 0:
        return false
    air_jumps_available -= 1
    velocity.y = -double_jump_speed
    jump_buffer_timer = 0.0
    return true

func calculate_dash_velocity(input_axis: float, _wants_up: bool, _wants_down: bool) -> Vector2:
    var horizontal_direction := input_axis
    if absf(horizontal_direction) < 0.1:
        horizontal_direction = float(facing)
    return Vector2(signf(horizontal_direction) * dash_speed, 0.0)

func apply_wall_pull(
    delta: float,
    wall_side: int,
    holding_toward_wall: bool,
    jump_pressed: bool,
    jump_held: bool
) -> bool:
    if wall_side == 0 or not holding_toward_wall:
        return false
    wall_jump_rearm_timer = maxf(0.0, wall_jump_rearm_timer - delta)
    current_state = "wall_pull"
    if wall_jump_rearm_timer <= 0.0 and wall_climb_jumps_remaining > 0:
        air_jumps_available = max_air_jumps
    velocity.x = move_toward(
        velocity.x,
        0.0,
        wall_pull_deceleration * delta
    )
    if (
        jump_pressed
        and wall_climb_jumps_remaining > 0
        and try_double_jump(false, false)
    ):
        wall_climb_jumps_remaining -= 1
        hover_remaining = hover_duration
        jump_buffer_timer = 0.0
        wall_jump_rearm_timer = wall_jump_rearm_cooldown
        return true
    if velocity.y < 0.0 or (jump_held and hover_remaining > 0.0):
        velocity.y += gravity * apply_air_hold(delta, jump_held) * delta
    else:
        velocity.y = move_toward(
            velocity.y,
            wall_slide_speed,
            wall_pull_vertical_deceleration * delta
        )
    return true


func store_item(item: Dictionary) -> bool:
    return inventory != null and inventory.add_item(item)


func set_nearby_interactable(interactable: Node) -> void:
    if interactable == null or not is_instance_valid(interactable):
        return
    nearby_interactable = interactable
    var prompt := "E  交互"
    if interactable.has_method("get_interaction_prompt"):
        prompt = str(interactable.get_interaction_prompt())
    interaction_prompt_changed.emit(prompt, true)


func clear_nearby_interactable(interactable: Node) -> void:
    if nearby_interactable != interactable:
        return
    nearby_interactable = null
    interaction_prompt_changed.emit("", false)


func try_interact() -> bool:
    if (
        inventory_open
        or nearby_interactable == null
        or not is_instance_valid(nearby_interactable)
        or not nearby_interactable.has_method("interact")
    ):
        return false
    var interactable := nearby_interactable
    var accepted := bool(interactable.interact(self))
    if accepted:
        nearby_interactable = null
        interaction_prompt_changed.emit("", false)
    return accepted


func toggle_inventory() -> void:
    if dead:
        return
    inventory_open = not inventory_open
    if inventory_open:
        current_state = "inventory"
        velocity = Vector2.ZERO
        Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    else:
        current_state = "grounded" if is_on_floor() else "airborne"
        Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
    inventory_visibility_changed.emit(inventory_open)
    if (
        not inventory_open
        and nearby_interactable != null
        and is_instance_valid(nearby_interactable)
    ):
        set_nearby_interactable(nearby_interactable)


func get_inventory_status() -> Dictionary:
    return {} if inventory == null else inventory.get_snapshot()


func _on_inventory_changed(snapshot: Dictionary) -> void:
    inventory_changed.emit(snapshot)


func refresh_aim_snapshot(mouse_world: Vector2) -> Dictionary:
    if muzzle == null or aim_visuals == null:
        return {}
    var preliminary_direction := aim_direction.normalized()
    if preliminary_direction.length_squared() <= 0.001:
        preliminary_direction = Vector2.RIGHT
    if global_position.distance_to(mouse_world) > aim_center_deadzone:
        preliminary_direction = GameplayRules.aim_direction(
            global_position,
            mouse_world,
            preliminary_direction
        )
    facing = 1 if preliminary_direction.x >= 0.0 else -1
    muzzle.position = Vector2(28.0 * facing, -4.0)
    var can_fire_visual: bool = (
        weapon_ready
        and weapon_loadout != null
        and not weapon_loadout.is_switching()
        and not inventory_open
        and GameplayRules.can_act(current_state, "shoot")
    )
    aim_visual_context = aim_visuals.update_aim(
        mouse_world,
        preliminary_direction,
        can_fire_visual
    )
    aim_direction = aim_visual_context.get("aim_direction", preliminary_direction)
    return aim_visual_context

func _update_dash_afterimages(delta: float, is_dashing: bool) -> void:
    if dash_afterimage_pool == null:
        return
    dash_afterimage_pool.update_dash(
        delta,
        is_dashing,
        velocity.length(),
        dash_speed,
        global_position,
        facing,
        aim_direction
    )

func _shoot() -> void:
    if (
        not weapon_ready
        or weapon_loadout == null
        or get_tree().current_scene == null
    ):
        return
    if aim_visual_context.is_empty():
        refresh_aim_snapshot(get_global_mouse_position())
    if bool(aim_visual_context.get("muzzle_blocked", false)):
        return
    var shot_aim_direction: Vector2 = aim_visual_context.get(
        "aim_direction",
        aim_direction
    )
    var shot_origin: Vector2 = aim_visual_context.get(
        "shot_origin",
        global_position
    )
    var owner_snapshot: Dictionary = combat_resolver.make_owner_snapshot(
        "player",
        "player",
        current_state,
        is_on_floor(),
        current_state == "dash",
        current_state == "wall_pull",
        global_position,
        velocity,
        shot_aim_direction,
        Transform2D(shot_aim_direction.angle(), shot_origin),
        Engine.get_physics_frames()
    )
    var shot_context: Dictionary = weapon_loadout.try_create_shot(owner_snapshot)
    if shot_context.is_empty():
        weapon_status_changed.emit(get_weapon_status())
        return
    if weapon_feedback != null:
        weapon_feedback.trigger_weapon(weapon_definition)
    _play_weapon_sound(weapon_definition, "fire_sound", weapon_audio)
    var pellet_count := int(weapon_definition.get("pellet_count", 1))
    var spread_radians := deg_to_rad(
        float(weapon_definition.get("spread_degrees", 0.0))
    )
    for pellet_index in range(pellet_count):
        var pellet_direction := shot_aim_direction
        if pellet_count > 1 and spread_radians > 0.0:
            var ratio := (
                (float(pellet_index) + 0.5) / float(pellet_count)
            )
            pellet_direction = shot_aim_direction.rotated(
                lerpf(-spread_radians * 0.5, spread_radians * 0.5, ratio)
            )
        _spawn_projectile(
            shot_context,
            pellet_direction,
            pellet_index,
            pellet_count
        )
    weapon_status_changed.emit(get_weapon_status())

func _play_weapon_sound(
    active_definition: Dictionary,
    sound_field: String,
    audio_player: AudioStreamPlayer
) -> void:
    if audio_player == null:
        return
    var sound_path := str(active_definition.get(sound_field, ""))
    if sound_path.is_empty():
        return
    var stream := load(sound_path) as AudioStream
    if stream is AudioStream:
        audio_player.stream = stream
        audio_player.play()

func _spawn_projectile(
    shot_context: Dictionary,
    pellet_direction: Vector2,
    pellet_index: int,
    pellet_count: int
) -> void:
    var pellet_context: Dictionary = shot_context.duplicate(true)
    pellet_context["aim_direction"] = pellet_direction
    pellet_context["pellet_index"] = pellet_index
    pellet_context["pellet_count"] = pellet_count
    pellet_context.make_read_only()
    var projectile := projectile_script.new()
    get_tree().current_scene.add_child(projectile)
    projectile.global_position = aim_visual_context.get(
        "shot_origin",
        global_position
    )
    projectile.setup_from_shot(
        pellet_context,
        weapon_definition,
        self
    )

func _load_weapon_library() -> void:
    weapon_library = WeaponLibraryScript.new()
    combat_resolver = CombatResolverScript.new()
    var result: Dictionary = weapon_library.load_default()
    weapon_ready = bool(result.get("ok", false))
    weapon_errors.assign(result.get("errors", []))
    if not weapon_ready:
        current_state = "configuration_error"
        for error in weapon_errors:
            push_error("Weapon library: %s" % error)
        weapon_status_changed.emit(get_weapon_status())
        return
    weapon_loadout = WeaponLoadoutScript.new()
    weapon_loadout.configure(
        weapon_library,
        ["wpn_pistol_01", "wpn_rifle_01", "wpn_sniper_01"],
        "player"
    )
    last_reload_sequence = weapon_loadout.get_reload_sequence()
    _sync_active_weapon()
    weapon_status_changed.emit(get_weapon_status())

func request_weapon_switch(direction: int) -> bool:
    if not weapon_ready or weapon_loadout == null or direction == 0:
        return false
    if current_state == "dash":
        queued_switch_direction = signi(direction)
        weapon_status_changed.emit(get_weapon_status())
        return true
    var accepted: bool = weapon_loadout.request_switch(
        direction,
        current_state
    )
    if accepted:
        weapon_status_changed.emit(get_weapon_status())
    return accepted

func tick_weapon_system(delta: float) -> void:
    if weapon_loadout == null:
        return
    if queued_switch_direction != 0 and current_state != "dash":
        var direction := queued_switch_direction
        queued_switch_direction = 0
        weapon_loadout.request_switch(direction, current_state)
    var changed: bool = weapon_loadout.tick(delta, current_state)
    if changed:
        _sync_active_weapon()
    var reload_sequence: int = weapon_loadout.get_reload_sequence()
    if reload_sequence != last_reload_sequence:
        last_reload_sequence = reload_sequence
        var reload_definition: Dictionary = weapon_library.require_weapon(
            weapon_loadout.last_reload_weapon_id
        )
        _play_weapon_sound(reload_definition, "reload_sound", reload_audio)
    weapon_status_changed.emit(get_weapon_status())

func _sync_active_weapon() -> void:
    weapon_definition = weapon_loadout.get_active_definition()
    weapon_runtime = weapon_loadout.get_active_runtime()
    if aim_visuals != null:
        aim_visuals.set_guide_range(
            minf(
                aim_guide_range,
                float(weapon_definition.get("guide_range", aim_guide_range))
            )
        )

func get_weapon_status() -> Dictionary:
    var status := {
        "ready": weapon_ready,
        "weapon_id": str(weapon_definition.get("id", "")),
        "display_name": str(weapon_definition.get("display_name", "未装备")),
        "library_version": weapon_library.library_version if weapon_library != null else "",
        "formula_version": weapon_library.formula_version if weapon_library != null else "",
        "shot_interval": float(weapon_definition.get("shot_interval", 0.0)),
        "library_count": (
            weapon_library.get_weapon_ids().size()
            if weapon_library != null
            else 0
        ),
        "equipped_ids": (
            weapon_loadout.get_equipped_ids()
            if weapon_loadout != null
            else []
        ),
        "active_slot": (
            weapon_loadout.active_slot
            if weapon_loadout != null
            else -1
        ),
        "switching": (
            weapon_loadout.is_switching()
            if weapon_loadout != null
            else false
        ),
        "hud_view_model": (
            weapon_loadout.get_hud_view_model()
            if weapon_loadout != null
            else {}
        ),
        "errors": weapon_errors.duplicate()
    }
    status.make_read_only()
    return status

func take_damage(amount: int, source_position: Vector2 = global_position) -> void:
    if dead or current_state == "hurt":
        return
    health = maxi(0, health - amount)
    health_changed.emit(health, max_health)
    if health <= 0:
        _die()
        return
    current_state = "hurt"
    if dash_afterimage_pool != null:
        dash_afterimage_pool.interrupt()
    velocity = Vector2(signf(global_position.x - source_position.x) * 320.0, -260.0)
    await get_tree().create_timer(0.35).timeout
    if not dead:
        current_state = "airborne"

func get_combat_snapshot() -> Dictionary:
    var snapshot := {
        "entity_id": "player:%d" % get_instance_id(),
        "team_id": "player",
        "health": health,
        "max_health": max_health,
        "armor": 0.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": dead,
        "tags": ["player"],
    }
    snapshot.make_read_only()
    return snapshot

func apply_damage(amount: int, hit_point: Vector2 = global_position) -> void:
    take_damage(amount, hit_point)

func _die() -> void:
    if dead:
        return
    dead = true
    current_state = "dead"
    if dash_afterimage_pool != null:
        dash_afterimage_pool.clear_all()
    if weapon_feedback != null:
        weapon_feedback.clear()
    died.emit()
    await get_tree().create_timer(0.6).timeout
    if is_inside_tree() and get_tree().current_scene != null:
        get_tree().reload_current_scene()

func _emit_status() -> void:
    var ratio := 1.0 if current_state == "wall_pull" else 0.0
    movement_status.emit(dashes_available > 0, ratio)

func _draw() -> void:
    var body_color := Color(0.08, 0.26, 1.0)
    if current_state == "hurt":
        body_color = Color.WHITE
    draw_rect(Rect2(-17, -23, 34, 46), body_color, true)
    draw_rect(Rect2(-11, -35, 22, 14), body_color.lightened(0.15), true)
    draw_line(Vector2(0, -5), aim_direction * 33.0, Color(0.95, 0.95, 1.0), 6.0)
    draw_circle(aim_direction * 33.0, 4.0, Color(1.0, 0.85, 0.3))
    if air_jumps_available > 0 and not is_on_floor():
        draw_circle(Vector2(0, -45), 4.0, Color(0.35, 0.95, 1.0))
