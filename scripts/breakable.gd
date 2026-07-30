class_name Breakable
extends StaticBody2D

signal broken(kind: String)

var block_size := Vector2(80, 80)
var kind := "WALL"
var max_durability := 3
var durability := 3
var destroyed := false
var target_hazard: Node

func _ready() -> void:
    add_to_group("breakable")
    add_to_group("wall_interactable")
    z_index = 10
    collision_layer = 2
    collision_mask = 0
    _ensure_shape()
    queue_redraw()

func configure(new_size: Vector2, new_kind: String, new_durability: int = 3) -> void:
    block_size = new_size
    kind = new_kind
    max_durability = new_durability
    durability = new_durability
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

func apply_damage(amount: int, _hit_point: Vector2 = global_position) -> void:
    if destroyed:
        return
    durability = maxi(0, durability - amount)
    queue_redraw()
    if durability == 0:
        _break()

func get_combat_snapshot() -> Dictionary:
    var snapshot := {
        "entity_id": "breakable:%d" % get_instance_id(),
        "team_id": "world",
        "health": durability,
        "max_health": max_durability,
        "armor": 0.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": destroyed,
        "tags": ["breakable", kind.to_lower()]
    }
    snapshot.make_read_only()
    return snapshot

func _break() -> void:
    if destroyed:
        return
    destroyed = true
    broken.emit(kind)
    if kind == "SUPPORT" and is_instance_valid(target_hazard) and target_hazard.has_method("arm_and_release"):
        target_hazard.arm_and_release()
    var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collision != null:
        collision.set_deferred("disabled", true)
    visible = false
    set_deferred("process_mode", Node.PROCESS_MODE_DISABLED)
    call_deferred("queue_free")

func _draw() -> void:
    var damage_ratio := float(durability) / float(maxi(1, max_durability))
    var base_color := Color(1.0, 0.88, 0.04).darkened((1.0 - damage_ratio) * 0.28)
    draw_rect(Rect2(-block_size * 0.5, block_size), base_color, true)
    draw_rect(Rect2(-block_size * 0.5, block_size), Color(0.25, 0.22, 0.02), false, 3.0)
    if durability < max_durability:
        var crack_count := max_durability - durability
        for i in crack_count:
            var x := -block_size.x * 0.28 + float(i) * 13.0
            draw_polyline(
                PackedVector2Array([
                    Vector2(x, -block_size.y * 0.48),
                    Vector2(x + 8, -block_size.y * 0.1),
                    Vector2(x - 5, block_size.y * 0.2),
                    Vector2(x + 10, block_size.y * 0.48)
                ]),
                Color(0.28, 0.20, 0.02),
                3.0
            )

