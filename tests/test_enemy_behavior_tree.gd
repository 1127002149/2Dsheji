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
    var enemy_script = load("res://scripts/enemy.gd")
    var tree_script = load("res://scripts/enemy_behavior_tree.gd")
    expect(enemy_script != null, "Enemy script must load")
    expect(tree_script != null, "Enemy behavior tree script must load")
    if enemy_script == null or tree_script == null:
        _finish()
        return

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world

    var player_target := CharacterBody2D.new()
    player_target.name = "PlayerTarget"
    player_target.add_to_group("player")
    player_target.collision_layer = 1
    player_target.collision_mask = 0
    var player_collision := CollisionShape2D.new()
    var player_shape := RectangleShape2D.new()
    player_shape.size = Vector2(36.0, 56.0)
    player_collision.shape = player_shape
    player_target.add_child(player_collision)
    world.add_child(player_target)

    var enemy_a = enemy_script.new()
    enemy_a.name = "EnemyA"
    enemy_a.position = Vector2(100.0, 700.0)
    enemy_a.configure(160.0)
    world.add_child(enemy_a)

    var enemy_b = enemy_script.new()
    enemy_b.name = "EnemyB"
    enemy_b.position = Vector2(360.0, 700.0)
    enemy_b.configure(160.0)
    world.add_child(enemy_b)
    await process_frame
    enemy_a.set_physics_process(false)
    enemy_b.set_physics_process(false)

    expect_equal(enemy_a.max_health, 10, "Enemy maximum health must be 10")
    expect_equal(enemy_a.health, 10, "Enemy starting health must be 10")
    expect(
        enemy_a.behavior_tree.has_method("get_structure"),
        "Enemy behavior tree must expose its selector and sequence structure",
    )
    if enemy_a.behavior_tree.has_method("get_structure"):
        expect_equal(
            enemy_a.behavior_tree.get_structure(),
            {
                "type": "selector",
                "children": [
                    {
                        "type": "sequence",
                        "children": [
                            {"type": "condition", "name": "player_visible_in_alert_range"},
                            {"type": "action", "name": "chase_player"},
                        ],
                    },
                    {"type": "action", "name": "patrol"},
                ],
            },
            "Enemy must use a priority selector with chase sequence and patrol fallback",
        )
    expect(
        is_equal_approx(enemy_a.get_alert_radius(), 1600.0 / 3.0),
        "Enemy alert radius must equal one third of the viewport width",
    )
    expect(
        is_equal_approx(
            float(enemy_a.pistol_runtime.definition.get("shot_interval", 0.0)),
            1.25,
        ),
        "Enemy pistol frequency must be reduced by 80 percent",
    )

    player_target.global_position = enemy_a.global_position + Vector2(700.0, 0.0)
    enemy_a.behavior_tree.tick(0.1)
    expect_equal(
        enemy_a.current_behavior,
        "patrol",
        "Enemy must patrol while the player is outside alert range",
    )
    expect(absf(enemy_a.velocity.x) > 0.0, "Patrol action must move horizontally")
    expect(enemy_a.tracked_player == null, "Patrol must not retain an out-of-range player")

    var sight_blocker := StaticBody2D.new()
    sight_blocker.name = "SightBlocker"
    sight_blocker.collision_layer = 2
    sight_blocker.collision_mask = 0
    sight_blocker.global_position = enemy_a.global_position + Vector2(250.0, 0.0)
    var blocker_collision := CollisionShape2D.new()
    var blocker_shape := RectangleShape2D.new()
    blocker_shape.size = Vector2(70.0, 180.0)
    blocker_collision.shape = blocker_shape
    sight_blocker.add_child(blocker_collision)
    world.add_child(sight_blocker)

    player_target.global_position = enemy_a.global_position + Vector2(500.0, 0.0)
    await physics_frame
    enemy_a.behavior_tree.tick(0.1)
    expect_equal(
        enemy_a.current_behavior,
        "patrol",
        "Enemy must not chase a player hidden behind terrain",
    )
    expect_equal(
        enemy_a.pistol_runtime.shot_sequence,
        0,
        "Enemy must not shoot through terrain",
    )
    sight_blocker.queue_free()
    await physics_frame

    var enemy_projectiles_before := get_nodes_in_group("projectile").size()
    enemy_a.behavior_tree.tick(0.1)
    expect_equal(
        enemy_a.current_behavior,
        "chase",
        "Enemy must chase a player inside alert range",
    )
    expect(enemy_a.velocity.x > 0.0, "Enemy must move toward a player on its right")
    expect(enemy_a.tracked_player == player_target, "Chase must retain the detected player")
    var enemy_projectiles := get_nodes_in_group("projectile")
    expect_equal(
        enemy_projectiles.size(),
        enemy_projectiles_before + 1,
        "Chasing enemy must fire one real pistol projectile",
    )
    if enemy_projectiles.size() == enemy_projectiles_before + 1:
        var enemy_projectile = enemy_projectiles[-1]
        expect_equal(
            enemy_projectile.weapon_definition.get("id"),
            "wpn_pistol_01",
            "Enemy projectile must use the shared pistol definition",
        )
        expect_equal(
            enemy_projectile.shot_context.get("owner_snapshot", {}).get("team_id"),
            enemy_a.team_id,
            "Enemy projectile must retain the firing enemy's team",
        )
        enemy_b.global_position = enemy_a.global_position + Vector2(220.0, 0.0)
        var enemy_b_pistol_health_before: int = enemy_b.health
        for frame_index in range(4):
            await physics_frame
        expect_equal(
            enemy_b.health,
            enemy_b_pistol_health_before - 1,
            "Enemy pistol projectile must deal one point of damage to another enemy",
        )
        var shot_sequence_during_cooldown: int = enemy_a.pistol_runtime.shot_sequence
        enemy_a.behavior_tree.tick(0.1)
        expect_equal(
            enemy_a.pistol_runtime.shot_sequence,
            shot_sequence_during_cooldown,
            "Enemy pistol must not fire again while its weapon cooldown is active",
        )
        if is_instance_valid(enemy_projectile):
            enemy_projectile.queue_free()
            await process_frame
    var enemy_weapon_audio := enemy_a.get_node_or_null("WeaponAudio") as AudioStreamPlayer
    expect(enemy_weapon_audio != null, "Enemy must own a pistol audio player")
    if enemy_weapon_audio != null:
        expect(enemy_weapon_audio.stream != null, "Enemy pistol fire must load its sound")
        if enemy_weapon_audio.stream != null:
            expect_equal(
                enemy_weapon_audio.stream.resource_path,
                "res://assets/audio/手枪开火.mp3",
                "Enemy must use the shared pistol firing sound",
            )

    player_target.global_position = enemy_a.global_position + Vector2(1400.0, 0.0)
    enemy_a.pistol_runtime.tick(1.0)
    var shots_before_disengage: int = enemy_a.pistol_runtime.shot_sequence
    enemy_a.behavior_tree.tick(0.1)
    expect_equal(
        enemy_a.current_behavior,
        "patrol",
        "Enemy must stop chasing after the player leaves alert range",
    )
    expect(enemy_a.tracked_player == null, "Disengage must clear the tracked player")
    expect_equal(
        enemy_a.pistol_runtime.shot_sequence,
        shots_before_disengage,
        "Enemy must not fire after the player leaves its alert range",
    )

    var small_viewport := SubViewport.new()
    small_viewport.size = Vector2i(900, 600)
    root.add_child(small_viewport)
    var viewport_enemy = enemy_script.new()
    small_viewport.add_child(viewport_enemy)
    await process_frame
    viewport_enemy.set_physics_process(false)
    expect(
        is_equal_approx(viewport_enemy.get_alert_radius(), 300.0),
        "Reduced enemy alert radius must update with a 900-pixel viewport",
    )
    small_viewport.queue_free()

    var projectile_script = load("res://scripts/projectile.gd")
    var resolver_script = load("res://scripts/combat_resolver.gd")
    var resolver = resolver_script.new()
    var owner_snapshot: Dictionary = resolver.make_owner_snapshot(
        "player",
        "player",
        "grounded",
        true,
        false,
        false,
        player_target.global_position,
        Vector2.ZERO,
        Vector2.RIGHT,
        Transform2D.IDENTITY,
        1
    )
    var shot_context := {
        "shot_id": "enemy-test:1",
        "owner_snapshot": owner_snapshot,
        "aim_direction": Vector2.RIGHT,
    }
    shot_context.make_read_only()
    var test_weapon := {
        "id": "enemy-test-weapon",
        "delivery_type": "projectile",
        "speed": 1000.0,
        "gravity_scale": 0.0,
        "lifetime": 1.0,
        "base_damage": 2.0,
        "damage_type": "impact",
        "min_damage": 0,
        "max_damage": 2,
    }
    test_weapon.make_read_only()
    var projectile = projectile_script.new()
    projectile.global_position = enemy_a.global_position - Vector2(100.0, 0.0)
    world.add_child(projectile)
    projectile.setup_from_shot(shot_context, test_weapon, player_target)
    for frame_index in range(8):
        await physics_frame
    expect_equal(enemy_a.health, 8, "A real projectile raycast must damage enemy layer 8")

    enemy_a.apply_damage(3, enemy_a.global_position)
    expect_equal(enemy_a.health, 5, "Enemy must receive direct combat damage")
    enemy_b.global_position = enemy_a.global_position + Vector2(50.0, 0.0)
    for frame_index in range(3):
        await physics_frame
    expect(
        enemy_b in enemy_a.attack_area.get_overlapping_bodies(),
        "Enemy attack area must detect another enemy body on layer 8",
    )
    var enemy_b_health_before: int = enemy_b.health
    enemy_a._try_contact_attack()
    expect_equal(
        enemy_b.health,
        enemy_b_health_before - 1,
        "A real attack-area overlap must damage another enemy",
    )
    expect(not enemy_a.attack_target(enemy_a), "Enemy must reject self damage")

    world.queue_free()
    await process_frame
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("ENEMY_BEHAVIOR_TREE_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
