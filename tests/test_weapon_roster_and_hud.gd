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
    var player_script = load("res://scripts/player.gd")
    var hud_script = load("res://scripts/hud.gd")
    expect(library_script != null, "Weapon library must load")
    expect(player_script != null, "Player must load")
    expect(hud_script != null, "HUD must load")
    if library_script == null or player_script == null or hud_script == null:
        _finish()
        return

    var library = library_script.new()
    var result: Dictionary = library.load_default()
    expect(result.get("ok", false), "The document-defined weapon library must validate")
    if not result.get("ok", false):
        failures.append("Library errors: %s" % [result.get("errors", [])])
        _finish()
        return

    var expected_ids := [
        "wpn_pistol_01",
        "wpn_smg_01",
        "wpn_rifle_01",
        "wpn_burst_01",
        "wpn_shotgun_01",
        "wpn_dmr_01",
        "wpn_sniper_01",
        "wpn_rail_01",
        "wpn_nail_01",
        "wpn_sonic_01",
        "wpn_grenade_01",
        "wpn_rocket_01",
        "wpn_arc_01",
        "wpn_cryo_01",
        "wpn_flame_01",
        "wpn_ricochet_01",
    ]
    expect(
        library.has_method("get_weapon_ids"),
        "Weapon library must expose its deterministic roster order",
    )
    if library.has_method("get_weapon_ids"):
        expect_equal(
            library.get_weapon_ids(),
            expected_ids,
            "The library must register all 16 document-defined weapons in order",
        )
    expect_equal(
        result.get("library_version"),
        "0.7.0",
        "The 16-weapon revision must advance the library version",
    )
    for weapon_id in expected_ids:
        var definition: Dictionary = library.require_weapon(weapon_id)
        expect(not definition.is_empty(), "%s must compile" % weapon_id)
        expect(
            not str(definition.get("advantage", "")).is_empty(),
            "%s must document a tactical advantage" % weapon_id,
        )
        expect(
            not str(definition.get("tradeoff", "")).is_empty(),
            "%s must document a tactical tradeoff" % weapon_id,
        )
        expect(
            float(definition.get("guide_range", 9999.0)) <= 450.0,
            "%s pre-aim guide must respect the halved 450-pixel maximum" % weapon_id,
        )

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world
    var player = player_script.new()
    world.add_child(player)
    player.global_position = Vector2(100.0, 100.0)
    await process_frame

    expect_equal(
        player.aim_guide_range,
        450.0,
        "The global pre-aim maximum must be reduced from 900 to 450 pixels",
    )
    expect(
        player.weapon_loadout != null,
        "Player must own the three-slot weapon runtime",
    )
    if player.weapon_loadout == null:
        _finish()
        return
    expect_equal(
        player.weapon_loadout.get_equipped_ids(),
        ["wpn_pistol_01", "wpn_rifle_01", "wpn_shotgun_01"],
        "Prototype default loadout must follow the document's starting three weapons",
    )
    expect_equal(
        player.get_weapon_status().get("library_count"),
        16,
        "Player diagnostics must expose the full 16-weapon library",
    )

    expect(
        player.request_weapon_switch(-1),
        "Wheel up from slot 1 must request the previous valid slot",
    )
    player.tick_weapon_system(0.60)
    expect_equal(
        player.weapon_definition.get("id"),
        "wpn_shotgun_01",
        "Previous-slot wrap must select slot 3",
    )
    expect(
        player.request_weapon_switch(1),
        "Wheel down must request the next valid slot",
    )
    player.tick_weapon_system(0.60)
    expect_equal(
        player.weapon_definition.get("id"),
        "wpn_pistol_01",
        "Next-slot wrap must return to slot 1",
    )

    expect(player.request_weapon_switch(1), "The rifle switch must begin")
    var projectiles_before := get_nodes_in_group("projectile").size()
    player._shoot()
    await process_frame
    expect_equal(
        get_nodes_in_group("projectile").size(),
        projectiles_before,
        "A switching frame must never let the old and new weapons both fire",
    )
    player.tick_weapon_system(0.60)
    expect_equal(
        player.weapon_definition.get("id"),
        "wpn_rifle_01",
        "The target weapon must become active after switch completion",
    )

    var hud = hud_script.new()
    world.add_child(hud)
    await process_frame
    hud.bind_player(player)
    expect(hud.weapon_hud != null, "HUD must build the right-bottom weapon framework")
    if hud.weapon_hud != null:
        expect(
            hud.weapon_hud.anchor_left == 1.0
            and hud.weapon_hud.anchor_top == 1.0,
            "Weapon HUD must stay anchored to the right-bottom safe area",
        )
        expect(
            hud.weapon_hud.get_node_or_null("CurrentCard") != null
            and hud.weapon_hud.get_node_or_null("PreviousCard") != null
            and hud.weapon_hud.get_node_or_null("NextCard") != null,
            "Weapon HUD must contain current, previous and next cards",
        )
        expect(
            "巡线步枪" in hud.weapon_hud.current_name_label.text,
            "Current weapon card must consume the same snapshot as the player runtime",
        )
        expect(
            not hud.weapon_hud.previous_name_label.text.is_empty()
            and not hud.weapon_hud.next_name_label.text.is_empty(),
            "Adjacent preview cards must stay readable without relying on color",
        )

    world.queue_free()
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("WEAPON_ROSTER_AND_HUD_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
