class_name ItemPickup
extends Area2D

signal collected(item: Dictionary)

var item_data: Dictionary = {
    "id": "itm_energy_core",
    "display_name": "能源核心",
    "short_name": "芯",
    "quantity": 1,
    "description": "灰盒测试用能源物品。",
    "color": "#FFD84A",
}
var visual_time := 0.0
var collected_state := false


func _ready() -> void:
    add_to_group("item_pickup")
    collision_layer = 8
    collision_mask = 1
    monitoring = true
    monitorable = true
    z_index = 14
    _ensure_collision()
    body_entered.connect(_on_body_entered)
    body_exited.connect(_on_body_exited)
    queue_redraw()


func configure(new_item_data: Dictionary) -> void:
    item_data = new_item_data.duplicate(true)
    queue_redraw()


func get_interaction_prompt() -> String:
    return "E  拾取  %s" % item_data.get("display_name", "物品")


func interact(player: Node) -> bool:
    if collected_state or player == null or not player.has_method("store_item"):
        return false
    if not player.store_item(item_data):
        return false
    collected_state = true
    monitoring = false
    collected.emit(item_data.duplicate(true))
    visible = false
    call_deferred("queue_free")
    return true


func _on_body_entered(body: Node) -> void:
    if body.has_method("set_nearby_interactable"):
        body.set_nearby_interactable(self)


func _on_body_exited(body: Node) -> void:
    if body.has_method("clear_nearby_interactable"):
        body.clear_nearby_interactable(self)


func _ensure_collision() -> void:
    var collision := get_node_or_null("CollisionShape2D") as CollisionShape2D
    if collision == null:
        collision = CollisionShape2D.new()
        collision.name = "CollisionShape2D"
        add_child(collision)
    var circle := CircleShape2D.new()
    circle.radius = 38.0
    collision.shape = circle


func _process(delta: float) -> void:
    visual_time += delta
    queue_redraw()


func _draw() -> void:
    var bob := sin(visual_time * 3.2) * 4.0
    var color := Color.from_string(
        str(item_data.get("color", "#FFD84A")),
        Color(1.0, 0.85, 0.29)
    )
    var center := Vector2(0.0, -20.0 + bob)
    draw_circle(center, 25.0, Color(color, 0.13))
    draw_arc(center, 30.0, 0.0, TAU, 32, Color(color, 0.55), 2.0)
    var diamond := PackedVector2Array([
        center + Vector2(0, -16),
        center + Vector2(14, 0),
        center + Vector2(0, 16),
        center + Vector2(-14, 0),
    ])
    draw_colored_polygon(diamond, color)
    draw_polyline(
        PackedVector2Array([
            diamond[0],
            diamond[1],
            diamond[2],
            diamond[3],
            diamond[0],
        ]),
        color.lightened(0.38),
        2.0
    )
    draw_line(center + Vector2(-7, 0), center + Vector2(7, 0), Color(0.1, 0.12, 0.16), 2.0)
    draw_line(center + Vector2(0, -7), center + Vector2(0, 7), Color(0.1, 0.12, 0.16), 2.0)
