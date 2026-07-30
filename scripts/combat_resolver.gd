class_name CombatResolver
extends RefCounted

const ARMOR_K := 100.0
const MAX_HOOK_DEPTH := 4
const HOOK_PHASE_ORDER := {
    "OnEquip": 0,
    "OnUnequip": 1,
    "CanFire": 2,
    "BeforeFire": 3,
    "BuildPattern": 4,
    "ModifyShot": 5,
    "BeforeHit": 6,
    "ModifyHit": 7,
    "BeforeDamage": 8,
    "ModifyDamage": 9,
    "AfterDamage": 10,
    "AfterHit": 11,
    "AfterFire": 12,
    "OnTick": 13,
    "OnReload": 14
}

var _claimed_hooks: Dictionary = {}

func make_owner_snapshot(
    entity_id: String,
    team_id: String,
    locomotion_state: String,
    is_grounded: bool,
    is_dashing: bool,
    is_wall_clinging: bool,
    position: Vector2,
    velocity: Vector2,
    aim_direction: Vector2,
    muzzle_transform: Transform2D,
    fixed_tick: int
) -> Dictionary:
    var snapshot := {
        "entity_id": entity_id,
        "team_id": team_id,
        "level": 1,
        "tags": ["player"],
        "locomotion_state": locomotion_state,
        "is_grounded": is_grounded,
        "is_dashing": is_dashing,
        "is_wall_clinging": is_wall_clinging,
        "position": position,
        "velocity": velocity,
        "facing": 1 if aim_direction.x >= 0.0 else -1,
        "aim_direction": aim_direction,
        "muzzle_transform": muzzle_transform,
        "fixed_tick": fixed_tick,
        "shot_sequence": 0,
        "seed": hash("%s:%d" % [entity_id, fixed_tick]),
        "power": 1.0,
        "crit_multiplier": 1.0,
        "damage_bonus": 0.0,
        "penetration": 0.0,
        "ammo": -1,
        "heat": 0.0,
        "energy": 0.0,
        "cooldowns": {},
        "buffs": [],
        "debuffs": [],
        "crowd_control": [],
        "immunities": []
    }
    _deep_freeze(snapshot)
    return snapshot

func make_target_snapshot(target: Object) -> Dictionary:
    if target.has_method("get_combat_snapshot"):
        var supplied: Dictionary = target.get_combat_snapshot().duplicate(true)
        _deep_freeze(supplied)
        return supplied
    var snapshot := {
        "entity_id": str(target.get_instance_id()),
        "team_id": "world",
        "armor": 0.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": false
    }
    _deep_freeze(snapshot)
    return snapshot

func resolve_damage(
    weapon_definition: Dictionary,
    owner_snapshot: Dictionary,
    target_snapshot: Dictionary,
    hit_context: Dictionary
) -> Dictionary:
    if bool(target_snapshot.get("is_dead", false)):
        return _readonly_event(hit_context, weapon_definition, 0, "target_dead")
    if str(owner_snapshot.get("team_id", "")) == str(target_snapshot.get("team_id", "world")):
        return _readonly_event(hit_context, weapon_definition, 0, "same_team")

    var raw := (
        float(weapon_definition.get("base_damage", 0.0))
        * float(hit_context.get("distance_multiplier", 1.0))
        * float(hit_context.get("weak_point_multiplier", 1.0))
        * float(hit_context.get("critical_multiplier", 1.0))
        * float(owner_snapshot.get("power", 1.0))
        * float(hit_context.get("target_multiplier", 1.0))
        + float(owner_snapshot.get("damage_bonus", 0.0))
    )
    var armor_after_penetration := maxf(
        0.0,
        float(target_snapshot.get("armor", 0.0)) - float(owner_snapshot.get("penetration", 0.0))
    )
    var armor_factor := ARMOR_K / (ARMOR_K + armor_after_penetration)
    var result := raw * armor_factor
    result *= float(target_snapshot.get("resistance", 1.0))
    result *= float(target_snapshot.get("state_multiplier", 1.0))
    var minimum := int(weapon_definition.get("min_damage", 0))
    var maximum := int(weapon_definition.get("max_damage", 999999))
    var final_damage := clampi(roundi(result), minimum, maximum)
    return _readonly_event(hit_context, weapon_definition, final_damage, "resolved")

func commit_damage(target: Object, damage_event: Dictionary) -> bool:
    var amount := int(damage_event.get("final_damage", 0))
    if amount <= 0 or not target.has_method("apply_damage"):
        return false
    target.apply_damage(amount, damage_event.get("hit_position", Vector2.ZERO))
    return true

func order_hooks(hooks: Array) -> Array:
    var ordered := hooks.duplicate(true)
    ordered.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
        var phase_a := int(HOOK_PHASE_ORDER.get(str(a.get("phase", "")), 999))
        var phase_b := int(HOOK_PHASE_ORDER.get(str(b.get("phase", "")), 999))
        if phase_a != phase_b:
            return phase_a < phase_b
        var priority_a := int(a.get("priority", 0))
        var priority_b := int(b.get("priority", 0))
        if priority_a != priority_b:
            return priority_a < priority_b
        return str(a.get("id", "")) < str(b.get("id", ""))
    )
    return ordered

func claim_hook(event_id: String, hook_id: String, depth: int) -> bool:
    if depth > MAX_HOOK_DEPTH:
        return false
    var claim_id := "%s|%s" % [event_id, hook_id]
    if _claimed_hooks.has(claim_id):
        return false
    _claimed_hooks[claim_id] = true
    return true

func clear_event_cache() -> void:
    _claimed_hooks.clear()

func _readonly_event(
    hit_context: Dictionary,
    weapon_definition: Dictionary,
    final_damage: int,
    resolution: String
) -> Dictionary:
    var event := {
        "event_id": str(hit_context.get("event_id", "")),
        "shot_id": str(hit_context.get("shot_id", "")),
        "hit_id": str(hit_context.get("hit_id", "")),
        "weapon_id": str(weapon_definition.get("id", "")),
        "damage_type": str(weapon_definition.get("damage_type", "impact")),
        "final_damage": final_damage,
        "hit_position": hit_context.get("hit_position", Vector2.ZERO),
        "resolution": resolution
    }
    event.make_read_only()
    return event

func _deep_freeze(value: Variant) -> void:
    if value is Dictionary:
        for key in value:
            _deep_freeze(value[key])
        value.make_read_only()
    elif value is Array:
        for item in value:
            _deep_freeze(item)
        value.make_read_only()
