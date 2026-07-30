class_name GameHUD
extends CanvasLayer

const WeaponHudScript = preload("res://scripts/weapon_hud.gd")
const InventoryHudScript = preload("res://scripts/inventory_hud.gd")

var health_label: Label
var dash_label: Label
var grip_bar: ProgressBar
var message_label: Label
var weapon_label: Label
var weapon_hud
var inventory_hud
var interaction_label: Label

func _ready() -> void:
    add_to_group("hud")
    layer = 20
    _build_ui()

func _build_ui() -> void:
    var panel := ColorRect.new()
    panel.position = Vector2(20, 18)
    panel.size = Vector2(455, 148)
    panel.color = Color(0.03, 0.04, 0.07, 0.82)
    add_child(panel)

    health_label = Label.new()
    health_label.position = Vector2(40, 32)
    health_label.add_theme_font_size_override("font_size", 24)
    health_label.text = "生命  ■ ■ ■"
    add_child(health_label)

    dash_label = Label.new()
    dash_label.position = Vector2(40, 68)
    dash_label.add_theme_font_size_override("font_size", 20)
    dash_label.text = "冲刺：可用"
    add_child(dash_label)

    var grip_caption := Label.new()
    grip_caption.position = Vector2(180, 72)
    grip_caption.text = "拉墙"
    add_child(grip_caption)

    grip_bar = ProgressBar.new()
    grip_bar.position = Vector2(235, 70)
    grip_bar.size = Vector2(165, 22)
    grip_bar.min_value = 0.0
    grip_bar.max_value = 1.0
    grip_bar.value = 1.0
    grip_bar.show_percentage = false
    add_child(grip_bar)

    weapon_label = Label.new()
    weapon_label.position = Vector2(40, 105)
    weapon_label.add_theme_font_size_override("font_size", 17)
    weapon_label.text = "武器 正在载入"
    add_child(weapon_label)

    weapon_hud = WeaponHudScript.new()
    add_child(weapon_hud)

    var controls := Label.new()
    controls.position = Vector2(22, 820)
    controls.size = Vector2(1080, 66)
    controls.add_theme_font_size_override("font_size", 16)
    controls.text = "A/D 移动/拉墙/推动红箱  Space 跳跃/二段跳/滞空  Shift 水平冲刺  鼠标瞄准/左键射击\nE 拾取/交互  B 背包  滚轮切枪  S 快速下落  R 重置"
    controls.modulate = Color(1, 1, 1, 0.9)
    add_child(controls)

    interaction_label = Label.new()
    interaction_label.name = "InteractionPrompt"
    interaction_label.position = Vector2(570, 708)
    interaction_label.size = Vector2(460, 58)
    interaction_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    interaction_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
    interaction_label.add_theme_font_size_override("font_size", 24)
    interaction_label.add_theme_color_override(
        "font_color",
        Color(1.0, 0.9, 0.35)
    )
    interaction_label.add_theme_color_override(
        "font_shadow_color",
        Color(0.0, 0.0, 0.0, 0.9)
    )
    interaction_label.add_theme_constant_override("shadow_offset_x", 2)
    interaction_label.add_theme_constant_override("shadow_offset_y", 2)
    interaction_label.visible = false
    add_child(interaction_label)

    message_label = Label.new()
    message_label.position = Vector2(490, 46)
    message_label.size = Vector2(620, 90)
    message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    message_label.add_theme_font_size_override("font_size", 29)
    message_label.text = "拾取物品，推动红箱，射毁黄色结构，抵达出口"
    add_child(message_label)

    inventory_hud = InventoryHudScript.new()
    add_child(inventory_hud)

func bind_player(player: Node) -> void:
    player.health_changed.connect(_on_health_changed)
    player.movement_status.connect(_on_movement_status)
    player.weapon_status_changed.connect(_on_weapon_status_changed)
    player.inventory_changed.connect(_on_inventory_changed)
    player.inventory_visibility_changed.connect(
        _on_inventory_visibility_changed
    )
    player.interaction_prompt_changed.connect(
        _on_interaction_prompt_changed
    )
    _on_health_changed(player.health, player.max_health)
    _on_movement_status(player.dashes_available > 0, 1.0)
    _on_weapon_status_changed(player.get_weapon_status())
    _on_inventory_changed(player.get_inventory_status())
    _on_inventory_visibility_changed(player.inventory_open)

func _on_health_changed(current: int, maximum: int) -> void:
    var hearts := ""
    for i in maximum:
        hearts += "■ " if i < current else "□ "
    health_label.text = "生命  " + hearts

func _on_movement_status(dash_ready: bool, grip_ratio: float) -> void:
    dash_label.text = "冲刺：" + ("可用" if dash_ready else "恢复中")
    dash_label.modulate = Color(0.35, 0.85, 1.0) if dash_ready else Color(0.55, 0.55, 0.6)
    grip_bar.value = grip_ratio

func _on_weapon_status_changed(status: Dictionary) -> void:
    if not status.get("ready", false):
        weapon_label.text = "武器库配置错误"
        weapon_label.modulate = Color(1.0, 0.35, 0.3)
        return
    weapon_label.text = "武器库 %d 把  |  v%s" % [
        status.get("library_count", 0),
        status.get("library_version", "?"),
    ]
    weapon_label.modulate = Color(1.0, 0.9, 0.45)
    if weapon_hud != null:
        weapon_hud.update_view_model(status.get("hud_view_model", {}))


func _on_inventory_changed(snapshot: Dictionary) -> void:
    if inventory_hud != null:
        inventory_hud.update_snapshot(snapshot)


func _on_inventory_visibility_changed(is_open: bool) -> void:
    if inventory_hud != null:
        inventory_hud.set_open(is_open, inventory_hud.latest_snapshot)
    if interaction_label != null and is_open:
        interaction_label.visible = false


func _on_interaction_prompt_changed(
    prompt: String,
    is_visible: bool
) -> void:
    interaction_label.text = prompt
    interaction_label.visible = is_visible

func show_victory() -> void:
    message_label.text = "原型关卡完成！按 R 重新开始"
    message_label.modulate = Color(0.45, 1.0, 0.55)

