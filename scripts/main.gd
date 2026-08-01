class_name GrayboxMain
extends Node2D

const PlayerScript = preload("res://scripts/player.gd")
const BreakableScript = preload("res://scripts/breakable.gd")
const HazardScript = preload("res://scripts/falling_hazard.gd")
const HUDScript = preload("res://scripts/hud.gd")
const ItemPickupScript = preload("res://scripts/item_pickup.gd")
const PushableBodyScript = preload("res://scripts/pushable_body.gd")
const TargetDummyScript = preload("res://scripts/target_dummy.gd")
const EnemyScript = preload("res://scripts/enemy.gd")

const WORLD_WIDTH := 3200.0
const WORLD_HEIGHT := 900.0

var player: CharacterBody2D
var hud: CanvasLayer
var victory := false

func _ready() -> void:
    _build_terrain()
    _build_interactions()
    _build_target_dummies()
    _spawn_player()
    _spawn_enemies()
    _build_exit()
    _build_hud()
    queue_redraw()

func _draw() -> void:
    draw_rect(Rect2(0, 0, WORLD_WIDTH, WORLD_HEIGHT), Color(0.35, 0.36, 0.39), true)
    for x in range(0, int(WORLD_WIDTH) + 1, 80):
        draw_line(Vector2(x, 0), Vector2(x, WORLD_HEIGHT), Color(1, 1, 1, 0.025), 1.0)
    for y in range(0, int(WORLD_HEIGHT) + 1, 80):
        draw_line(Vector2(0, y), Vector2(WORLD_WIDTH, y), Color(1, 1, 1, 0.025), 1.0)

func _build_terrain() -> void:
    _add_terrain(Vector2(WORLD_WIDTH * 0.5, 878), Vector2(WORLD_WIDTH, 44))
    _add_terrain(Vector2(22, 450), Vector2(44, 900))
    _add_terrain(Vector2(WORLD_WIDTH - 22, 450), Vector2(44, 900))
    _add_terrain(Vector2(WORLD_WIDTH * 0.5, 22), Vector2(WORLD_WIDTH, 44))
    _add_terrain(Vector2(210, 672), Vector2(330, 42))
    _add_terrain(Vector2(540, 808), Vector2(290, 42))
    _add_terrain(Vector2(655, 730), Vector2(44, 296))
    _add_terrain(Vector2(815, 590), Vector2(360, 44))
    _add_terrain(Vector2(1215, 670), Vector2(44, 420))
    _add_terrain(Vector2(1398, 474), Vector2(320, 44))
    _add_terrain(Vector2(1398, 245), Vector2(320, 44))
    _add_terrain(Vector2(1518, 742), Vector2(120, 40))
    _add_terrain(Vector2(1840, 742), Vector2(310, 42))
    _add_terrain(Vector2(2180, 620), Vector2(360, 42))
    _add_terrain(Vector2(2540, 500), Vector2(320, 42))
    _add_terrain(Vector2(2910, 690), Vector2(330, 42))
    _add_terrain(Vector2(2780, 308), Vector2(430, 42))

func _build_interactions() -> void:
    _add_pushable(
        Vector2(245, 824),
        Vector2(64, 64),
        "PushableCrate"
    )
    var hazard_a := _add_hazard(Vector2(395, 335), Vector2(255, 48), "HazardA")
    var support_a := _add_breakable(Vector2(395, 185), Vector2(24, 250), "SUPPORT", "SupportA")
    support_a.target_hazard = hazard_a

    var hazard_b := _add_hazard(Vector2(905, 265), Vector2(230, 48), "HazardB")
    var support_b := _add_breakable(Vector2(905, 145), Vector2(24, 190), "SUPPORT", "SupportB")
    support_b.target_hazard = hazard_b

    _add_breakable(Vector2(1068, 755), Vector2(48, 202), "WALL", "BreakableWall")
    _add_pickup(
        Vector2(305, 840),
        {
            "id": "itm_energy_core",
            "display_name": "能源核心",
            "short_name": "芯",
            "quantity": 1,
            "description": "为后续机关和武器升级预留的能源物品。",
            "color": "#FFD84A",
        }
    )

func _build_target_dummies() -> void:
    _add_target_dummy(Vector2(2080, 520), Vector2(120, 160), "TargetLarge", 8)
    _add_target_dummy(Vector2(2480, 410), Vector2(82, 118), "TargetMedium", 5)
    _add_target_dummy(Vector2(2915, 596), Vector2(48, 78), "TargetSmall", 3)

func _spawn_player() -> void:
    player = PlayerScript.new()
    player.name = "Player"
    add_child(player)
    player.global_position = Vector2(145, 820)

func _spawn_enemies() -> void:
    _add_enemy(Vector2(1720, 824), "EnemyA", 150.0)
    _add_enemy(Vector2(2380, 824), "EnemyB", 180.0)

