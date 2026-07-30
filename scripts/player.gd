class_name Player
extends CharacterBody2D

const GameplayRules = preload("res://scripts/gameplay_rules.gd")
const WeaponLibraryScript = preload("res://scripts/weapon_library.gd")
const WeaponRuntimeScript = preload("res://scripts/weapon_runtime.gd")
const CombatResolverScript = preload("res://scripts/combat_resolver.gd")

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

var health := 3
var dashes_available := 1
var current_state := "airborne"
var aim_direction := Vector2.RIGHT
var facing := 1
var wall_grip_elapsed := 0.0
var wall_lock_timer := 0.0
var coyote_timer := 0.0
var jump_buffer_timer := 0.0
var dash_timer := 0.0
var dead := false
var weapon_ready := false
var weapon_definition: Dictionary = {}
var weapon_errors: Array[String] = []

var muzzle: Marker2D
var projectile_script := preload("res://scripts/projectile.gd")
var weapon_library
var weapon_runtime
var combat_resolver

func _ready() -> void:
    health = max_health
    add_to_group("player")
    collision_layer = 1
    collision_mask = 2 | 4
    _create_collision()
    _create_camera()
    muzzle = Marker2D.new()
    muzzle.name = "Muzzle"
    muzzle.position = Vector2(28, -4)
    add_child(muzzle)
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
    aim_direction = GameplayRules.aim_direction(muzzle.global_position, mouse_world, aim_direction)
    facing = 1 if aim_direction.x >= 0.0 else -1
    muzzle.position = Vector2(28.0 * facing, -4.0)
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
        wall_grip_elapsed = 0.0
    else:
        coyote_timer = maxf(0.0, coyote_timer - delta)

    if dash_timer > 0.0:
        dash_timer -= delta
        current_state = "dash"
        move_and_slide()
        _emit_status()
        return

    var input_axis := Input.get_axis("move_left", "move_right")
    var wall_side := _wall_side()
    var pressing_wall := wall_side != 0 and signf(input_axis) == float(wall_side)
    var on_usable_wall := not is_on_floor() and pressing_wall and wall_lock_timer <= 0.0

    if Input.is_action_just_pressed("dash") and dashes_available > 0 and GameplayRules.can_act(current_state, "dash"):
        _start_dash(input_axis)
        move_and_slide()
        _emit_status()
        return

    if on_usable_wall:
        current_state = "wall"
        wall_grip_elapsed += delta
        if GameplayRules.wall_grip_expired(wall_grip_elapsed):
            wall_lock_timer = 0.20
            wall_grip_elapsed = 0.0
            velocity.x = -wall_side * 180.0
        elif jump_buffer_timer > 0.0:
            velocity = Vector2(-wall_side * 430.0, -jump_speed)
            jump_buffer_timer = 0.0
            wall_lock_timer = 0.20
            wall_grip_elapsed = 0.0
        else:
            velocity.x = move_toward(velocity.x, 0.0, ground_deceleration * delta)
            if Input.is_action_pressed("move_up"):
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
            var fall_multiplier := 1.6 if Input.is_action_pressed("move_down") or velocity.y > 0.0 else 1.0
            velocity.y += gravity * fall_multiplier * delta
        if jump_buffer_timer > 0.0 and coyote_timer > 0.0:
            velocity.y = -jump_speed
            jump_buffer_timer = 0.0
            coyote_timer = 0.0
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
    var dash_direction := Vector2(input_axis, 0.0)
    if Input.is_action_pressed("move_up"):
        dash_direction.y -= 1.0
    if Input.is_action_pressed("move_down"):
        dash_direction.y += 1.0
    if dash_direction.length_squared() < 0.1:
        dash_direction = Vector2(facing, 0.0)
    dash_direction = dash_direction.normalized()
    velocity = dash_direction * dash_speed
    dash_timer = dash_duration
    dashes_available -= 1
    current_state = "dash"

func _shoot() -> void:
    if not weapon_ready or get_tree().current_scene == null:
        return
    var owner_snapshot: Dictionary = combat_resolver.make_owner_snapshot(
        "player",
        "player",
        current_state,
        is_on_floor(),
        current_state == "dash",
        current_state == "wall",
        global_position,
        velocity,
        aim_direction,
        muzzle.global_transform,
        Engine.get_physics_frames()
    )
    var shot_context: Dictionary = weapon_runtime.try_create_shot(owner_snapshot)
    if shot_context.is_empty():
        return
    var projectile := projectile_script.new()
    get_tree().current_scene.add_child(projectile)
    projectile.global_position = muzzle.global_position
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
    velocity = Vector2(signf(global_position.x - source_position.x) * 320.0, -260.0)
    await get_tree().create_timer(0.35).timeout
    if not dead:
        current_state = "airborne"

func _die() -> void:
    if dead:
        return
    dead = true
    current_state = "dead"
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
