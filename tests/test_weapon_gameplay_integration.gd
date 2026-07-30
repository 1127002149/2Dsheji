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
    var player_script = load("res://scripts/player.gd")
    var projectile_script = load("res://scripts/projectile.gd")
    var breakable_script = load("res://scripts/breakable.gd")
    var hud_script = load("res://scripts/hud.gd")
    var scene := Node2D.new()
    root.add_child(scene)
    current_scene = scene

    var player = player_script.new()
    scene.add_child(player)
    await process_frame
    expect(player.has_signal("weapon_status_changed"), "Player must expose weapon library status to the HUD")
    expect(player.weapon_ready, "Player must block gameplay until the weapon library is valid")
    expect_equal(player.weapon_definition.get("id"), "wpn_pistol_01", "Player must equip the registered prototype pistol")
    var status: Dictionary = player.get_weapon_status()
    expect_equal(status.get("library_version"), "0.4.0", "Weapon diagnostic status must expose the loaded library version")
    expect_equal(status.get("formula_version"), "1.0.0", "Weapon diagnostic status must expose the formula version")
    var hud = hud_script.new()
    scene.add_child(hud)
    await process_frame
    hud.bind_player(player)
    expect_equal(hud.weapon_label.text, "武器 基础手枪  |  库 v0.4.0", "HUD must show the active data-driven weapon")

    player._shoot()
    await process_frame
    var spawned_projectiles := get_nodes_in_group("projectile")
    expect_equal(spawned_projectiles.size(), 1, "Player shooting must create one data-driven projectile")
    if not spawned_projectiles.is_empty():
        var spawned = spawned_projectiles[0]
        expect(spawned.shot_context.is_read_only(), "Spawned projectile must retain an immutable ShotContext")
        expect_equal(spawned.weapon_definition.get("id"), "wpn_pistol_01", "Projectile must carry the compiled weapon definition")

    var target = breakable_script.new()
    scene.add_child(target)
    target.configure(Vector2(60, 60), "WALL", 3)
    var resolver_script = load("res://scripts/combat_resolver.gd")
    var resolver = resolver_script.new()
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
        1
    )
    var shot_context := {
        "shot_id": "integration:1",
        "weapon_id": "integration_weapon",
        "owner_snapshot": owner_snapshot,
        "fixed_tick": 1,
        "aim_direction": Vector2.RIGHT,
        "muzzle_transform": Transform2D.IDENTITY,
        "depth": 0
    }
    shot_context.make_read_only()
    var two_damage_weapon := {
        "id": "integration_weapon",
        "speed": 1000.0,
        "lifetime": 1.0,
        "base_damage": 2.0,
        "damage_type": "impact",
        "min_damage": 0,
        "max_damage": 99
    }
    two_damage_weapon.make_read_only()
    var projectile = projectile_script.new()
    scene.add_child(projectile)
    projectile.setup_from_shot(shot_context, two_damage_weapon, player)
    projectile.resolve_hit(target, Vector2(12, 8))
    expect_equal(target.durability, 1, "Projectile damage must be resolved from weapon data through the unified resolver")

    _finish()

func _finish() -> void:
    if failures.is_empty():
        print("WEAPON_GAMEPLAY_INTEGRATION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
