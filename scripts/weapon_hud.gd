class_name WeaponHud
extends Control

const PANEL_COLOR := Color(0.025, 0.04, 0.07, 0.9)
const PREVIEW_COLOR := Color(0.035, 0.055, 0.09, 0.82)

var current_card: Panel
var previous_card: Panel
var next_card: Panel
var current_name_label: Label
var current_ammo_label: Label
var current_role_label: Label
var current_traits_label: Label
var previous_name_label: Label
var next_name_label: Label
var status_label: Label
var switch_progress: ProgressBar
var latest_view_model: Dictionary = {}


func _ready() -> void:
    name = "WeaponHud"
    set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
    offset_left = -426.0
    offset_top = -164.0
    offset_right = -24.0
    offset_bottom = -24.0
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _build_components()


func _build_components() -> void:
    previous_card = _create_card(
        "PreviousCard",
        Vector2(0, 0),
        Vector2(196, 46),
        PREVIEW_COLOR,
        Color(0.26, 0.48, 0.62, 0.72),
        1.0
    )
    previous_name_label = _create_label(
        previous_card,
        "PreviousName",
        Vector2(12, 10),
        Vector2(172, 26),
        15
    )

    next_card = _create_card(
        "NextCard",
        Vector2(206, 0),
        Vector2(196, 46),
        PREVIEW_COLOR,
        Color(0.26, 0.48, 0.62, 0.72),
        1.0
    )
    next_name_label = _create_label(
        next_card,
        "NextName",
        Vector2(12, 10),
        Vector2(172, 26),
        15
    )
    next_name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

    current_card = _create_card(
        "CurrentCard",
        Vector2(0, 52),
        Vector2(402, 88),
        PANEL_COLOR,
        Color(0.38, 0.86, 1.0, 0.92),
        2.0
    )
    var slot_badge := Label.new()
    slot_badge.name = "SlotBadge"
    slot_badge.position = Vector2(12, 8)
    slot_badge.size = Vector2(34, 32)
    slot_badge.text = "01"
    slot_badge.add_theme_font_size_override("font_size", 20)
    slot_badge.add_theme_color_override("font_color", Color(0.45, 0.9, 1.0))
    current_card.add_child(slot_badge)

    current_name_label = _create_label(
        current_card,
        "CurrentName",
        Vector2(52, 7),
        Vector2(210, 30),
        23
    )
    current_ammo_label = _create_label(
        current_card,
        "CurrentAmmo",
        Vector2(266, 5),
        Vector2(122, 34),
        26
    )
    current_ammo_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
    current_role_label = _create_label(
        current_card,
        "CurrentRole",
        Vector2(52, 38),
        Vector2(200, 22),
        14
    )
    current_role_label.add_theme_color_override(
        "font_color",
        Color(0.72, 0.78, 0.86)
    )
    current_traits_label = _create_label(
        current_card,
        "CurrentTraits",
        Vector2(52, 60),
        Vector2(250, 20),
        13
    )
    current_traits_label.add_theme_color_override(
        "font_color",
        Color(0.92, 0.82, 0.38)
    )
    status_label = _create_label(
        current_card,
        "Status",
        Vector2(300, 46),
        Vector2(88, 22),
        13
    )
    status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

    switch_progress = ProgressBar.new()
    switch_progress.name = "SwitchProgress"
    switch_progress.position = Vector2(8, 81)
    switch_progress.size = Vector2(386, 4)
    switch_progress.min_value = 0.0
    switch_progress.max_value = 1.0
    switch_progress.show_percentage = false
    switch_progress.visible = false
    current_card.add_child(switch_progress)


func _create_card(
    node_name: String,
    position_value: Vector2,
    size_value: Vector2,
    fill: Color,
    border: Color,
    border_width: float
) -> Panel:
    var panel := Panel.new()
    panel.name = node_name
    panel.position = position_value
    panel.size = size_value
    panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
    panel.add_theme_stylebox_override(
        "panel",
        _panel_style(fill, border, border_width)
    )
    add_child(panel)
    return panel


func _create_label(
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
    label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
    label.add_theme_font_size_override("font_size", font_size)
    parent.add_child(label)
    return label


func _panel_style(
    fill: Color,
    border: Color,
    border_width: float
) -> StyleBoxFlat:
    var style := StyleBoxFlat.new()
    style.bg_color = fill
    style.border_color = border
    var width := int(round(border_width))
    style.border_width_left = width
    style.border_width_top = width
    style.border_width_right = width
    style.border_width_bottom = width
    style.corner_radius_top_left = 6
    style.corner_radius_top_right = 6
    style.corner_radius_bottom_left = 6
    style.corner_radius_bottom_right = 6
    return style


func update_view_model(view_model: Dictionary) -> void:
    if view_model.is_empty() or current_card == null:
        return
    latest_view_model = view_model
    var current: Dictionary = view_model.get("current", {})
    var previous: Dictionary = view_model.get("previous", {})
    var next: Dictionary = view_model.get("next", {})
    var current_slot := int(current.get("slot_index", 0)) + 1
    var slot_badge := current_card.get_node("SlotBadge") as Label
    slot_badge.text = "%02d" % current_slot
    current_name_label.text = str(current.get("display_name", "未装备"))
    current_ammo_label.text = str(current.get("ammo_text", "--"))
    current_role_label.text = str(current.get("role", ""))
    var traits: Array = current.get("traits", [])
    current_traits_label.text = " / ".join(
        traits.slice(0, mini(2, traits.size()))
    )
    previous_name_label.text = "滚轮↑  [%d] %s" % [
        int(previous.get("slot_index", 0)) + 1,
        previous.get("display_name", "--"),
    ]
    next_name_label.text = "[%d] %s  滚轮↓" % [
        int(next.get("slot_index", 0)) + 1,
        next.get("display_name", "--"),
    ]

    var phase := str(view_model.get("phase", "Ready"))
    var reason := str(view_model.get("block_reason", ""))
    status_label.text = reason
    if reason.is_empty():
        match phase:
            "Holster":
                status_label.text = "收枪"
            "Equip":
                status_label.text = "装备"
            _:
                status_label.text = "就绪"
    switch_progress.visible = phase != "Ready"
    switch_progress.value = float(view_model.get("switch_progress", 1.0))
    var expanded := bool(view_model.get("expanded", false))
    previous_card.modulate.a = 1.0 if expanded else 0.42
    next_card.modulate.a = 1.0 if expanded else 0.42

    var accent := Color.from_string(
        str(current.get("hud_color", "#65D9FF")),
        Color(0.38, 0.86, 1.0)
    )
    current_card.add_theme_stylebox_override(
        "panel",
        _panel_style(PANEL_COLOR, accent, 2.0)
    )
    slot_badge.add_theme_color_override("font_color", accent)
