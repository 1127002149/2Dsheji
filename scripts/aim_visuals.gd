class_name AimVisuals
extends Node2D


class GuidePainter:
    extends Node2D

    var controller

    func _draw() -> void:
        if controller != null:
            controller.paint_guide(self)


class CrosshairPainter:
    extends Node2D

    var controller

    func _draw() -> void:
        if controller != null:
            controller.paint_crosshair(self)


const WORLD_MASK := 2 | 4
const ZERO_AIM_EPSILON := 0.001
const OWNER_AIM_DEADZONE := 32.0
const MAX_GUIDE_RANGE := 450.0
const ORIGIN_BLOCK_DISTANCE := 18.0
const GUIDE_NEAR_WIDTH := 4.0
const GUIDE_FAR_WIDTH_SCALE := 1.5
const GUIDE_NEAR_COLOR := Color(0.65, 0.96, 1.0, 1.0)
const GUIDE_FAR_COLOR := Color(0.65, 0.96, 1.0, 0.0)

var owner_body: CollisionObject2D
var muzzle_marker: Node2D
var guide_range := MAX_GUIDE_RANGE
var event_sequence := 0
var latest_context: Dictionary = {}
var guide_painter: GuidePainter
var crosshair_painter: CrosshairPainter


func _ready() -> void:
    set_as_top_level(true)
    global_transform = Transform2D.IDENTITY
    _ensure_painters()


func configure(
    new_owner_body: CollisionObject2D,
    new_muzzle_marker: Node2D,
    new_guide_range: float = MAX_GUIDE_RANGE
) -> void:
    owner_body = new_owner_body
    muzzle_marker = new_muzzle_marker
    guide_range = clampf(new_guide_range, 1.0, MAX_GUIDE_RANGE)
    _ensure_painters()


func set_guide_range(new_guide_range: float) -> void:
    guide_range = clampf(new_guide_range, 1.0, MAX_GUIDE_RANGE)


func _ensure_painters() -> void:
    if guide_painter == null:
        guide_painter = GuidePainter.new()
        guide_painter.name = "GuidePainter"
        guide_painter.controller = self
        guide_painter.z_index = 8
        add_child(guide_painter)
    if crosshair_painter == null:
        crosshair_painter = CrosshairPainter.new()
        crosshair_painter.name = "CrosshairPainter"
        crosshair_painter.controller = self
        crosshair_painter.z_index = 80
        add_child(crosshair_painter)


func update_aim(
    mouse_world: Vector2,
    fallback_direction: Vector2,
    can_fire: bool
) -> Dictionary:
    if not is_instance_valid(owner_body) or not is_instance_valid(muzzle_marker):
        latest_context = {}
        _queue_visual_redraw()
        return latest_context

    event_sequence += 1
    var shot_origin := muzzle_marker.global_position
    var raw_direction := mouse_world - shot_origin
    var use_fallback := (
        raw_direction.length_squared() <= ZERO_AIM_EPSILON
        or owner_body.global_position.distance_to(mouse_world)
        <= OWNER_AIM_DEADZONE
    )
    var aim_direction := (
        fallback_direction.normalized()
        if use_fallback
        else raw_direction.normalized()
    )
    if aim_direction.length_squared() <= ZERO_AIM_EPSILON:
        aim_direction = Vector2.RIGHT

    var mouse_distance := shot_origin.distance_to(mouse_world)
    var guide_distance := minf(mouse_distance, guide_range)
    var query_end := shot_origin + aim_direction * guide_distance
    var first_hit: Dictionary = {}
    if guide_distance > ZERO_AIM_EPSILON:
        first_hit = _raycast(shot_origin, query_end)
    var origin_blocked := (
        not first_hit.is_empty()
        and shot_origin.distance_to(
            first_hit.get("position", query_end)
        ) <= ORIGIN_BLOCK_DISTANCE
    )

    var block_point := query_end
    var state := "Normal"
    var is_blocked := false
    var guide_visible := can_fire
    if not can_fire:
        state = "Disabled"
        guide_visible = false
    elif not first_hit.is_empty():
        block_point = first_hit.get("position", query_end)
        is_blocked = true
        var collider: Object = first_hit.get("collider")
        state = (
            "Breakable"
            if collider != null
            and collider is Node
            and collider.is_in_group("breakable")
            else "Blocked"
        )
    elif mouse_distance > guide_range:
        state = "OutOfRange"

    latest_context = {
        "event_id": "aim:%d" % event_sequence,
        "mouse_world": mouse_world,
        "muzzle_position": shot_origin,
        "visual_muzzle_position": muzzle_marker.global_position,
        "shot_origin": shot_origin,
        "aim_direction": aim_direction,
        "first_hit": first_hit,
        "block_point": block_point,
        "distance": mouse_distance,
        "is_blocked": is_blocked,
        "muzzle_blocked": origin_blocked,
        "origin_blocked": origin_blocked,
        "state": state,
        "guide_start": shot_origin,
        "guide_end": block_point,
        "guide_visible": guide_visible,
        "guide_range": guide_range,
    }
    latest_context.make_read_only()
    _queue_visual_redraw()
    return latest_context


