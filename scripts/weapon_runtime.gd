class_name WeaponRuntime
extends RefCounted

var definition: Dictionary = {}
var owner_entity_id := ""
var shot_sequence := 0
var cooldown_remaining := 0.0

func configure(compiled_definition: Dictionary, owner_id: String) -> void:
    definition = compiled_definition
    owner_entity_id = owner_id
    shot_sequence = 0
    cooldown_remaining = 0.0

func tick(delta: float) -> void:
    cooldown_remaining = maxf(0.0, cooldown_remaining - delta)

func can_fire() -> bool:
    return not definition.is_empty() and cooldown_remaining <= 0.0

func try_create_shot(owner_snapshot: Dictionary) -> Dictionary:
    if not can_fire():
        return {}
    return create_shot(owner_snapshot)

func create_shot(owner_snapshot: Dictionary) -> Dictionary:
    shot_sequence += 1
    cooldown_remaining = float(definition.get("shot_interval", 0.0))
    var shot_id := "%s:%d" % [owner_entity_id, shot_sequence]
    var shot_owner_snapshot: Dictionary = owner_snapshot.duplicate(true)
    shot_owner_snapshot["shot_sequence"] = shot_sequence
    shot_owner_snapshot["seed"] = hash("%s:%d" % [shot_id, int(owner_snapshot.get("fixed_tick", 0))])
    _deep_freeze(shot_owner_snapshot)
    var shot := {
        "shot_id": shot_id,
        "weapon_id": str(definition.get("id", "")),
        "library_schema_version": int(definition.get("schema_version", 0)),
        "fixed_tick": int(owner_snapshot.get("fixed_tick", 0)),
        "seed": shot_owner_snapshot["seed"],
        "owner_snapshot": shot_owner_snapshot,
        "aim_direction": owner_snapshot.get("aim_direction", Vector2.RIGHT),
        "muzzle_transform": owner_snapshot.get("muzzle_transform", Transform2D.IDENTITY),
        "depth": 0
    }
    shot.make_read_only()
    return shot

func _deep_freeze(value: Variant) -> void:
    if value is Dictionary:
        for key in value:
            _deep_freeze(value[key])
        value.make_read_only()
    elif value is Array:
        for item in value:
            _deep_freeze(item)
        value.make_read_only()
