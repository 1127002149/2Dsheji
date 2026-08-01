class_name Enemy
extends CharacterBody2D

const BehaviorTreeScript = preload("res://scripts/enemy_behavior_tree.gd")
const CombatResolverScript = preload("res://scripts/combat_resolver.gd")
const ProjectileScript = preload("res://scripts/projectile.gd")
const WeaponLibraryScript = preload("res://scripts/weapon_library.gd")
const WeaponRuntimeScript = preload("res://scripts/weapon_runtime.gd")
const ALERT_RADIUS_VIEWPORT_RATIO := 1.0 / 3.0
const ENEMY_FIRE_RATE_MULTIPLIER := 0.2
const VISION_COLLISION_MASK := 1 | 2

@export var max_health := 10
@export var patrol_speed := 95.0
@export var chase_speed := 155.0
@export var patrol_half_width := 160.0
@export var gravity := 1700.0
@export var contact_damage := 1
@export var contact_cooldown := 0.8

var health := 10
var patrol_origin_x := 0.0
var patrol_direction := 1.0
var current_behavior := "patrol"
var tracked_player: Node2D
var behavior_tree
var attack_area: Area2D
var contact_cooldown_remaining := 0.0
var team_id := ""
var dead := false
var combat_resolver
var weapon_library
var pistol_definition: Dictionary = {}
var pistol_runtime
var weapon_audio: AudioStreamPlayer


func configure(new_patrol_half_width: float = 160.0) -> void:
    patrol_half_width = maxf(32.0, new_patrol_half_width)


func _ready() -> void:
    add_to_group("enemy")
    z_index = 10
    collision_layer = 8
    collision_mask = 1 | 2 | 8
    health = max_health
    patrol_origin_x = global_position.x
    team_id = "enemy:%d" % get_instance_id()
    combat_resolver = CombatResolverScript.new()
    _configure_pistol()
    behavior_tree = BehaviorTreeScript.new()
    behavior_tree.configure(self)
    _create_collision()
    _create_attack_area()
    queue_redraw()


func _physics_process(delta: float) -> void:
    if dead:
        return
    contact_cooldown_remaining = maxf(0.0, contact_cooldown_remaining - delta)
    if pistol_runtime != null:
        pistol_runtime.tick(delta)
    behavior_tree.tick(delta)
    if not is_on_floor():
        velocity.y += gravity * delta
    else:
        velocity.y = minf(velocity.y, 0.0)
    move_and_slide()
    if current_behavior == "patrol" and is_on_wall():
        patrol_direction *= -1.0
    _try_contact_attack()
    queue_redraw()


func get_alert_radius() -> float:
    var viewport_width := get_viewport_rect().size.x
    if viewport_width <= 0.0:
        viewport_width = float(
            ProjectSettings.get_setting("display/window/size/viewport_width", 1600)
        )
    return viewport_width * ALERT_RADIUS_VIEWPORT_RATIO


func can_detect_player() -> bool:
    var players := get_tree().get_nodes_in_group("player")
    if players.is_empty():
        tracked_player = null
        return false
    var candidate := players[0] as Node2D
    if (
        candidate == null
        or not is_instance_valid(candidate)
        or global_position.distance_to(candidate.global_position) > get_alert_radius()
        or not _has_line_of_sight_to(candidate)
    ):
        tracked_player = null
        return false
    tracked_player = candidate
    return true


func perform_chase(_delta: float) -> int:
    if not is_instance_valid(tracked_player):
        tracked_player = null
        return BehaviorTreeScript.Status.FAILURE
    current_behavior = "chase"
    var horizontal_delta := tracked_player.global_position.x - global_position.x
    velocity.x = signf(horizontal_delta) * chase_speed
    _try_fire_pistol()
    return BehaviorTreeScript.Status.RUNNING


func perform_patrol(_delta: float) -> int:
    tracked_player = null
    current_behavior = "patrol"
    if global_position.x <= patrol_origin_x - patrol_half_width:
        patrol_direction = 1.0
    elif global_position.x >= patrol_origin_x + patrol_half_width:
        patrol_direction = -1.0
    velocity.x = patrol_direction * patrol_speed
    return BehaviorTreeScript.Status.RUNNING


