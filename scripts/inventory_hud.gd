class_name InventoryHud
extends Control

const SLOT_SIZE := Vector2(58, 58)
const SLOT_GAP := 6.0
const GRID_COLUMNS := 8

var slot_views: Array[Panel] = []
var title_label: Label
var count_label: Label
var item_detail_label: Label
var filled_slot_count := 0
var latest_snapshot: Dictionary = {}


func _ready() -> void:
    name = "InventoryHud"
    set_anchors_preset(Control.PRESET_FULL_RECT)
    offset_left = 0.0
    offset_top = 0.0
    offset_right = 0.0
    offset_bottom = 0.0
    mouse_filter = Control.MOUSE_FILTER_STOP
    _build_components()
    visible = false


func _build_components() -> void:
    var shade := ColorRect.new()
    shade.name = "ModalShade"
    shade.set_anchors_preset(Control.PRESET_FULL_RECT)
    shade.color = Color(0.005, 0.012, 0.025, 0.76)
    shade.mouse_filter = Control.MOUSE_FILTER_STOP
    add_child(shade)

    var panel := Panel.new()
    panel.name = "BackpackPanel"
    panel.position = Vector2(435, 112)
    panel.size = Vector2(730, 676)
    panel.add_theme_stylebox_override(
        "panel",
        _panel_style(
            Color(0.025, 0.045, 0.075, 0.98),
            Color(0.35, 0.86, 1.0, 0.92),
            3
        )
    )
    add_child(panel)

    title_label = _label(panel, "Title", Vector2(34, 22), Vector2(300, 40), 30)
    title_label.text = "背包 / BACKPACK"
    title_label.add_theme_color_override("font_color", Color(0.72, 0.94, 1.0))

    count_label = _label(panel, "Count", Vector2(456, 28), Vector2(238, 34), 22)
    count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    count_label.text = "0 / 64"

    var rule := ColorRect.new()
    rule.position = Vector2(34, 72)
    rule.size = Vector2(660, 2)
    rule.color = Color(0.22, 0.52, 0.68, 0.7)
    panel.add_child(rule)

    var grid_origin := Vector2(110, 92)
    for index in range(64):
        var column := index % GRID_COLUMNS
        var row := index / GRID_COLUMNS
        var slot := _create_slot(panel, index)
        slot.position = grid_origin + Vector2(
            float(column) * (SLOT_SIZE.x + SLOT_GAP),
            float(row) * (SLOT_SIZE.y + SLOT_GAP)
        )
        slot_views.append(slot)

    item_detail_label = _label(
        panel,
        "ItemDetail",
        Vector2(34, 620),
        Vector2(500, 34),
        18
    )
    item_detail_label.text = "未选择物品"
    item_detail_label.add_theme_color_override(
        "font_color",
        Color(0.76, 0.81, 0.88)
    )

    var close_label := _label(
        panel,
        "CloseHint",
        Vector2(548, 620),
        Vector2(146, 34),
        18
    )
    close_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    close_label.text = "B 关闭"
    close_label.add_theme_color_override(
        "font_color",
        Color(1.0, 0.86, 0.35)
    )


func _create_slot(parent: Control, index: int) -> Panel:
    var slot := Panel.new()
    slot.name = "Slot%02d" % (index + 1)
    slot.size = SLOT_SIZE
    slot.add_theme_stylebox_override(
        "panel",
        _panel_style(
            Color(0.045, 0.065, 0.095, 0.98),
            Color(0.22, 0.31, 0.42, 0.95),
            1
        )
    )
    parent.add_child(slot)

    var number := _label(slot, "Index", Vector2(5, 2), Vector2(25, 17), 11)
    number.text = "%02d" % (index + 1)
    number.add_theme_color_override("font_color", Color(0.5, 0.58, 0.68))

    var item := _label(slot, "Item", Vector2(7, 16), Vector2(44, 31), 22)
    item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

    var quantity := _label(slot, "Quantity", Vector2(31, 39), Vector2(21, 15), 11)
    quantity.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    return slot


func set_open(is_open: bool, snapshot: Dictionary) -> void:
    if not snapshot.is_empty():
        update_snapshot(snapshot)
    visible = is_open


func update_snapshot(snapshot: Dictionary) -> void:
    latest_snapshot = snapshot
    if slot_views.is_empty():
        return
    var slots: Array = snapshot.get("slots", [])
    filled_slot_count = int(snapshot.get("filled", 0))
    count_label.text = "%d / %d" % [
        filled_slot_count,
        int(snapshot.get("capacity", 64)),
    ]
    item_detail_label.text = "未选择物品"
    for index in range(slot_views.size()):
        var slot := slot_views[index]
        var item: Dictionary = slots[index] if index < slots.size() else {}
        var item_label := slot.get_node("Item") as Label
        var quantity_label := slot.get_node("Quantity") as Label
        if item.is_empty():
            item_label.text = ""
            quantity_label.text = ""
            slot.add_theme_stylebox_override(
                "panel",
                _panel_style(
                    Color(0.045, 0.065, 0.095, 0.98),
                    Color(0.22, 0.31, 0.42, 0.95),
                    1
                )
            )
            continue
        var accent := Color.from_string(
            str(item.get("color", "#FFD84A")),
            Color(1.0, 0.85, 0.29)
        )
        item_label.text = str(item.get("short_name", "物"))
        item_label.add_theme_color_override("font_color", accent)
        quantity_label.text = "×%d" % int(item.get("quantity", 1))
        slot.add_theme_stylebox_override(
            "panel",
            _panel_style(Color(0.075, 0.085, 0.1, 0.98), accent, 2)
        )
        if item_detail_label.text == "未选择物品":
            item_detail_label.text = "%s  ×%d" % [
                item.get("display_name", "物品"),
                int(item.get("quantity", 1)),
            ]


func _label(
    parent: Control,
    node_name: String,
    position_value: Vector2,
    size_value: Vector2,
    font_size: int
) -> Label:
    var label := Label.new()
    label.name = node_name
    label.position = position_value
    label.size = size_value
    label.add_theme_font_size_override("font_size", font_size)
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    parent.add_child(label)
    return label


func _panel_style(
    fill: Color,
    border: Color,
    border_width: int
) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    style.border_width_left = border_width
    style.border_width_top = border_width
    style.border_width_right = border_width
    style.border_width_bottom = border_width
    style.corner_radius_top_left = 5
    style.corner_radius_top_right = 5
    style.corner_radius_bottom_left = 5
    style.corner_radius_bottom_right = 5
    return style