func _build_hud() -> void:
    hud = HUDScript.new()
    hud.name = "HUD"
    add_child(hud)
    hud.bind_player(player)

func _build_exit() -> void:
    var exit_area := Area2D.new()
    exit_area.name = "Exit"
    exit_area.add_to_group("exit")
    exit_area.collision_layer = 0
    exit_area.collision_mask = 1
    exit_area.position = Vector2(3065, 375)
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = Vector2(92, 150)
    collision.shape = shape
    exit_area.add_child(collision)
    var visual := Polygon2D.new()
    visual.polygon = _rectangle_polygon(Vector2(92, 150))
    visual.color = Color(0.15, 0.9, 0.35, 0.72)
    exit_area.add_child(visual)
    exit_area.body_entered.connect(_on_exit_entered)
    add_child(exit_area)

func _on_exit_entered(body: Node) -> void:
    if victory or not body.is_in_group("player"):
        return
    victory = true
    hud.show_victory()
    player.current_state = "victory"
    player.velocity = Vector2.ZERO

func get_prototype_status() -> Dictionary:
    var weapon_status: Dictionary = player.get_weapon_status() if is_instance_valid(player) else {}
    return {
        "players": get_tree().get_nodes_in_group("player").size(),
        "breakables": get_tree().get_nodes_in_group("breakable").size(),
        "hazards": get_tree().get_nodes_in_group("hazard").size(),
        "pushable_rigid_bodies": (
            get_tree().get_nodes_in_group("pushable_rigidbody").size()
        ),
        "pickups": get_tree().get_nodes_in_group("item_pickup").size(),
        "inventory_items": (
            player.inventory.get_item_count()
            if is_instance_valid(player) and player.inventory != null
            else 0
        ),
        "weapon_ready": weapon_status.get("ready", false),
        "weapon_id": weapon_status.get("weapon_id", ""),
        "weapon_library_version": weapon_status.get("library_version", ""),
        "formula_version": weapon_status.get("formula_version", ""),
        "world_width": WORLD_WIDTH,
        "world_height": WORLD_HEIGHT,
        "target_dummies": get_tree().get_nodes_in_group("target_dummy").size(),
        "enemies": get_tree().get_nodes_in_group("enemy").size(),
        "victory": victory
    }

func _add_terrain(position_value: Vector2, size: Vector2) -> StaticBody2D:
    var body := StaticBody2D.new()
    body.add_to_group("wall_interactable")
    body.position = position_value
    body.collision_layer = 2
    body.collision_mask = 0
    var collision := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = size
    collision.shape = shape
    body.add_child(collision)
    var visual := Polygon2D.new()
    visual.polygon = _rectangle_polygon(size)
    visual.color = Color(0.96, 0.13, 0.11)
    body.add_child(visual)
    add_child(body)
    return body

func _add_breakable(position_value: Vector2, size: Vector2, kind: String, node_name: String) -> Node:
    var block := BreakableScript.new()
    block.name = node_name
    add_child(block)
    block.position = position_value
    block.configure(size, kind, 3)
    return block

func _add_hazard(position_value: Vector2, size: Vector2, node_name: String) -> Node:
    var hazard := HazardScript.new()
    hazard.name = node_name
    add_child(hazard)
    hazard.position = position_value
    hazard.configure(size)
    return hazard


func _add_pushable(
    position_value: Vector2,
    size: Vector2,
    node_name: String
) -> Node:
    var body := PushableBodyScript.new()
    body.name = node_name
    body.position = position_value
    body.configure(size)
    add_child(body)
    return body


func _add_pickup(position_value: Vector2, item_data: Dictionary) -> Node:
    var pickup := ItemPickupScript.new()
    pickup.name = str(item_data.get("id", "ItemPickup"))
    pickup.configure(item_data)
    pickup.position = position_value
    add_child(pickup)
    return pickup

func _add_target_dummy(
    position_value: Vector2,
    size: Vector2,
    node_name: String,
    health_value: int
) -> Node:
    var target := TargetDummyScript.new()
    target.name = node_name
    target.position = position_value
    target.configure(size, node_name, health_value)
    add_child(target)
    return target

func _add_enemy(
    position_value: Vector2,
    node_name: String,
    patrol_half_width: float
) -> Node:
    var enemy := EnemyScript.new()
    enemy.name = node_name
    enemy.position = position_value
    enemy.configure(patrol_half_width)
    add_child(enemy)
    return enemy

func _rectangle_polygon(size: Vector2) -> PackedVector2Array:
    var half := size * 0.5
    return PackedVector2Array([
        Vector2(-half.x, -half.y),
        Vector2(half.x, -half.y),
        Vector2(half.x, half.y),
        Vector2(-half.x, half.y)
    ])
