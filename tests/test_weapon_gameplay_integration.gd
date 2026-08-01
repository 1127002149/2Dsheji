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
    player.set_process(false)
    expect(player.has_signal("weapon_status_changed"), "Player must expose weapon library status to the HUD")
    expect(player.weapon_ready, "Player must block gameplay until the weapon library is valid")
    expect_equal(player.weapon_definition.get("id"), "wpn_pistol_01", "Player must equip the registered prototype pistol")
    var status: Dictionary = player.get_weapon_status()
    expect_equal(status.get("library_version"), "0.10.0", "Weapon diagnostic status must expose the loaded library version")
    expect_equal(status.get("formula_version"), "1.0.0", "Weapon diagnostic status must expose the formula version")
    var hud = hud_script.new()
    scene.add_child(hud)
    await process_frame
    hud.bind_player(player)
    expect_equal(hud.weapon_label.text, "武器库 16 把  |  v0.10.0", "HUD must show the active data-driven library")

    var pistol_sequence_before: int = player.weapon_runtime.shot_sequence
    Input.action_press("shoot")
    player._process(0.0)
    await process_frame
    player._process(0.26)
    Input.action_release("shoot")
    expect_equal(
        player.weapon_runtime.shot_sequence,
        pistol_sequence_before + 1,
        "Holding the semi-automatic pistol for 0.26 seconds must fire only once",
    )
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

    var shotgun: Dictionary = player.weapon_library.require_weapon("wpn_shotgun_01")
    var structure_target = breakable_script.new()
    structure_target.configure(Vector2(60, 60), "WALL", 30)
    scene.add_child(structure_target)
    var structure_projectile = projectile_script.new()
    scene.add_child(structure_projectile)
    structure_projectile.setup_from_shot(shot_context, shotgun, player)
    structure_projectile.resolve_hit(structure_target, Vector2(12, 8))
    expect_equal(
        structure_target.durability,
        16,
        "Breakable structures must receive the weapon's structure damage multiplier",
    )

    var grenade: Dictionary = player.weapon_library.require_weapon("wpn_grenade_01")
    var gravity_projectile = projectile_script.new()
    scene.add_child(gravity_projectile)
    gravity_projectile.setup_from_shot(shot_context, grenade, player)
    expect(
        gravity_projectile.has_method("get_motion_velocity"),
        "Projectile delivery must expose deterministic velocity for gravity verification",
    )
    if gravity_projectile.has_method("get_motion_velocity"):
        var before_velocity: Vector2 = gravity_projectile.get_motion_velocity()
        gravity_projectile._physics_process(0.1)
        var after_velocity: Vector2 = gravity_projectile.get_motion_velocity()
        expect(
            after_velocity.y > before_velocity.y,
            "Projectile gravity_scale must curve gravity weapons downward",
        )

    var hitscan_target = breakable_script.new()
    hitscan_target.configure(Vector2(40, 40), "WALL", 30)
    hitscan_target.global_position = Vector2(140, 300)
    scene.add_child(hitscan_target)
    await physics_frame
    var hitscan_projectile = projectile_script.new()
    hitscan_projectile.global_position = Vector2(20, 300)
    scene.add_child(hitscan_projectile)
    hitscan_projectile.setup_from_shot(
        shot_context,
        player.weapon_library.require_weapon("wpn_pistol_01"),
        player
    )
    for frame_index in range(3):
        await physics_frame
    expect(
        hitscan_target.durability < 30,
        "The revised high-speed pistol projectile must reach a nearby target within three physics frames",
    )

    _finish()

func _finish() -> void:
    if failures.is_empty():
        print("WEAPON_GAMEPLAY_INTEGRATION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
