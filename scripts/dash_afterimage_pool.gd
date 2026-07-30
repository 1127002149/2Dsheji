class_name DashAfterimagePool
extends Node2D


class DashGhost:
    extends Node2D

    var active := false
    var lifetime := 0.22
    var remaining := 0.0
    var facing := 1
    var aim_direction := Vector2.RIGHT
    var initial_alpha := 0.44

    func capture(
        world_position: Vector2,
        new_facing: int,
        new_aim_direction: Vector2,
        new_lifetime: float
    ) -> void:
        global_position = world_position
        facing = new_facing
        aim_direction = new_aim_direction.normalized()
        if aim_direction.length_squared() <= 0.001:
            aim_direction = Vector2.RIGHT * float(facing)
        lifetime = new_lifetime
        remaining = new_lifetime
        active = true
        visible = true
        queue_redraw()

    func advance(delta: float) -> void:
        if not active:
            return
        remaining = maxf(0.0, remaining - delta)
        if remaining <= 0.0:
            deactivate()
            return
        queue_redraw()

    func accelerate_fade(maximum_remaining: float) -> void:
        if not active:
            return
        remaining = minf(remaining, maximum_remaining)
        queue_redraw()

    func deactivate() -> void:
        active = false
        remaining = 0.0
        visible = false
        queue_redraw()

    func _draw() -> void:
        if not active:
            return
        var life_ratio := clampf(remaining / maxf(lifetime, 0.001), 0.0, 1.0)
        var alpha := initial_alpha * life_ratio * life_ratio
        var body_color := Color(0.18, 0.48, 1.0, alpha)
        draw_line(
            Vector2(-float(facing) * 20.0, -2.0),
            Vector2(-float(facing) * 31.0, -2.0),
            Color(0.3, 0.75, 1.0, alpha * 0.55),
            2.0,
            true,
        )
        draw_rect(Rect2(-17, -23, 34, 46), body_color, true)
        draw_rect(Rect2(-11, -35, 22, 14), body_color.lightened(0.1), true)
        draw_line(
            Vector2(0, -5),
            aim_direction * 30.0,
            Color(0.58, 0.78, 1.0, alpha * 0.68),
            4.0,
            true,
        )


var hard_limit := 8
var active_budget := 6
var sample_interval := 0.045
var sample_distance := 35.0
var ghost_lifetime := 0.22
var elapsed_since_sample := 0.0
var last_sample_position := Vector2.ZERO
var dash_active := false
var ghosts: Array[DashGhost] = []


func _ready() -> void:
    set_as_top_level(true)
    global_transform = Transform2D.IDENTITY
    z_index = -2
    if ghosts.is_empty():
        _create_pool()


func configure(
    new_hard_limit: int = 8,
    new_active_budget: int = 6,
    new_sample_interval: float = 0.045,
    new_sample_distance: float = 35.0,
    new_lifetime: float = 0.22
) -> void:
    hard_limit = clampi(new_hard_limit, 1, 8)
    active_budget = clampi(new_active_budget, 1, hard_limit)
    sample_interval = maxf(0.001, new_sample_interval)
    sample_distance = maxf(1.0, new_sample_distance)
    ghost_lifetime = maxf(0.02, new_lifetime)
    if ghosts.size() != hard_limit:
        _create_pool()


func _create_pool() -> void:
    for ghost in ghosts:
        if is_instance_valid(ghost):
            ghost.free()
    ghosts.clear()
    for index in range(hard_limit):
        var ghost := DashGhost.new()
        ghost.name = "DashGhost%02d" % index
        ghost.visible = false
        add_child(ghost)
        ghosts.append(ghost)


func _process(delta: float) -> void:
    advance_lifetimes(delta)


func update_dash(
    delta: float,
    is_dashing: bool,
    current_speed: float,
    dash_speed: float,
    world_position: Vector2,
    facing: int,
    aim_direction: Vector2
) -> void:
    if not is_dashing:
        dash_active = false
        elapsed_since_sample = 0.0
        return
    if current_speed < dash_speed * 0.7:
        return

    if not dash_active:
        dash_active = true
        elapsed_since_sample = 0.0
        last_sample_position = world_position
        _spawn_ghost(world_position, facing, aim_direction)
        return

    elapsed_since_sample += delta
    var distance_since_sample := last_sample_position.distance_to(world_position)
    if elapsed_since_sample < sample_interval and distance_since_sample < sample_distance:
        return
    elapsed_since_sample = 0.0
    last_sample_position = world_position
    _spawn_ghost(world_position, facing, aim_direction)


func _spawn_ghost(
    world_position: Vector2,
    facing: int,
    aim_direction: Vector2
) -> void:
    if get_active_count() >= active_budget:
        return
    for ghost in ghosts:
        if not ghost.active:
            ghost.capture(world_position, facing, aim_direction, ghost_lifetime)
            return


func advance_lifetimes(delta: float) -> void:
    for ghost in ghosts:
        ghost.advance(delta)


func interrupt() -> void:
    dash_active = false
    elapsed_since_sample = 0.0
    for ghost in ghosts:
        ghost.accelerate_fade(0.08)


func clear_all() -> void:
    dash_active = false
    elapsed_since_sample = 0.0
    for ghost in ghosts:
        ghost.deactivate()


func get_active_count() -> int:
    var count := 0
    for ghost in ghosts:
        if ghost.active:
            count += 1
    return count


func get_pool_size() -> int:
    return ghosts.size()


func has_collision_nodes() -> bool:
    for child in find_children("*", "", true, false):
        if child is CollisionObject2D or child is CollisionShape2D:
            return true
    return false
