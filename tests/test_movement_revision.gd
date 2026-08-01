extends SceneTree

var failures: Array[String] = []

func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func expect_close(actual: float, expected: float, tolerance: float, message: String) -> void:
    if absf(actual - expected) > tolerance:
        failures.append("%s (actual=%s expected=%s)" % [message, actual, expected])

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var player_script = load("res://scripts/player.gd")
    expect(player_script != null, "Player script must load")
    if player_script == null:
        _finish()
        return
    var player = player_script.new()
    root.add_child(player)
    await process_frame

    expect(player.has_method("apply_air_hold"), "Player must expose the air-hold transition used by physics")
    expect(player.has_method("try_double_jump"), "Player must expose the double-jump transition used by physics")
    expect(player.has_method("calculate_dash_velocity"), "Player must centralize horizontal-only dash velocity")
    expect(player.has_method("apply_wall_pull"), "Player must centralize the interactable-wall pull transition")
    if (
        not player.has_method("apply_air_hold")
        or not player.has_method("try_double_jump")
        or not player.has_method("calculate_dash_velocity")
        or not player.has_method("apply_wall_pull")
    ):
        _finish()
        return

    player.hover_remaining = 0.5
    player.velocity.y = 40.0
    var hover_scale: float = player.apply_air_hold(0.25, true)
    expect(hover_scale < 0.35, "Holding Space near the apex must greatly reduce gravity")
    expect_close(player.hover_remaining, 0.25, 0.001, "Air hold must consume the shared 0.5 second budget")
    player.apply_air_hold(0.25, true)
    expect_close(player.hover_remaining, 0.0, 0.001, "Air hold must stop after a total of 0.5 seconds")
    var exhausted_scale: float = player.apply_air_hold(0.1, true)
    expect(exhausted_scale >= 1.0, "Exhausted air hold must restore normal falling gravity")

    player.air_jumps_available = 1
    player.velocity = Vector2(120.0, 180.0)
    expect(player.try_double_jump(false, false), "One airborne double jump must be accepted")
    expect(player.air_jumps_available == 0, "Double jump must consume the only airborne jump")
    expect(player.velocity.y < -500.0, "Double jump must create a clear upward jump without changing horizontal control")
    expect_close(player.velocity.x, 120.0, 0.001, "Double jump must preserve horizontal velocity")
    expect(not player.try_double_jump(false, false), "A third jump in the same airtime must be rejected")

    var up_dash: Vector2 = player.calculate_dash_velocity(1.0, true, false)
    expect_close(up_dash.x, 850.0, 0.001, "Dash with right input must remain horizontal")
    expect_close(up_dash.y, 0.0, 0.001, "Holding up must not create an upward dash")
    player.facing = -1
    var down_dash: Vector2 = player.calculate_dash_velocity(0.0, false, true)
    expect_close(down_dash.x, -850.0, 0.001, "Dash without horizontal input must use facing")
    expect_close(down_dash.y, 0.0, 0.001, "Holding down must not create a downward dash")

    player.velocity = Vector2(600.0, 180.0)
    player.air_jumps_available = 0
    player.hover_remaining = 0.0
    expect(
        player.apply_wall_pull(0.05, 1, true, false, false),
        "Holding toward an interactable wall must maintain wall pull without a time limit",
    )
    expect(
        player.velocity.x > 300.0,
        "Wall contact must decelerate incoming momentum smoothly instead of stopping it instantly",
    )
    expect(
        player.air_jumps_available == 1,
        "Contact with an interactable wall must restore the airborne jump",
    )
    expect(
        not player.apply_wall_pull(0.05, 1, false, false, false),
        "Releasing the wall-side direction must detach immediately",
    )

    player.velocity = Vector2(80.0, 120.0)
    player.air_jumps_available = 0
    expect(
        player.apply_wall_pull(0.016, 1, true, true, true),
        "Pressing jump during wall pull must consume the refreshed double jump",
    )
    expect(
        player.velocity.y < -500.0 and player.air_jumps_available == 0,
        "Wall-assisted double jump must produce a full upward impulse",
    )
    expect_close(
        player.hover_remaining,
        player.hover_duration,
        0.001,
        "Each wall-assisted jump must restore the air-hold window between jump inputs",
    )
    expect(
        player.apply_wall_pull(0.05, 1, true, false, true),
        "Continuing to hold toward the wall must stay in wall pull during the re-arm cooldown",
    )
    expect(
        player.air_jumps_available == 0,
        "Sustained interactable-wall contact must not instantly re-arm another double jump",
    )
    player.velocity = Vector2(80.0, 120.0)
    expect(
        not player.apply_wall_pull(0.016, 1, true, true, true)
        or player.velocity.y > -500.0,
        "Repeated jump presses during cooldown must not allow continuous wall climbing",
    )
    player.apply_wall_pull(player.wall_jump_rearm_cooldown, 1, true, false, true)
    expect(
        player.air_jumps_available == 1,
        "Wall contact must re-arm one final wall-assisted jump after the cooldown expires",
    )
    player.velocity = Vector2(80.0, 120.0)
    expect(
        player.apply_wall_pull(0.016, 1, true, true, true),
        "The second wall-assisted jump in one airtime must still be available",
    )
    expect(
        player.velocity.y < -500.0 and player.air_jumps_available == 0,
        "The second wall-assisted jump must consume the final climb step",
    )
    player.apply_wall_pull(player.wall_jump_rearm_cooldown, 1, true, false, true)
    expect(
        player.air_jumps_available == 0,
        "Waiting on the same wall must not restore jumps after the wall-climb budget is exhausted",
    )
    player.velocity = Vector2(80.0, 120.0)
    player.apply_wall_pull(0.016, 1, true, true, true)
    expect(
        player.velocity.y > -500.0,
        "A third wall-assisted jump in one airtime must be rejected",
    )

    _finish()

func _finish() -> void:
    if failures.is_empty():
        print("MOVEMENT_REVISION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
