extends SceneTree

var failures: Array[String] = []


func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)


func expect_close(
    actual: float,
    expected: float,
    tolerance: float,
    message: String
) -> void:
    if absf(actual - expected) > tolerance:
        failures.append(
            "%s (actual=%s expected=%s)" % [message, actual, expected]
        )


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var library_script = load("res://scripts/weapon_library.gd")
    var player_script = load("res://scripts/player.gd")
    var projectile_script = load("res://scripts/projectile.gd")
    var pushable_script = load("res://scripts/pushable_body.gd")
    var resolver_script = load("res://scripts/combat_resolver.gd")
    var feedback_script = (
        load("res://scripts/weapon_feedback.gd")
        if ResourceLoader.exists("res://scripts/weapon_feedback.gd")
        else null
    )
    expect(library_script != null, "Weapon library must load")
    expect(player_script != null, "Player must load")
    expect(projectile_script != null, "Projectile must load")
    expect(pushable_script != null, "Pushable rigid body must load")
    expect(resolver_script != null, "Combat resolver must load")
    expect(
        feedback_script != null,
        "A reusable weapon-to-camera feedback component must exist",
    )
    if (
        library_script == null
        or player_script == null
        or projectile_script == null
        or pushable_script == null
        or resolver_script == null
    ):
        _finish()
        return

    var library = library_script.new()
    var load_result: Dictionary = library.load_default()
    expect(load_result.get("ok", false), "Revised weapon library must validate")
    if not load_result.get("ok", false):
        failures.append("Library errors: %s" % [load_result.get("errors", [])])
        _finish()
        return

    var expected_speeds := {
        "wpn_pistol_01": 6800.0,
        "wpn_rifle_01": 7600.0,
        "wpn_sniper_01": 10500.0,
    }
    var expected_damage := {
        "wpn_pistol_01": 2,
        "wpn_rifle_01": 1,
        "wpn_sniper_01": 6,
    }
    var resolver = resolver_script.new()
    var damage_owner: Dictionary = resolver.make_owner_snapshot(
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
    for weapon_id in expected_speeds:
        var definition: Dictionary = library.require_weapon(weapon_id)
        expect(
            definition.get("delivery_type") == "projectile",
            "%s must fire a visible physical projectile" % weapon_id,
        )
        expect_close(
            float(definition.get("speed", 0.0)),
            expected_speeds[weapon_id],
            0.001,
            "%s projectile speed must match the combat revision" % weapon_id,
        )
        var physical_range: float = (
            float(definition.get("speed", 0.0))
            * float(definition.get("lifetime", 0.0))
            * projectile_script.PROJECTILE_LIFETIME_MULTIPLIER
        )
        expect(
            physical_range >= Vector2(3200.0, 900.0).length(),
            "%s physical range must cover the expanded map diagonal" % weapon_id,
        )
        var damage_event: Dictionary = resolver.resolve_damage(
            definition,
            damage_owner,
            {
                "entity_id": "enemy",
                "team_id": "enemy",
                "armor": 0.0,
                "resistance": 1.0,
                "state_multiplier": 1.0,
                "is_dead": false,
            },
            {
                "event_id": "damage-test:%s" % weapon_id,
                "hit_position": Vector2.ZERO,
                "distance_multiplier": 1.0,
                "weak_point_multiplier": 1.0,
                "critical_multiplier": 1.0,
                "target_multiplier": 1.0,
            }
        )
        expect(
            int(damage_event.get("final_damage", -1)) == expected_damage[weapon_id],
            "%s must resolve the intended unarmored damage" % weapon_id,
        )

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world
    var player = player_script.new()
    world.add_child(player)
    player.global_position = Vector2(100.0, 100.0)
    await process_frame
    player.set_physics_process(false)
    expect(
        player.weapon_loadout.get_equipped_ids()
        == ["wpn_pistol_01", "wpn_rifle_01", "wpn_sniper_01"],
        "Default slots must be pistol, rifle, and sniper in that order",
    )

    var shot_context := {
        "shot_id": "speed-revision:1",
        "aim_direction": Vector2.RIGHT,
        "owner_snapshot": {},
    }
    shot_context.make_read_only()
    for weapon_id in expected_speeds:
        var projectile = projectile_script.new()
        world.add_child(projectile)
        projectile.setup_from_shot(
            shot_context,
            library.require_weapon(weapon_id),
            player
        )
        expect(
            projectile.get_motion_velocity().length()
            >= expected_speeds[weapon_id],
            "%s must transfer configured speed to the real projectile" % weapon_id,
        )
        projectile.queue_free()

    if feedback_script != null:
        var pistol_profile: Dictionary = feedback_script.shake_profile_for(
            library.require_weapon("wpn_pistol_01")
        )
        var rifle_profile: Dictionary = feedback_script.shake_profile_for(
            library.require_weapon("wpn_rifle_01")
        )
        var sniper_profile: Dictionary = feedback_script.shake_profile_for(
            library.require_weapon("wpn_sniper_01")
        )
        expect(
            float(sniper_profile.get("amplitude", 0.0))
            > float(pistol_profile.get("amplitude", 0.0)),
            "Sniper kinetic feedback must be stronger than pistol feedback",
        )
        expect(
            float(pistol_profile.get("amplitude", 999.0)) < 1.2,
            "Pistol camera shake must be reduced below the old minimum amplitude",
        )
        var feedback = feedback_script.new()
        feedback.trigger_weapon(library.require_weapon("wpn_sniper_01"))
        feedback.trigger_weapon(library.require_weapon("wpn_pistol_01"))
        expect(
            feedback.shake_amplitude < 1.2,
            "Pistol shake must stay reduced even while sniper shake is active",
        )
        feedback.free()
        expect(
            float(rifle_profile.get("frequency_hz", 0.0))
            > float(sniper_profile.get("frequency_hz", 999.0)),
            "Automatic rifle feedback must vibrate faster than the heavy sniper kick",
        )

    var player_camera := player.get_node_or_null("Camera2D") as Camera2D
    expect(player_camera != null, "Player must still create its gameplay camera")
    player._shoot()
    await process_frame
    if player_camera != null:
        expect(
            player_camera.offset.length() > 0.05,
            "A successful shot must produce a small visible camera offset",
        )
        await create_timer(0.35).timeout
        expect_close(
            player_camera.offset.length(),
            0.0,
            0.01,
            "Weapon shake must settle back to the exact neutral camera offset",
        )

    var support := StaticBody2D.new()
    support.position = Vector2(500.0, 160.0)
    support.collision_layer = 2
    support.collision_mask = 0
    var support_collision := CollisionShape2D.new()
    var support_shape := RectangleShape2D.new()
    support_shape.size = Vector2(10.0, 10.0)
    support_collision.shape = support_shape
    support.add_child(support_collision)
    world.add_child(support)

    var pushable = pushable_script.new()
    pushable.position = Vector2(522.0, 122.0)
    world.add_child(pushable)
    await process_frame
    expect(
        pushable.gravity_scale >= 1.15,
        "Pushable bodies must have explicit, clearly active gravity",
    )
    expect(
        pushable.mass >= 5.0,
        "Pushable bodies must carry enough mass to read as heavy objects",
    )
    expect(
        not pushable.lock_rotation,
        "Pushable bodies must rotate so an off-center tiny support cannot hold them",
    )
    for frame_index in range(150):
        await physics_frame
    expect(
        absf(pushable.rotation) > 0.08
        or pushable.global_position.y > 190.0,
        "An off-center tiny support must make the full-size body tip or fall",
    )

    world.queue_free()
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("WEAPON_PHYSICS_FEEDBACK_REVISION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
