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
    var projectile_script = load("res://scripts/projectile.gd")
    var player_script = load("res://scripts/player.gd")
    expect(projectile_script != null, "Projectile script must load")
    expect(player_script != null, "Player script must load")
    if projectile_script == null or player_script == null:
        _finish()
        return

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world

    var projectile = projectile_script.new()
    world.add_child(projectile)
    projectile.set_physics_process(false)
    projectile.setup_from_shot(
        {
            "shot_id": "lifetime-scale:1",
            "aim_direction": Vector2.RIGHT,
            "owner_snapshot": {},
        },
        {
            "id": "lifetime-scale-weapon",
            "delivery_type": "projectile",
            "speed": 0.0,
            "lifetime": 0.10,
            "gravity_scale": 0.0,
            "hud_color": "#FFFFFF",
        },
        null
    )
    projectile._physics_process(0.11)
    expect(
        not projectile.is_queued_for_deletion(),
        "A projectile must survive beyond its original configured lifetime",
    )
    projectile._physics_process(0.10)
    expect(
        projectile.is_queued_for_deletion(),
        "A projectile must expire after twice its configured lifetime",
    )

    expect(
        projectile.has_method("get_visual_metrics"),
        "Projectile rendering must expose the shared scaled visual metrics",
    )
    if projectile.has_method("get_visual_metrics"):
        var metrics: Dictionary = projectile.get_visual_metrics()
        expect_close(
            float(metrics.get("radius", 0.0)),
            7.5,
            0.001,
            "Projectile radius must be 50 percent of the v0.11 radius",
        )
        expect_close(
            float(metrics.get("trail_length", 0.0)),
            18.0,
            0.001,
            "Projectile trail must be 50 percent of the v0.11 trail length",
        )
        expect_close(
            float(metrics.get("trail_width", 0.0)),
            4.5,
            0.001,
            "Projectile trail width must be 50 percent of the v0.11 width",
        )

    var player = player_script.new()
    world.add_child(player)
    player.global_position = Vector2(100.0, 100.0)
    await process_frame
    player.set_physics_process(false)
    var dash_pool = player.get_node_or_null("DashAfterimagePool")
    expect(dash_pool != null, "Player must own a dash afterimage pool")
    if dash_pool != null:
        expect(
            dash_pool.z_index > 0 and dash_pool.z_index < player.z_index,
            "Dash ghosts must render above the world background but behind the live player",
        )
        dash_pool.clear_all()
        dash_pool.update_dash(
            0.0,
            true,
            player.dash_speed,
            player.dash_speed,
            Vector2.ZERO,
            1,
            Vector2.RIGHT,
        )
        for frame_index in range(1, 11):
            dash_pool.update_dash(
                1.0 / 60.0,
                true,
                player.dash_speed,
                player.dash_speed,
                Vector2(float(frame_index) * player.dash_speed / 60.0, 0.0),
                1,
                Vector2.RIGHT,
            )
        expect(
            dash_pool.get_active_count() >= 6,
            "A full-speed dash must leave a clearly readable chain of at least six ghosts",
        )
        dash_pool.advance_lifetimes(0.23)
        expect(
            dash_pool.get_active_count() >= 1,
            "Enhanced dash ghosts must remain visible beyond the old 0.22 second lifetime",
        )
        expect(
            not dash_pool.has_collision_nodes(),
            "Enhanced dash ghosts must remain purely visual",
        )

    world.queue_free()
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("PROJECTILE_AND_DASH_VISUAL_REVISION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
