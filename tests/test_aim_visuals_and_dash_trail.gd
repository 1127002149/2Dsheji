extends SceneTree

var failures: Array[String] = []


func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)


func expect_close(
    actual: Vector2,
    expected: Vector2,
    tolerance: float,
    message: String
) -> void:
    if actual.distance_to(expected) > tolerance:
        failures.append(
            "%s (actual=%s expected=%s tolerance=%s)"
            % [message, actual, expected, tolerance]
        )


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var aim_visuals_script = load("res://scripts/aim_visuals.gd")
    var dash_pool_script = load("res://scripts/dash_afterimage_pool.gd")
    expect(
        aim_visuals_script != null,
        "Aim visuals must provide a real crosshair and obstruction-aware guide",
    )
    expect(
        dash_pool_script != null,
        "Dash trail must use an isolated, capped afterimage pool",
    )
    if aim_visuals_script == null or dash_pool_script == null:
        _finish()
        return

    await _test_aim_visuals(aim_visuals_script)
    _test_dash_afterimages(dash_pool_script)
    _finish()


func _test_aim_visuals(aim_visuals_script: Script) -> void:
    var world := Node2D.new()
    root.add_child(world)

    var owner := CharacterBody2D.new()
    owner.collision_layer = 1
    owner.collision_mask = 2 | 4
    world.add_child(owner)

    var muzzle := Marker2D.new()
    muzzle.position = Vector2(28.0, 0.0)
    owner.add_child(muzzle)

    var terrain := _make_block(Vector2(210.0, 0.0), Vector2(20.0, 120.0))
    world.add_child(terrain)

    var breakable := _make_block(Vector2(160.0, 120.0), Vector2(28.0, 90.0))
    breakable.add_to_group("breakable")
    world.add_child(breakable)

    var visuals = aim_visuals_script.new()
    world.add_child(visuals)
    visuals.configure(owner, muzzle, 450.0)
    await physics_frame
    await physics_frame

    var blocked: Dictionary = visuals.update_aim(
        Vector2(420.0, 0.0),
        Vector2.RIGHT,
        true,
    )
    expect_close(
        blocked.get("guide_start", Vector2.ONE),
        muzzle.global_position,
        0.01,
        "Gun guide and its origin marker must begin at the muzzle",
    )
    expect_close(
        blocked.get("shot_origin", Vector2.ONE),
        muzzle.global_position,
        0.01,
        "The firing snapshot must share the muzzle-based guide origin",
    )
    expect(
        visuals.has_method("build_guide_gradient"),
        "Aim visuals must expose the gradient geometry used by the rendered guide",
    )
    if visuals.has_method("build_guide_gradient"):
        var gradient: Dictionary = visuals.build_guide_gradient(
            blocked.get("guide_start", Vector2.ZERO),
            blocked.get("guide_end", Vector2.ZERO),
            4.0,
            1.5,
        )
        var points: PackedVector2Array = gradient.get("points", PackedVector2Array())
        var colors: PackedColorArray = gradient.get("colors", PackedColorArray())
        expect(
            points.size() == 4 and colors.size() == 4,
            "Guide gradient must provide one color for each tapered corridor vertex",
        )
        if points.size() == 4 and colors.size() == 4:
            expect(
                absf(points[0].distance_to(points[3]) - 4.0) <= 0.01,
                "Guide width at the muzzle must equal the configured near width",
            )
            expect(
                absf(points[1].distance_to(points[2]) - 6.0) <= 0.01,
                "Guide far width must increase by exactly 50 percent",
            )
            expect(
                is_equal_approx(colors[0].a, 1.0)
                and is_equal_approx(colors[3].a, 1.0),
                "Guide vertices beside the muzzle must have 100 percent opacity",
            )
            expect(
                is_zero_approx(colors[1].a) and is_zero_approx(colors[2].a),
                "Guide far-end vertices must fade completely to zero opacity",
            )
    expect(blocked.get("state") == "Blocked", "Terrain must select the Blocked crosshair shape")
    expect(bool(blocked.get("is_blocked", false)), "Terrain hit must be marked as blocked")
    expect_close(
        blocked.get("guide_end", Vector2.ZERO),
        blocked.get("block_point", Vector2.ONE),
        0.01,
        "Guide endpoint and real first obstruction must use one snapshot",
    )
    expect(
        float(blocked.get("guide_end", Vector2.ZERO).x) < 210.0,
        "Guide must end at the near face instead of drawing through terrain",
    )

    var breakable_hit: Dictionary = visuals.update_aim(
        Vector2(320.0, 240.0),
        Vector2.RIGHT,
        true,
    )
    expect(
        breakable_hit.get("state") == "Breakable",
        "The first yellow-structure hit must select the Breakable crosshair shape",
    )
    expect_close(
        breakable_hit.get("guide_end", Vector2.ZERO),
        breakable_hit.get("block_point", Vector2.ONE),
        0.01,
        "Breakable endpoint and guide endpoint must stay identical",
    )

    var disabled: Dictionary = visuals.update_aim(
        Vector2(300.0, -160.0),
        Vector2.RIGHT,
        false,
    )
    expect(disabled.get("state") == "Disabled", "Input lock must select Disabled")
    expect(
        not bool(disabled.get("guide_visible", true)),
        "Disabled aim must hide the stale guide",
    )

    var out_of_range: Dictionary = visuals.update_aim(
        Vector2(900.0, -600.0),
        Vector2.RIGHT,
        true,
    )
    expect(
        out_of_range.get("state") == "OutOfRange",
        "Crosshair beyond guide range must use the OutOfRange shape",
    )
    expect(
        float(out_of_range.get("muzzle_position", Vector2.ZERO).distance_to(
            out_of_range.get("guide_end", Vector2.ZERO)
        )) <= 450.01,
        "Guide geometry must never exceed the configured range",
    )

    var stable_direction: Dictionary = visuals.update_aim(
        muzzle.global_position,
        Vector2.UP,
        true,
    )
    expect_close(
        stable_direction.get("aim_direction", Vector2.ZERO),
        Vector2.UP,
        0.001,
        "Mouse at the muzzle must keep the last valid direction without zero-vector jitter",
    )

    var muzzle_wall := _make_block(Vector2(35.0, 0.0), Vector2(8.0, 80.0))
    world.add_child(muzzle_wall)
    await physics_frame
    await physics_frame
    var center_blocked: Dictionary = visuals.update_aim(
        Vector2(300.0, 0.0),
        Vector2.RIGHT,
        true,
    )
    expect(
        center_blocked.get("state") == "Blocked",
        "A wall immediately beyond the muzzle must block the guide",
    )
    expect(
        bool(center_blocked.get("guide_visible", false)),
        "A muzzle-based guide must keep its short blocked segment visible",
    )

    world.queue_free()


