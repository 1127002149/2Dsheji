class_name TargetDummy
extends Area2D

var target_size := Vector2(80, 120)
var target_label := "Target"
var max_health := 5
var health := 5


func _ready() -> void:
    add_to_group("target_dummy")
    collision_layer = 4
    collision_mask = 0
    _sync_collision()
    queue_redraw()


func configure(new_size: Vector2, new_label: String, new_health: int) -> void:
    target_size = new_size
    target_label = new_label
    max_health = maxi(1, new_health)
    health = max_health
    _sync_collision()
    queue_redraw()


func get_target_size() -> Vector2:
    return target_size


func get_combat_snapshot() -> Dictionary:
    var snapshot := {
        "entity_id": "target_dummy:%d" % get_instance_id(),
        "team_id": "world",
        "health": health,
        "max_health": max_health,
        "armor": 0.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": health <= 0,
        "tags": ["target_dummy"]
    }
    snapshot.make_read_only()
    return snapshot


func apply_damage(amount: int, _hit_point: Vector2 = global_position) -> void:
    health = maxi(0, health - maxi(0, amount))
    queue_redraw()


func _sync_collision() -> void:
    var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collision == null:
        collision = CollisionShape2D.new()
        collision.name = "CollisionShape2D"
        add_child(collision)
    var shape := RectangleShape2D.new()
    shape.size = target_size
    collision.shape = shape


func _draw() -> void:
    var half := target_size * 0.5
    var body := Rect2(-half, target_size)
    var health_ratio := 0.0 if max_health <= 0 else float(health) / float(max_health)
    draw_rect(body, Color(0.92, 0.92, 0.86), true)
    draw_rect(body, Color(0.1, 0.1, 0.12), false, 4.0)
    draw_circle(Vector2.ZERO, minf(target_size.x, target_size.y) * 0.28, Color(0.96, 0.16, 0.16))
    draw_circle(Vector2.ZERO, minf(target_size.x, target_size.y) * 0.16, Color(0.96, 0.96, 0.9))
    draw_circle(Vector2.ZERO, minf(target_size.x, target_size.y) * 0.07, Color(0.1, 0.1, 0.12))
    draw_rect(
        Rect2(Vector2(-half.x, half.y + 8.0), Vector2(target_size.x * health_ratio, 8.0)),
        Color(0.2, 0.85, 0.35),
        true
    )
