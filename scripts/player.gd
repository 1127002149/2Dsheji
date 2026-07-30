class_name Player
extends CharacterBody2D

const GameplayRules = preload("res://scripts/gameplay_rules.gd")
const WeaponLibraryScript = preload("res://scripts/weapon_library.gd")
const WeaponRuntimeScript = preload("res://scripts/weapon_runtime.gd")
const CombatResolverScript = preload("res://scripts/combat_resolver.gd")
const AimVisualsScript = preload("res://scripts/aim_visuals.gd")
const DashAfterimagePoolScript = preload("res://scripts/dash_afterimage_pool.gd")

signal health_changed(current: int, maximum: int)
signal movement_status(dash_ready: bool, grip_ratio: float)
signal weapon_status_changed(status: Dictionary)
signal died

@export var max_health := 3
@export var run_speed := 360.0
@export var ground_acceleration := 2200.0
@export var ground_deceleration := 2600.0
@export var air_acceleration := 1250.0
@export var gravity := 1700.0
@export var jump_speed := 650.0
@export var wall_slide_speed := 140.0
@export var wall_climb_speed := 110.0
@export var dash_speed := 850.0
@export var dash_duration := 0.16
@export var max_air_jumps := 1
@export var double_jump_speed := 620.0
@export var hover_duration := 0.5
@export var hover_gravity_scale := 0.18
@export var hover_start_velocity := -80.0
@export var wall_space_climb_speed := 90.0
@export var wall_space_climb_duration := 0.35
@export var aim_guide_range := 900.0
@export var aim_center_deadzone := 32.0

var health := 3
var dashes_available := 1
var air_jumps_available := 1
var current_state := "airborne"
var aim_direction := Vector2.RIGHT
var facing := 1
var wall_grip_elapsed := 0.0
var wall_lock_timer := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var dash_timer := 0.0
var hover_remaining := 0.5
var wall_space_climb_remaining := 0.35
var dead := false
var weapon_ready := false
var weapon_definition: Dictionary = {}
var weapon_errors: Array[String] = []

var muzzle: Marker2D
var projectile_script := preload("res://scripts/projectile.gd")
var weapon_library
var weapon_runtime
var combat_resolver
var aim_visuals
var dash_afterimage_pool
var aim_visual_context: Dictionary = {}

func _ready() -> void:
    health = max_health
    air_jumps_available = max_air_jumps
    hover_remaining = hover_duration
    wall_space_climb_remaining = wall_space_climb_duration
    add_to_group("player")
    collision_layer = 1
    collision_mask = 2 | 4
    _create_collision()
    _create_camera()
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
    dash_afterimage_pool.configure(8, 6, 0.045, 35.0, 0.22)
    Input.mouse_mode = Input.MOUSE_MODE_HIDDEN
    _load_weapon_library()
    health_changed.emit(health, max_health)
    movement_status.emit(true, 1.0)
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
    if get_node_or_null("Camera2D") != null:
        return
    var camera := Camera2D.new()
    camera.name = "Camera2D"
    camera.position = Vector2(155, -55)
    camera.position_smoothing_enabled = true
    camera.position_smoothing_speed = 7.0
    camera.limit_left = 0
    camera.limit_top = 0
    camera.limit_right = 1600
    camera.limit_bottom = 900
    add_child(camera)

func _unhandled_input(event: InputEvent) -> void:
    if event.is_action_pressed("reset_level"):
        get_tree().reload_current_scene()
    if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
        get_tree().quit()

func _process(delta: float) -> void:
    if weapon_ready:
        weapon_runtime.tick(delta)
    var mouse_world := get_global_mouse_position()
    refresh_aim_snapshot(mouse_world)
    if (
        weapon_ready
        and Input.is_action_pressed("shoot")
        and weapon_runtime.can_fire()
        and GameplayRules.can_act(current_state, "shoot")
    ):
        _shoot()
    queue_redraw()

