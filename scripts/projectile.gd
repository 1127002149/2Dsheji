class_name Projectile
extends Node2D

const CombatResolverScript = preload("res://scripts/combat_resolver.gd")

var direction := Vector2.RIGHT
var source_body: CollisionObject2D
var age := 0.0
var shot_context: Dictionary = {}
var weapon_definition: Dictionary = {}
var last_damage_event: Dictionary = {}
var combat_resolver
var hit_sequence := 0

func setup_from_shot(
    new_shot_context: Dictionary,
    compiled_weapon_definition: Dictionary,
    owner_body: CollisionObject2D
) -> void:
    shot_context = new_shot_context
    weapon_definition = compiled_weapon_definition
    direction = Vector2(shot_context.get("aim_direction", Vector2.RIGHT)).normalized()
    source_body = owner_body
    rotation = direction.angle()

func _ready() -> void:
    add_to_group("projectile")
    combat_resolver = CombatResolverScript.new()
    z_index = 12
    queue_redraw()

func _physics_process(delta: float) -> void:
    var start := global_position
    var finish := start + direction * float(weapon_definition.get("speed", 0.0)) * delta
    var query := PhysicsRayQueryParameters2D.create(start, finish)
    query.collide_with_areas = true
    query.collide_with_bodies = true
    if is_instance_valid(source_body):
        query.exclude = [source_body.get_rid()]
    var hit := get_world_2d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        global_position = hit.position
        var collider: Object = hit.collider
        resolve_hit(collider, hit.position)
        queue_free()
        return
    global_position = finish
    age += delta
    if age >= float(weapon_definition.get("lifetime", 0.0)):
        queue_free()

func resolve_hit(target: Object, hit_position: Vector2) -> bool:
    if combat_resolver == null:
        combat_resolver = CombatResolverScript.new()
    hit_sequence += 1
    var shot_id := str(shot_context.get("shot_id", "unknown-shot"))
    var hit_id := "%s:hit:%d" % [shot_id, hit_sequence]
    var hit_context := {
        "event_id": "%s:damage" % hit_id,
        "shot_id": shot_id,
        "hit_id": hit_id,
        "hit_position": hit_position,
        "distance_multiplier": 1.0,
        "weak_point_multiplier": 1.0,
        "critical_multiplier": 1.0,
        "target_multiplier": 1.0
    }
    hit_context.make_read_only()
    var owner_snapshot: Dictionary = shot_context.get("owner_snapshot", {})
    var target_snapshot: Dictionary = combat_resolver.make_target_snapshot(target)
    last_damage_event = combat_resolver.resolve_damage(
        weapon_definition,
        owner_snapshot,
        target_snapshot,
        hit_context
    )
    return combat_resolver.commit_damage(target, last_damage_event)

func _draw() -> void:
    draw_line(Vector2(-12, 0), Vector2.ZERO, Color(1.0, 0.92, 0.45, 0.55), 3.0)
    draw_circle(Vector2.ZERO, 5.0, Color.WHITE)

