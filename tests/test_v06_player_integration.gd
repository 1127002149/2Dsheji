extends SceneTree

var failures: Array[String] = []


func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var player_script = load("res://scripts/player.gd")
    expect(player_script != null, "Player script must load")
    if player_script == null:
        _finish()
        return

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world

    var player = player_script.new()
    world.add_child(player)
    player.global_position = Vector2(100.0, 100.0)
    await process_frame
    await physics_frame

    var aim_visuals = player.get_node_or_null("AimVisuals")
    var dash_pool = player.get_node_or_null("DashAfterimagePool")
    expect(
        aim_visuals != null,
        "Player must own the v0.6 crosshair and obstruction-aware gun guide",
    )
    expect(
        dash_pool != null,
        "Player must own the v0.6 dash afterimage pool",
    )
    expect(
        player.has_method("refresh_aim_snapshot"),
        "Player must centralize the aim snapshot shared by guide and firing",
    )
    if (
        aim_visuals == null
        or dash_pool == null
        or not player.has_method("refresh_aim_snapshot")
    ):
        _finish()
        return

    var breakable = load("res://scripts/breakable.gd").new()
    world.add_child(breakable)
    var hazard = load("res://scripts/falling_hazard.gd").new()
    world.add_child(hazard)
    await process_frame
    expect(
        dash_pool.z_index < player.z_index,
        "Dash afterimages must render behind the live player",
    )
    expect(
        breakable.z_index > aim_visuals.guide_painter.z_index,
        "Yellow breakable outlines must remain readable above the gun guide",
    )
    expect(
        hazard.z_index > aim_visuals.guide_painter.z_index,
        "Red hazard warnings must remain readable above the gun guide",
    )

    player.aim_direction = Vector2.RIGHT
    player.facing = 1
    player.muzzle.position = Vector2(28.0, -4.0)
    var center_context_a: Dictionary = player.refresh_aim_snapshot(
        player.global_position
    )
    var center_context_b: Dictionary = player.refresh_aim_snapshot(
        player.global_position
    )
    expect(
        player.facing == 1
        and Vector2(center_context_a.get("aim_direction", Vector2.ZERO)).is_equal_approx(
            Vector2.RIGHT
        )
        and Vector2(center_context_b.get("aim_direction", Vector2.ZERO)).is_equal_approx(
            Vector2.RIGHT
        ),
        "Mouse near the player center must retain the last aim without frame-to-frame facing jitter",
    )

    var muzzle_block := _make_block(Vector2(135.0, 96.0), Vector2(8.0, 80.0))
    world.add_child(muzzle_block)
    await physics_frame
    await physics_frame
    var blocked_context: Dictionary = player.refresh_aim_snapshot(
        Vector2(500.0, 100.0)
    )
    expect(
        bool(blocked_context.get("muzzle_blocked", false)),
        "Player aim snapshot must detect a muzzle obstructed by terrain",
    )
    var shots_before := get_nodes_in_group("projectile").size()
    player._shoot()
    await process_frame
    expect(
        get_nodes_in_group("projectile").size() == shots_before,
        "Muzzle obstruction must prevent projectile creation without consuming a shot",
    )

    muzzle_block.queue_free()
    await process_frame
    await physics_frame
    var clear_context: Dictionary = player.refresh_aim_snapshot(
        Vector2(500.0, 100.0)
    )
    expect(
        not bool(clear_context.get("muzzle_blocked", true)),
        "Removing the muzzle obstruction must restore a valid firing snapshot",
    )
    player._shoot()
    var spawned_projectiles := get_nodes_in_group("projectile")
    if spawned_projectiles.size() == shots_before + 1:
        var spawned_projectile: Node2D = spawned_projectiles[-1]
        expect(
            spawned_projectile.global_position.distance_to(
                player.muzzle.global_position
            ) <= 0.01,
            "The live projectile must spawn at the gun muzzle world position",
        )
    await process_frame
    expect(
        get_nodes_in_group("projectile").size() == shots_before + 1,
        "A clear snapshot must create exactly one projectile",
    )
    var cooldown_context: Dictionary = player.refresh_aim_snapshot(
        Vector2(500.0, 100.0)
    )
    expect(
        cooldown_context.get("state") != "Disabled"
        and bool(cooldown_context.get("guide_visible", false)),
        "Normal fire-rate cooldown must keep the crosshair and guide readable",
    )

    player.dash_timer = 0.12
    player.velocity = Vector2(player.dash_speed, 0.0)
    player._physics_process(0.05)
    expect(
        dash_pool.get_active_count() >= 1,
        "The real dash branch must capture at least one pose snapshot",
    )
    player._die()
    expect(
        dash_pool.get_active_count() == 0,
        "Death/reset flow must immediately clear active afterimages",
    )

    world.queue_free()
    _finish()


func _make_block(position_value: Vector2, size: Vector2) -> StaticBody2D:
    var body := StaticBody2D.new()
    body.position = position_value
    body.collision_layer = 2
    body.collision_mask = 0
    var collision := CollisionShape2D.new()
    var rectangle := RectangleShape2D.new()
    rectangle.size = size
    collision.shape = rectangle
    body.add_child(collision)
    return body


func _finish() -> void:
    if failures.is_empty():
        print("V06_PLAYER_INTEGRATION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