func _raycast(start: Vector2, finish: Vector2) -> Dictionary:
    if start.distance_squared_to(finish) <= ZERO_AIM_EPSILON:
        return {}
    var query := PhysicsRayQueryParameters2D.create(start, finish, WORLD_MASK)
    query.collide_with_areas = true
    query.collide_with_bodies = true
    if is_instance_valid(owner_body):
        query.exclude = [owner_body.get_rid()]
    return get_world_2d().direct_space_state.intersect_ray(query)


func get_aim_context() -> Dictionary:
    return latest_context


func is_muzzle_blocked() -> bool:
    return bool(latest_context.get("muzzle_blocked", false))


func build_guide_gradient(
    start: Vector2,
    finish: Vector2,
    near_width: float = GUIDE_NEAR_WIDTH,
    far_width_scale: float = GUIDE_FAR_WIDTH_SCALE
) -> Dictionary:
    var direction := start.direction_to(finish)
    if direction.length_squared() <= ZERO_AIM_EPSILON:
        direction = Vector2.RIGHT
    var normal := direction.orthogonal()
    var near_half_width := maxf(near_width, 0.0) * 0.5
    var far_half_width := near_half_width * maxf(far_width_scale, 0.0)
    var geometry := {
        "points": PackedVector2Array(
            [
                start + normal * near_half_width,
                finish + normal * far_half_width,
                finish - normal * far_half_width,
                start - normal * near_half_width,
            ]
        ),
        "colors": PackedColorArray(
            [
                GUIDE_NEAR_COLOR,
                GUIDE_FAR_COLOR,
                GUIDE_FAR_COLOR,
                GUIDE_NEAR_COLOR,
            ]
        ),
    }
    geometry.make_read_only()
    return geometry


func _queue_visual_redraw() -> void:
    if guide_painter != null:
        guide_painter.queue_redraw()
    if crosshair_painter != null:
        crosshair_painter.queue_redraw()


func paint_guide(canvas: Node2D) -> void:
    if latest_context.is_empty() or not bool(latest_context.get("guide_visible", false)):
        return
    var start: Vector2 = latest_context.get("guide_start", Vector2.ZERO)
    var finish: Vector2 = latest_context.get("guide_end", start)
    var direction: Vector2 = latest_context.get("aim_direction", Vector2.RIGHT)
    var length := start.distance_to(finish)
    canvas.draw_circle(start, 7.0, Color(0.02, 0.08, 0.13, 0.92))
    canvas.draw_arc(
        start,
        8.5,
        0.0,
        TAU,
        24,
        Color(0.65, 0.96, 1.0, 0.95),
        2.0,
        true
    )
    canvas.draw_circle(start, 2.5, Color(1.0, 0.86, 0.3, 0.98))
    if length <= 1.0:
        return

    var normal := direction.orthogonal()
    var gradient := build_guide_gradient(
        start,
        finish,
        GUIDE_NEAR_WIDTH,
        GUIDE_FAR_WIDTH_SCALE,
    )
    canvas.draw_polygon(
        gradient.get("points", PackedVector2Array()),
        gradient.get("colors", PackedColorArray()),
    )

    if bool(latest_context.get("is_blocked", false)):
        var marker_color := (
            Color(1.0, 0.88, 0.18, 0.9)
            if latest_context.get("state") == "Breakable"
            else Color(1.0, 0.35, 0.28, 0.92)
        )
        canvas.draw_line(
            finish - normal * 8.0,
            finish + normal * 8.0,
            marker_color,
            2.5,
            true,
        )


