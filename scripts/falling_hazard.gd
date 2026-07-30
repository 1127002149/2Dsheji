class_name FallingHazard
extends "res://scripts/pushable_body.gd"

const GameplayRules = preload("res://scripts/gameplay_rules.gd")

var armed := false
var released := false
var release_requested_count := 0
var warning_elapsed := 0.0
var last_vertical_speed := 0.0
var impact_locked := false

func _ready() -> void:
    super._ready()
    add_to_group("hazard")
    z_index = 10
    collision_layer = 4
    collision_mask = 1 | 2 | 4
    freeze = true
    freeze_mode = RigidBody2D.FREEZE_MODE_STATIC
    gravity_scale = 1.2
    contact_monitor = true
    max_contacts_reported = 8
    body_entered.connect(_on_body_entered)
    _ensure_shape()
    queue_redraw()


func can_receive_character_push() -> bool:
    return released and not freeze

func configure(new_size: Vector2) -> void:
    block_size = new_size
    _ensure_shape()
    queue_redraw()

func _ensure_shape() -> void:
    var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collision == null:
        collision = CollisionShape2D.new()
        collision.name = "CollisionShape2D"
        add_child(collision)
    var rectangle := RectangleShape2D.new()
    rectangle.size = block_size
    collision.shape = rectangle

func arm_and_release() -> void:
    if armed or released:
        return
    armed = true
    release_requested_count += 1
    warning_elapsed = 0.0
    queue_redraw()

func _physics_process(delta: float) -> void:
    if armed and not released:
        warning_elapsed += delta
        queue_redraw()
        if warning_elapsed >= 0.45:
            released = true
            armed = false
            freeze = false
            sleeping = false
    if released:
        last_vertical_speed = maxf(last_vertical_speed, absf(linear_velocity.y))
        if absf(linear_velocity.y) < 45.0:
            impact_locked = false

func _on_body_entered(body: Node) -> void:
    if not released or impact_locked:
        return
    if body.has_method("take_damage"):
        var damage := GameplayRules.falling_damage(last_vertical_speed)
        if damage > 0:
            impact_locked = true
            body.take_damage(damage, global_position)
    last_vertical_speed = 0.0

func _draw() -> void:
    var flash := armed and int(warning_elapsed * 12.0) % 2 == 0
    var fill := Color(1.0, 0.18, 0.16) if flash else Color(0.82, 0.08, 0.07)
    draw_rect(Rect2(-block_size * 0.5, block_size), fill, true)
    draw_rect(Rect2(-block_size * 0.5, block_size), Color(0.35, 0.02, 0.02), false, 4.0)
    var stripe_step := 26.0
    var stripe_x := -block_size.x * 0.5 - block_size.y
    while stripe_x < block_size.x * 0.5:
        draw_line(
            Vector2(stripe_x, block_size.y * 0.5),
            Vector2(stripe_x + block_size.y, -block_size.y * 0.5),
            Color(0.32, 0.02, 0.02, 0.65),
            5.0
        )
        stripe_x += stripe_step
