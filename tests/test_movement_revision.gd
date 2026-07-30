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
    expect(player.has_method("apply_wall_space_climb"), "Player must centralize gentle wall-space climbing")
    if (
        not player.has_method("apply_air_hold")
        or not player.has_method("try_double_jump")
        or not player.has_method("calculate_dash_velocity")
        or not player.has_method("apply_wall_space_climb")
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

    player.wall_space_climb_remaining = 0.35
    player.jump_buffer_timer = 0.1
    player.velocity = Vector2(300.0, 220.0)
    expect(player.apply_wall_space_climb(0.20, true), "Holding Space on a wall must start a gentle climb")
    expect_close(player.velocity.x, 0.0, 0.001, "Wall Space must not kick the player away from the wall")
    expect(player.velocity.y <= -60.0 and player.velocity.y >= -120.0, "Wall Space climb must be gentle rather than a jump impulse")
    expect_close(player.wall_space_climb_remaining, 0.15, 0.001, "Wall Space climb must have a short distance budget")
    expect_close(player.jump_buffer_timer, 0.0, 0.001, "Wall Space climb must consume the jump request")
    player.apply_wall_space_climb(0.20, true)
    expect(not player.apply_wall_space_climb(0.01, true), "Holding Space must stop climbing after the short wall budget")

    _finish()

func _finish() -> void:
    if failures.is_empty():
        print("MOVEMENT_REVISION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