func paint_crosshair(canvas: Node2D) -> void:
    if latest_context.is_empty():
        return
    var center: Vector2 = latest_context.get("mouse_world", Vector2.ZERO)
    var state := str(latest_context.get("state", "Normal"))
    var alpha := 0.35 if state == "Disabled" else 0.95
    var color := Color(0.78, 0.96, 1.0, alpha)
    if state == "Breakable":
        color = Color(1.0, 0.9, 0.18, alpha)
    elif state == "Blocked":
        color = Color(1.0, 0.36, 0.3, alpha)
    elif state == "OutOfRange":
        color = Color(0.7, 0.74, 0.8, alpha)

    match state:
        "Breakable":
            _draw_breakable_crosshair(canvas, center, color)
        "Blocked":
            _draw_segmented_ring(canvas, center, 14.0, color)
            canvas.draw_line(
                center + Vector2(-10.0, 10.0),
                center + Vector2(10.0, -10.0),
                color,
                3.0,
                true,
            )
        "OutOfRange":
            _draw_dashed_ring(canvas, center, 16.0, color)
            canvas.draw_line(
                center + Vector2(-7.0, 21.0),
                center + Vector2(7.0, 21.0),
                color,
                2.0,
                true,
            )
        "Disabled":
            _draw_segmented_ring(canvas, center, 14.0, color)
            canvas.draw_line(center + Vector2(-7, -7), center + Vector2(7, 7), color, 2.0)
            canvas.draw_line(center + Vector2(-7, 7), center + Vector2(7, -7), color, 2.0)
        "Target":
            _draw_segmented_ring(canvas, center, 12.0, color)
            _draw_inner_ticks(canvas, center, color)
        "WeakPoint":
            _draw_segmented_ring(canvas, center, 14.0, color)
            var diamond := PackedVector2Array(
                [
                    center + Vector2(0, -6),
                    center + Vector2(6, 0),
                    center + Vector2(0, 6),
                    center + Vector2(-6, 0),
                    center + Vector2(0, -6),
                ]
            )
            canvas.draw_polyline(diamond, color, 2.0, true)
        _:
            _draw_segmented_ring(canvas, center, 14.0, color)
    canvas.draw_circle(center, 2.0, color)


func _draw_segmented_ring(
    canvas: Node2D,
    center: Vector2,
    radius: float,
    color: Color
) -> void:
    for quadrant in range(4):
        var start_angle := float(quadrant) * PI * 0.5 + 0.18
        canvas.draw_arc(
            center,
            radius,
            start_angle,
            start_angle + PI * 0.5 - 0.36,
            10,
            color,
            2.0,
            true,
        )


func _draw_dashed_ring(
    canvas: Node2D,
    center: Vector2,
    radius: float,
    color: Color
) -> void:
    for segment in range(8):
        var start_angle := float(segment) * TAU / 8.0
        canvas.draw_arc(
            center,
            radius,
            start_angle,
            start_angle + TAU / 16.0,
            5,
            color,
            2.0,
            true,
        )


func _draw_breakable_crosshair(
    canvas: Node2D,
    center: Vector2,
    color: Color
) -> void:
    var outer := 15.0
    var corner := 7.0
    for x_sign in [-1.0, 1.0]:
        for y_sign in [-1.0, 1.0]:
            var corner_point := center + Vector2(x_sign, y_sign) * outer
            canvas.draw_line(
                corner_point,
                corner_point - Vector2(x_sign * corner, 0.0),
                color,
                2.4,
                true,
            )
            canvas.draw_line(
                corner_point,
                corner_point - Vector2(0.0, y_sign * corner),
                color,
                2.4,
                true,
            )
    canvas.draw_polyline(
        PackedVector2Array(
            [
                center + Vector2(-5, -8),
                center + Vector2(2, -2),
                center + Vector2(-2, 3),
                center + Vector2(6, 8),
            ]
        ),
        color,
        2.0,
        true,
    )


func _draw_inner_ticks(canvas: Node2D, center: Vector2, color: Color) -> void:
    canvas.draw_line(center + Vector2(-8, 0), center + Vector2(-4, 0), color, 2.0)
    canvas.draw_line(center + Vector2(8, 0), center + Vector2(4, 0), color, 2.0)
    canvas.draw_line(center + Vector2(0, -8), center + Vector2(0, -4), color, 2.0)
    canvas.draw_line(center + Vector2(0, 8), center + Vector2(0, 4), color, 2.0)
