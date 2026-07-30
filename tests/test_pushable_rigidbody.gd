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
    var pushable_script = load("res://scripts/pushable_body.gd")
    var player_script = load("res://scripts/player.gd")
    var hazard_script = load("res://scripts/falling_hazard.gd")
    expect(pushable_script != null, "A reusable pushable rigid-body script must exist")
    expect(player_script != null, "Player script must load")
    expect(hazard_script != null, "Falling hazard script must load")
    if (
        pushable_script == null
        or player_script == null
        or hazard_script == null
    ):
        _finish()
        return

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world

    var pushable = pushable_script.new()
    world.add_child(pushable)
    await process_frame
    expect(
        pushable.is_in_group("pushable_rigidbody"),
        "Dynamic crates must advertise the pushable-rigidbody contract",
    )

    pushable.linear_velocity = Vector2.ZERO
    expect(
        pushable.receive_character_push(1.0, 360.0, true),
        "A grounded character must be able to push a dynamic rigid body",
    )
    var grounded_speed: float = pushable.linear_velocity.x
    expect(
        grounded_speed > 0.0,
        "Pushing right must add rightward horizontal velocity",
    )

    pushable.linear_velocity = Vector2.ZERO
    expect(
        pushable.receive_character_push(1.0, 360.0, false),
        "An airborne side collision may still give the body a reduced push",
    )
    var airborne_speed: float = pushable.linear_velocity.x
    expect(
        airborne_speed > 0.0 and airborne_speed < grounded_speed,
        "Airborne pushing must be clearly weaker than grounded pushing",
    )

    pushable.linear_velocity = Vector2(pushable.max_horizontal_speed - 0.5, 0.0)
    pushable.receive_character_push(1.0, 2000.0, true)
    expect(
        pushable.linear_velocity.x <= pushable.max_horizontal_speed,
        "Repeated character pushes must respect the rigid body's speed cap",
    )

    pushable.freeze = true
    var frozen_velocity: Vector2 = pushable.linear_velocity
    expect(
        not pushable.receive_character_push(-1.0, 360.0, true),
        "Frozen rigid bodies must reject character push input",
    )
    expect_close(
        pushable.linear_velocity.x,
        frozen_velocity.x,
        0.001,
        "Rejected pushes must not alter a frozen body's velocity",
    )

    var hazard = hazard_script.new()
    world.add_child(hazard)
    await process_frame
    expect(
        not hazard.receive_character_push(1.0, 360.0, true),
        "A suspended falling hazard must stay fixed before release",
    )
    hazard.released = true
    hazard.freeze = false
    expect(
        hazard.receive_character_push(1.0, 360.0, true),
        "A released falling hazard must use the shared push behavior",
    )

    var player = player_script.new()
    world.add_child(player)
    await process_frame
    expect(
        player.has_method("push_collided_rigid_bodies"),
        "Player movement must route side collisions into rigid-body pushing",
    )

    var main_scene: PackedScene = load("res://scenes/main.tscn")
    var main = main_scene.instantiate()
    root.add_child(main)
    await process_frame
    expect(
        main.get_node_or_null("PushableCrate") != null,
        "The graybox start area must contain a named pushable test crate",
    )
    expect(
        get_nodes_in_group("pushable_rigidbody").size() >= 3,
        "The test crate and both falling hazards must share the push contract",
    )
    var scene_crate = main.get_node_or_null("PushableCrate")
    if scene_crate != null:
        var crate_start_x: float = scene_crate.global_position.x
        Input.action_press("move_right")
        for frame_index in range(90):
            await physics_frame
        Input.action_release("move_right")
        expect(
            scene_crate.global_position.x > crate_start_x + 12.0,
            "Holding toward the start-area crate must physically move it",
        )

    world.queue_free()
    main.queue_free()
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("PUSHABLE_RIGIDBODY_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