func _physics_process(delta: float) -> void:
    if dead or not weapon_ready:
        if dash_afterimage_pool != null:
            if dead:
                dash_afterimage_pool.clear_all()
            else:
                dash_afterimage_pool.interrupt()
        velocity = Vector2.ZERO
        return
    wall_lock_timer = maxf(0.0, wall_lock_timer - delta)
    if Input.is_action_just_pressed("jump"):
        jump_buffer_timer = 0.10
    else:
        jump_buffer_timer = maxf(0.0, jump_buffer_timer - delta)
    if is_on_floor():
        coyote_timer = 0.10
        dashes_available = 1
        air_jumps_available = max_air_jumps
        hover_remaining = hover_duration
        wall_space_climb_remaining = wall_space_climb_duration
        wall_grip_elapsed = 0.0
    else:
        coyote_timer = maxf(0.0, coyote_timer - delta)

    if dash_timer > 0.0:
        dash_timer -= delta
        current_state = "dash"
        move_and_slide()
        _update_dash_afterimages(delta, true)
        _emit_status()
        return
    _update_dash_afterimages(delta, false)

    var input_axis := Input.get_axis("move_left", "move_right")
    var wall_side := _wall_side()
    var pressing_wall := wall_side != 0 and signf(input_axis) == float(wall_side)
    var on_usable_wall := not is_on_floor() and pressing_wall and wall_lock_timer <= 0.0

    if Input.is_action_just_pressed("dash") and dashes_available > 0 and GameplayRules.can_act(current_state, "dash"):
        _start_dash(input_axis)
        move_and_slide()
        _update_dash_afterimages(delta, true)
        _emit_status()
        return

    if on_usable_wall:
        if current_state != "wall":
            wall_space_climb_remaining = wall_space_climb_duration
        current_state = "wall"
        wall_grip_elapsed += delta
        if GameplayRules.wall_grip_expired(wall_grip_elapsed):
            wall_lock_timer = 0.20
            wall_grip_elapsed = 0.0
            velocity.x = -wall_side * 180.0
        else:
            velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
            if apply_wall_space_climb(delta, Input.is_action_pressed("jump")):
                pass
            elif Input.is_action_pressed("move_up"):
                velocity.y = -wall_climb_speed
            else:
                velocity.y = minf(velocity.y + gravity * 0.25 * delta, wall_slide_speed)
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
    if global_position.y > 980.0:
        _die()
    _emit_status()

func _wall_side() -> int:
    if test_move(global_transform, Vector2(-3.0, 0.0)):
        return -1
    if test_move(global_transform, Vector2(3.0, 0.0)):
        return 1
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

func apply_wall_space_climb(delta: float, jump_held: bool) -> bool:
    if not jump_held or wall_space_climb_remaining <= 0.0:
        return false
    wall_space_climb_remaining = maxf(0.0, wall_space_climb_remaining - delta)
    velocity.x = 0.0
    velocity.y = -wall_space_climb_speed
    jump_buffer_timer = 0.0
    return true

func refresh_aim_snapshot(mouse_world: Vector2) -> Dictionary:
    if muzzle == null or aim_visuals == null:
        return {}
    var preliminary_direction := aim_direction.normalized()
    if preliminary_direction.length_squared() <= 0.001:
        preliminary_direction = Vector2.RIGHT
    if global_position.distance_to(mouse_world) > aim_center_deadzone:
        preliminary_direction = GameplayRules.aim_direction(
            muzzle.global_position,
            mouse_world,
            preliminary_direction
        )
    facing = 1 if preliminary_direction.x >= 0.0 else -1
    muzzle.position = Vector2(28.0 * facing, -4.0)
    var can_fire_visual: bool = (
        weapon_ready
        and weapon_runtime != null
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
    if not weapon_ready or get_tree().current_scene == null:
        return
    if aim_visual_context.is_empty():
        refresh_aim_snapshot(get_global_mouse_position())
    if bool(aim_visual_context.get("muzzle_blocked", false)):
        return
    var shot_aim_direction: Vector2 = aim_visual_context.get(
        "aim_direction",
        aim_direction
    )
    var owner_snapshot: Dictionary = combat_resolver.make_owner_snapshot(
        "player",
        "player",
        current_state,
        is_on_floor(),
        current_state == "dash",
        current_state == "wall",
        global_position,
        velocity,
        shot_aim_direction,
        muzzle.global_transform,
        Engine.get_physics_frames()
    )
    var shot_context: Dictionary = weapon_runtime.try_create_shot(owner_snapshot)
    if shot_context.is_empty():
        return
    var projectile := projectile_script.new()
    get_tree().current_scene.add_child(projectile)
    projectile.global_position = aim_visual_context.get(
        "muzzle_position",
        muzzle.global_position
    )
    projectile.setup_from_shot(shot_context, weapon_definition, self)

func _load_weapon_library() -> void:
    weapon_library = WeaponLibraryScript.new()
    weapon_runtime = WeaponRuntimeScript.new()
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
    weapon_definition = weapon_library.require_weapon("wpn_pistol_01")
    weapon_runtime.configure(weapon_definition, "player")
    weapon_status_changed.emit(get_weapon_status())

func get_weapon_status() -> Dictionary:
    var status := {
        "ready": weapon_ready,
        "weapon_id": str(weapon_definition.get("id", "")),
        "display_name": str(weapon_definition.get("display_name", "未装备")),
        "library_version": weapon_library.library_version if weapon_library != null else "",
        "formula_version": weapon_library.formula_version if weapon_library != null else "",
        "shot_interval": float(weapon_definition.get("shot_interval", 0.0)),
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

func _die() -> void:
    if dead:
        return
    dead = true
    current_state = "dead"
    if dash_afterimage_pool != null:
        dash_afterimage_pool.clear_all()
    died.emit()
    await get_tree().create_timer(0.6).timeout
    if is_inside_tree() and get_tree().current_scene != null:
        get_tree().reload_current_scene()

func _emit_status() -> void:
    var ratio := 1.0 - clampf(wall_grip_elapsed / GameplayRules.WALL_GRIP_LIMIT, 0.0, 1.0)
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
