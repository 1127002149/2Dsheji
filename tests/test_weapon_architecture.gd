extends SceneTree

var failures: Array[String] = []

func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func expect_equal(actual: Variant, expected: Variant, message: String) -> void:
    if actual != expected:
        failures.append("%s (actual=%s expected=%s)" % [message, actual, expected])

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var library_script = load("res://scripts/weapon_library.gd")
    var runtime_script = load("res://scripts/weapon_runtime.gd")
    var resolver_script = load("res://scripts/combat_resolver.gd")
    expect(library_script != null, "WeaponLibrary must provide a standard reader")
    expect(runtime_script != null, "WeaponRuntime must separate static definitions from runtime state")
    expect(resolver_script != null, "CombatResolver must own the unified damage formula")
    if library_script == null or runtime_script == null or resolver_script == null:
        _finish()
        return

    var library = library_script.new()
    var load_result: Dictionary = library.load_default()
    expect(load_result.get("ok", false), "Default weapon library must load without fallback")
    if not load_result.get("ok", false):
        failures.append("Library errors: %s" % [load_result.get("errors", [])])
        _finish()
        return

    var pistol: Dictionary = library.require_weapon("wpn_pistol_01")
    expect(pistol.is_read_only(), "Compiled weapon definitions must be immutable")
    expect_equal(pistol.get("display_name"), "裂轨手枪", "Prototype pistol must use the document-defined display name")
    expect_equal(pistol.get("shot_interval"), 0.25, "240 RPM must compile to a 0.25 second shot interval")
    expect_equal(pistol.get("delivery_type"), "projectile", "Prototype pistol must use the revised high-speed projectile delivery")
    expect_equal(pistol.get("base_damage"), 18.0, "Prototype pistol must compile its v0.7 base damage")
    expect(library.has_method("compute_content_hash"), "Weapon library must hash manifest, templates, and weapon records")
    if library.has_method("compute_content_hash"):
        var hash_template: Dictionary = library.get_template_source("template_weapon_base")
        var hash_weapon_a := {"id": "hash_weapon", "base_damage": 1.0}
        var hash_weapon_b := {"id": "hash_weapon", "base_damage": 2.0}
        expect(
            library.compute_content_hash({"schema_version": 1}, [hash_template], [hash_weapon_a])
            != library.compute_content_hash({"schema_version": 1}, [hash_template], [hash_weapon_b]),
            "Changing weapon content must invalidate the runtime cache hash"
        )

    var illegal_record := {
        "id": "wpn_illegal",
        "template_id": "template_weapon_base",
        "schema_version": 1,
        "formula": "base_damage * 999"
    }
    var illegal_errors: Array[String] = library.validate_weapon_record(illegal_record)
    expect(not illegal_errors.is_empty(), "Executable per-weapon formula fields must be rejected")
    var invalid_override_record := {
        "id": "wpn_invalid_override",
        "template_id": "template_weapon_base",
        "schema_version": 1,
        "rpm": 0.0,
        "base_damage": -1.0
    }
    var invalid_override_errors: Array[String] = library.validate_weapon_record(invalid_override_record)
    expect(
        invalid_override_errors.size() >= 2,
        "Weapon overrides must revalidate RPM and damage instead of bypassing template limits"
    )

    var zero_rpm_template: Dictionary = library.get_template_source("template_weapon_base").duplicate(true)
    zero_rpm_template["rpm"] = 0.0
    var rpm_errors: Array[String] = library.validate_template_record(zero_rpm_template)
    expect(not rpm_errors.is_empty(), "Zero RPM must be rejected before entering gameplay")

    var resolver = resolver_script.new()
    var neutral_owner := {
        "entity_id": "player",
        "team_id": "player",
        "power": 1.0,
        "crit_multiplier": 1.0,
        "damage_bonus": 0.0,
        "penetration": 0.0
    }
    var armored_target := {
        "entity_id": "target",
        "team_id": "world",
        "armor": 100.0,
        "resistance": 1.0,
        "state_multiplier": 1.0,
        "is_dead": false
    }
    var damage_weapon := {
        "base_damage": 100.0,
        "damage_type": "impact",
        "min_damage": 0,
        "max_damage": 999
    }
    var damage_event: Dictionary = resolver.resolve_damage(
        damage_weapon,
        neutral_owner,
        armored_target,
        {
            "event_id": "damage-test",
            "shot_id": "shot-test",
            "hit_id": "hit-test",
            "distance_multiplier": 1.0,
            "weak_point_multiplier": 1.0,
            "critical_multiplier": 1.0,
            "target_multiplier": 1.0
        }
    )
    expect_equal(damage_event.get("final_damage"), 50, "Armor formula must be shared and deterministic")
    expect(damage_event.is_read_only(), "Damage events must be immutable before atomic commit")

    var runtime = runtime_script.new()
    runtime.configure(pistol, "player")
    var owner_snapshot: Dictionary = resolver.make_owner_snapshot(
        "player",
        "player",
        "grounded",
        true,
        false,
        false,
        Vector2.ZERO,
        Vector2.ZERO,
        Vector2.RIGHT,
        Transform2D.IDENTITY,
        120
    )
    for field in [
        "level",
        "tags",
        "ammo",
        "heat",
        "energy",
        "cooldowns",
        "buffs",
        "debuffs",
        "immunities",
        "shot_sequence",
        "seed"
    ]:
        expect(owner_snapshot.has(field), "OwnerSnapshot must include %s" % field)
    expect(owner_snapshot.get("cooldowns", {}).is_read_only(), "OwnerSnapshot nested runtime resources must be immutable")
    var shot_a: Dictionary = runtime.create_shot(owner_snapshot)
    var shot_b: Dictionary = runtime.create_shot(owner_snapshot)
    expect_equal(shot_a.get("shot_id"), "player:1", "First shot ID must be stable")
    expect_equal(shot_b.get("shot_id"), "player:2", "Shot sequence must be monotonic")
    expect(shot_a.is_read_only(), "ShotContext must be immutable")
    expect_equal(shot_a.get("fixed_tick"), 120, "ShotContext must preserve the fixed tick snapshot")
    expect_equal(
        shot_a.get("owner_snapshot", {}).get("shot_sequence"),
        1,
        "ShotContext must freeze the matching owner shot sequence"
    )
    expect_equal(
        shot_b.get("owner_snapshot", {}).get("shot_sequence"),
        2,
        "Each shot must receive a fresh immutable owner snapshot"
    )

    var hooks := [
        {"id": "hook_after", "phase": "AfterDamage", "priority": 0},
        {"id": "hook_z", "phase": "BeforeDamage", "priority": 10},
        {"id": "hook_a", "phase": "BeforeDamage", "priority": 10},
        {"id": "hook_first", "phase": "BeforeDamage", "priority": 1}
    ]
    var ordered: Array = resolver.order_hooks(hooks)
    expect_equal(ordered[0].get("id"), "hook_first", "BeforeDamage must execute before AfterDamage")
    expect_equal(ordered[1].get("id"), "hook_a", "Hooks must sort by priority before stable ID")
    expect_equal(ordered[2].get("id"), "hook_z", "Equal-priority hooks must sort by stable ID")
    expect(resolver.claim_hook("event-1", "hook_a", 0), "First hook execution must be accepted")
    expect(not resolver.claim_hook("event-1", "hook_a", 0), "Same hook and event must be idempotent")
    expect(not resolver.claim_hook("event-2", "hook_a", 5), "Hook depth above four must be rejected")

    _finish()

func _finish() -> void:
    if failures.is_empty():
        print("WEAPON_ARCHITECTURE_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