func _test_dash_afterimages(dash_pool_script: Script) -> void:
    var pool = dash_pool_script.new()
    root.add_child(pool)
    pool.configure(8, 6, 0.045, 35.0, 0.22)

    pool.update_dash(
        0.0,
        true,
        850.0,
        850.0,
        Vector2.ZERO,
        1,
        Vector2.RIGHT,
    )
    expect(pool.get_active_count() == 1, "Dash start must capture the first pose")

    pool.update_dash(
        0.05,
        true,
        500.0,
        850.0,
        Vector2(50.0, 0.0),
        1,
        Vector2.RIGHT,
    )
    expect(
        pool.get_active_count() == 1,
        "Speed below 70 percent of dash speed must not create afterimages",
    )

    for index in range(20):
        pool.update_dash(
            0.05,
            true,
            850.0,
            850.0,
            Vector2(50.0 + float(index + 1) * 40.0, 0.0),
            1,
            Vector2.RIGHT,
        )
    expect(
        pool.get_active_count() <= 6,
        "Normal dash density must stay within the six-active presentation budget",
    )
    expect(pool.get_pool_size() == 8, "The afterimage pool must have a hard cap of eight")
    expect(
        not pool.has_collision_nodes(),
        "Afterimages must not contain collision bodies, areas, or shapes",
    )

    pool.interrupt()
    pool.advance_lifetimes(0.09)
    expect(
        pool.get_active_count() == 0,
        "Interrupted dash afterimages must accelerate their fade instead of lingering",
    )

    pool.update_dash(
        0.0,
        true,
        850.0,
        850.0,
        Vector2(900.0, 0.0),
        -1,
        Vector2.LEFT,
    )
    expect(pool.get_active_count() == 1, "A later dash must reuse the fixed pool")
    pool.clear_all()
    expect(pool.get_active_count() == 0, "Reset must immediately clear all afterimages")

    pool.queue_free()


func _make_block(position_value: Vector2, size: Vector2) -> StaticBody2D:
    var body := StaticBody2D.new()
    body.position = position_value
    body.collision_layer = 2
    body.collision_mask = 0
    var shape_node := CollisionShape2D.new()
    var shape := RectangleShape2D.new()
    shape.size = size
    shape_node.shape = shape
    body.add_child(shape_node)
    return body


func _finish() -> void:
    if failures.is_empty():
        print("AIM_VISUALS_AND_DASH_TRAIL_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