func attack_target(target: Object) -> bool:
    if dead or target == self or not is_instance_valid(target):
        return false
    if not target.has_method("apply_damage"):
        return false
    var owner_snapshot := {
        "entity_id": "enemy:%d" % get_instance_id(),
        "team_id": team_id,
        "power": 1.0,
        "damage_bonus": 0.0,
        "penetration": 0.0,
        "tags": ["enemy"],
    }
    owner_snapshot.make_read_only()
    var weapon_definition := {
        "id": "enemy_contact",
        "base_damage": contact_damage,
        "damage_type": "impact",
        "min_damage": 0,
        "max_damage": contact_damage,
    }
    weapon_definition.make_read_only()
    var hit_context := {
        "event_id": "enemy:%d:contact:%d" % [get_instance_id(), Engine.get_physics_frames()],
        "shot_id": "enemy-contact",
        "hit_id": "enemy-contact:%d" % target.get_instance_id(),
        "hit_position": global_position,
        "distance_multiplier": 1.0,
        "weak_point_multiplier": 1.0,
        "critical_multiplier": 1.0,
        "target_multiplier": 1.0,
    }
    hit_context.make_read_only()
    var event: Dictionary = combat_resolver.resolve_damage(
        weapon_definition,
        owner_snapshot,
        combat_resolver.make_target_snapshot(target),
        hit_context
    )
    return combat_resolver.commit_damage(target, event)


func get_combat_snapshot() -> Dictionary:
    var snapshot := {
        "entity_id": "enemy:%d" % get_instance_id(),
        "team_id": team_id,
        "health": health,
        "max_health": max_health,
        "armor": 0.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": dead,
        "tags": ["enemy"],
    }
    snapshot.make_read_only()
    return snapshot


func apply_damage(amount: int, _hit_point: Vector2 = global_position) -> void:
    if dead:
        return
    health = maxi(0, health - maxi(0, amount))
    queue_redraw()
    if health <= 0:
        _die()


func _try_contact_attack() -> void:
    if contact_cooldown_remaining > 0.0 or attack_area == null:
        return
    for body in attack_area.get_overlapping_bodies():
        if body != self and attack_target(body):
            contact_cooldown_remaining = contact_cooldown
            return


func _configure_pistol() -> void:
    weapon_library = WeaponLibraryScript.new()
    var result: Dictionary = weapon_library.load_default()
    if not bool(result.get("ok", false)):
        for error in result.get("errors", []):
            push_error("Enemy weapon library: %s" % error)
        return
    pistol_definition = weapon_library.require_weapon("wpn_pistol_01")
    var runtime_definition: Dictionary = pistol_definition.duplicate(true)
    runtime_definition["shot_interval"] = (
        float(pistol_definition.get("shot_interval", 0.25))
        / ENEMY_FIRE_RATE_MULTIPLIER
    )
    runtime_definition.make_read_only()
    pistol_runtime = WeaponRuntimeScript.new()
    pistol_runtime.configure(runtime_definition, "%s:pistol" % team_id)
    weapon_audio = AudioStreamPlayer.new()
    weapon_audio.name = "WeaponAudio"
    add_child(weapon_audio)


