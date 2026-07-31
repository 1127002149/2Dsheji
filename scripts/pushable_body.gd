class_name PushableBody
extends RigidBody2D

@export var block_size := Vector2(64.0, 64.0)
@export var ground_push_force := 1100.0
@export var airborne_push_multiplier := 0.30
@export var max_horizontal_speed := 300.0
@export var minimum_push_speed := 42.0


func _ready() -> void:
    add_to_group("pushable_rigidbody")
    collision_layer = 4
    collision_mask = 1 | 2 | 4
    mass = 5.5
    gravity_scale = 1.25
    linear_damp = 1.35
    angular_damp = 2.2
    lock_rotation = false
    var material := PhysicsMaterial.new()
    material.friction = 0.45
    material.bounce = 0.02
    physics_material_override = material
    contact_monitor = true
    max_contacts_reported = 8
    _ensure_shape()
    queue_redraw()


func configure(new_size: Vector2) -> void:
    block_size = new_size
    _ensure_shape()
    queue_redraw()


func can_receive_character_push() -> bool:
    return not freeze


func receive_character_push(
    direction: float,
    character_speed: float,
    is_character_grounded: bool
) -> bool:
    if not can_receive_character_push() or absf(direction) < 0.01:
        return false
    var push_direction := signf(direction)
    var speed_influence := clampf(absf(character_speed) / 360.0, 0.5, 1.5)
    var strength_multiplier := (
        1.0 if is_character_grounded else airborne_push_multiplier
    )
    var physics_rate := maxf(
        float(Engine.physics_ticks_per_second),
        1.0
    )
    var speed_delta := (
        ground_push_force
        * strength_multiplier
        * speed_influence
        / mass
        / physics_rate
    )
    var next_speed := clampf(
        linear_velocity.x + push_direction * speed_delta,
        -max_horizontal_speed,
        max_horizontal_speed
    )
    var responsive_floor := minimum_push_speed * strength_multiplier
    if (
        signf(next_speed) == push_direction
        and absf(next_speed) < responsive_floor
    ):
        next_speed = push_direction * responsive_floor
    linear_velocity.x = next_speed
    sleeping = false
    return true


func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
    var capped_velocity := state.linear_velocity
    capped_velocity.x = clampf(
        capped_velocity.x,
        -max_horizontal_speed,
        max_horizontal_speed
    )
    state.linear_velocity = capped_velocity


func _ensure_shape() -> void:
    var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collision == null:
        collision = CollisionShape2D.new()
        collision.name = "CollisionShape2D"
        add_child(collision)
    var rectangle := RectangleShape2D.new()
    rectangle.size = block_size
    collision.shape = rectangle


func _draw() -> void:
    var bounds := Rect2(-block_size * 0.5, block_size)
    draw_rect(bounds, Color(0.82, 0.11, 0.09), true)
    draw_rect(bounds, Color(0.32, 0.025, 0.02), false, 4.0)
    var inset := block_size * 0.31
    draw_line(
        Vector2(-inset.x, -inset.y),
        Vector2(inset.x, inset.y),
        Color(1.0, 0.42, 0.32, 0.85),
        4.0
    )
    draw_line(
        Vector2(inset.x, -inset.y),
        Vector2(-inset.x, inset.y),
        Color(1.0, 0.42, 0.32, 0.85),
        4.0
    )
    var arrow_y := minf(block_size.y * 0.32, 22.0)
    draw_line(
        Vector2(-18.0, arrow_y),
        Vector2(18.0, arrow_y),
        Color(1.0, 0.88, 0.72),
        3.0
    )
    draw_polyline(
        PackedVector2Array(
            [
                Vector2(-18.0, arrow_y),
                Vector2(-10.0, arrow_y - 6.0),
                Vector2(-10.0, arrow_y + 6.0),
            ]
        ),
        Color(1.0, 0.88, 0.72),
        3.0
    )
    draw_polyline(
        PackedVector2Array(
            [
                Vector2(18.0, arrow_y),
                Vector2(10.0, arrow_y - 6.0),
                Vector2(10.0, arrow_y + 6.0),
            ]
        ),
        Color(1.0, 0.88, 0.72),
        3.0
    )
