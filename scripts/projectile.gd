class_name Projectile
extends Node2D

const CombatResolverScript = preload("res://scripts/combat_resolver.gd")

var direction := Vector2.RIGHT
var motion_velocity := Vector2.ZERO
var source_body: CollisionObject2D
var age := 0.0
var shot_context: Dictionary = {}
var weapon_definition: Dictionary = {}
var last_damage_event: Dictionary = {}
var combat_resolver
var hit_sequence := 0
var hitscan_resolved := false
var trace_endpoint := Vector2.ZERO
var projectile_color := Color(1.0, 0.92, 0.45)

const WORLD_GRAVITY := 1700.0
const HITSCAN_TRACER_LIFETIME := 0.045
const PROJECTILE_LIFETIME_MULTIPLIER := 2.0
const PROJECTILE_LINE_LENGTH := 34.0
const PROJECTILE_LINE_WIDTH := 3.0

func setup_from_shot(
    new_shot_context: Dictionary,
    compiled_weapon_definition: Dictionary,
    owner_body: CollisionObject2D
) -> void:
    shot_context = new_shot_context
    weapon_definition = compiled_weapon_definition
    direction = Vector2(shot_context.get("aim_direction", Vector2.RIGHT)).normalized()
    motion_velocity = direction * float(weapon_definition.get("speed", 0.0))
    source_body = owner_body
    rotation = direction.angle()
    projectile_color = Color.from_string(
        str(weapon_definition.get("hud_color", "#FFE66D")),
        Color(1.0, 0.92, 0.45)
    )
    queue_redraw()

func _ready() -> void:
    add_to_group("projectile")
    combat_resolver = CombatResolverScript.new()
    z_index = 12
    queue_redraw()

func _physics_process(delta: float) -> void:
    if str(weapon_definition.get("delivery_type", "projectile")) == "hitscan":
        _process_hitscan(delta)
        return
    motion_velocity.y += (
        WORLD_GRAVITY
        * float(weapon_definition.get("gravity_scale", 0.0))
        * delta
    )
    if motion_velocity.length_squared() > 0.001:
        direction = motion_velocity.normalized()
        rotation = direction.angle()
    var start := global_position
    var finish := start + motion_velocity * delta
    var hit := _raycast(start, finish)
    if not hit.is_empty():
        global_position = hit.position
        var collider: Object = hit.collider
        resolve_hit(collider, hit.position)
        queue_free()
        return
    global_position = finish
    age += delta
    if age >= (
        float(weapon_definition.get("lifetime", 0.0))
        * PROJECTILE_LIFETIME_MULTIPLIER
    ):
        queue_free()


func _process_hitscan(delta: float) -> void:
    if not hitscan_resolved:
        hitscan_resolved = true
        var start := global_position
        var finish := start + direction * float(
            weapon_definition.get("guide_range", 450.0)
        )
        var hit := _raycast(start, finish)
        if not hit.is_empty():
            finish = hit.position
            resolve_hit(hit.collider, hit.position)
        trace_endpoint = to_local(finish)
        queue_redraw()
        return
    age += delta
    if age >= HITSCAN_TRACER_LIFETIME:
        queue_free()


func _raycast(start: Vector2, finish: Vector2) -> Dictionary:
    var query := PhysicsRayQueryParameters2D.create(start, finish)
    query.collide_with_areas = true
    query.collide_with_bodies = true
    if is_instance_valid(source_body):
        query.exclude = [source_body.get_rid()]
    return get_world_2d().direct_space_state.intersect_ray(query)


func get_motion_velocity() -> Vector2:
    return motion_velocity


func get_visual_metrics() -> Dictionary:
    var metrics := {
        "shape": "line",
        "line_length": PROJECTILE_LINE_LENGTH,
        "line_width": PROJECTILE_LINE_WIDTH,
    }
    metrics.make_read_only()
    return metrics

func resolve_hit(target: Object, hit_position: Vector2) -> bool:
    if combat_resolver == null:
        combat_resolver = CombatResolverScript.new()
    hit_sequence += 1
    var shot_id := str(shot_context.get("shot_id", "unknown-shot"))
    var hit_id := "%s:hit:%d" % [shot_id, hit_sequence]
    var target_snapshot: Dictionary = combat_resolver.make_target_snapshot(target)
    var hit_context := {
        "event_id": "%s:damage" % hit_id,
        "shot_id": shot_id,
        "hit_id": hit_id,
        "hit_position": hit_position,
        "distance_multiplier": 1.0,
        "weak_point_multiplier": 1.0,
        "critical_multiplier": 1.0,
        "target_multiplier": _target_damage_multiplier(target, target_snapshot)
    }
    hit_context.make_read_only()
    var owner_snapshot: Dictionary = shot_context.get("owner_snapshot", {})
    last_damage_event = combat_resolver.resolve_damage(
        weapon_definition,
        owner_snapshot,
        target_snapshot,
        hit_context
    )
    return combat_resolver.commit_damage(target, last_damage_event)


func _target_damage_multiplier(
    target: Object,
    target_snapshot: Dictionary
) -> float:
    var tags: Array = target_snapshot.get("tags", [])
    var is_structure := (
        "breakable" in tags
        or (
            target is Node
            and (target as Node).is_in_group("breakable")
        )
    )
    if not is_structure:
        return 1.0
    return float(weapon_definition.get("structure_damage_multiplier", 1.0))

func _draw() -> void:
    if str(weapon_definition.get("delivery_type", "projectile")) == "hitscan":
        if hitscan_resolved:
            draw_line(
                Vector2.ZERO,
                trace_endpoint,
                Color(projectile_color, 0.72),
                3.0
            )
            draw_circle(trace_endpoint, 3.0, projectile_color)
        return
    var metrics := get_visual_metrics()
    var line_length := float(metrics["line_length"])
    var line_width := float(metrics["line_width"])
    var start := Vector2(-line_length * 0.72, 0.0)
    var finish := Vector2(line_length * 0.28, 0.0)
    draw_line(
        start,
        finish,
        Color(projectile_color, 0.24),
        line_width * 2.2,
    )
    draw_line(
        start,
        finish,
        projectile_color.lightened(0.28),
        line_width,
    )