func _try_fire_pistol() -> bool:
    if (
        pistol_runtime == null
        or pistol_definition.is_empty()
        or not is_instance_valid(tracked_player)
        or not _has_line_of_sight_to(tracked_player)
        or get_tree().current_scene == null
    ):
        return false
    var aim_direction := global_position.direction_to(tracked_player.global_position)
    if aim_direction.is_zero_approx():
        aim_direction = Vector2.RIGHT
    var muzzle_position := global_position + Vector2(
        aim_direction.x * 28.0,
        -8.0,
    )
    var owner_snapshot := {
        "entity_id": "enemy:%d" % get_instance_id(),
        "team_id": team_id,
        "power": 0.5,
        "damage_bonus": 0.0,
        "penetration": 0.0,
        "tags": ["enemy"],
        "position": global_position,
        "velocity": velocity,
        "aim_direction": aim_direction,
        "muzzle_transform": Transform2D(aim_direction.angle(), muzzle_position),
        "fixed_tick": Engine.get_physics_frames(),
    }
    var shot_context: Dictionary = pistol_runtime.try_create_shot(owner_snapshot)
    if shot_context.is_empty():
        return false
    var projectile := ProjectileScript.new()
    get_tree().current_scene.add_child(projectile)
    projectile.global_position = muzzle_position
    projectile.setup_from_shot(shot_context, pistol_definition, self)
    _play_pistol_sound()
    return true


func _has_line_of_sight_to(target: Node2D) -> bool:
    if not is_instance_valid(target) or not target is CollisionObject2D:
        return false
    var query := PhysicsRayQueryParameters2D.create(
        global_position + Vector2(0.0, -12.0),
        target.global_position,
        VISION_COLLISION_MASK,
        [get_rid()],
    )
    query.collide_with_areas = false
    query.collide_with_bodies = true
    var hit := get_world_2d().direct_space_state.intersect_ray(query)
    return not hit.is_empty() and hit.get("collider") == target


func _play_pistol_sound() -> void:
    if weapon_audio == null:
        return
    var sound_path := str(pistol_definition.get("fire_sound", ""))
    if sound_path.is_empty():
        return
    if weapon_audio.stream == null or weapon_audio.stream.resource_path != sound_path:
        weapon_audio.stream = load(sound_path) as AudioStream
    if weapon_audio.stream != null:
        weapon_audio.play()


func _die() -> void:
    if dead:
        return
    dead = true
    velocity = Vector2.ZERO
    collision_layer = 0
    collision_mask = 0
    if attack_area != null:
        attack_area.set_deferred("monitoring", false)
    queue_redraw()
    call_deferred("queue_free")


func _create_collision() -> void:
    var collision := CollisionShape2D.new()
    collision.name = "CollisionShape2D"
    var shape := RectangleShape2D.new()
    shape.size = Vector2(44.0, 64.0)
    collision.shape = shape
    add_child(collision)


func _create_attack_area() -> void:
    attack_area = Area2D.new()
    attack_area.name = "AttackArea"
    attack_area.collision_layer = 0
    attack_area.collision_mask = 1 | 8
    attack_area.monitoring = true
    attack_area.monitorable = false
    var collision := CollisionShape2D.new()
    collision.name = "CollisionShape2D"
    var shape := CircleShape2D.new()
    shape.radius = 38.0
    collision.shape = shape
    attack_area.add_child(collision)
    add_child(attack_area)


func _draw() -> void:
    var body_color := Color(0.95, 0.32, 0.18)
    if current_behavior == "chase":
        body_color = Color(1.0, 0.14, 0.12)
    draw_rect(Rect2(Vector2(-22.0, -32.0), Vector2(44.0, 64.0)), body_color, true)
    draw_rect(
        Rect2(Vector2(-22.0, -32.0), Vector2(44.0, 64.0)),
        Color(0.16, 0.05, 0.04),
        false,
        3.0
    )
    var facing := signf(velocity.x) if absf(velocity.x) > 0.1 else patrol_direction
    draw_circle(Vector2(9.0 * facing, -10.0), 6.0, Color(1.0, 0.92, 0.45))
    draw_circle(Vector2(11.0 * facing, -10.0), 2.5, Color(0.08, 0.04, 0.03))
    var health_ratio := float(health) / float(maxi(1, max_health))
    draw_rect(Rect2(Vector2(-22.0, -43.0), Vector2(44.0, 6.0)), Color(0.12, 0.04, 0.04), true)
    draw_rect(
        Rect2(Vector2(-22.0, -43.0), Vector2(44.0 * health_ratio, 6.0)),
        Color(0.2, 0.9, 0.38),
        true
    )
