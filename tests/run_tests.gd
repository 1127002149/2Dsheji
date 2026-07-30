extends SceneTree

var failures: Array[String] = []

func expect_true(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func expect_equal(actual: Variant, expected: Variant, message: String) -> void:
    if actual != expected:
        failures.append("%s (actual=%s expected=%s)" % [message, actual, expected])

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var rules = load("res://scripts/gameplay_rules.gd")
    expect_true(rules != null, "GameplayRules script must load")
    if rules != null:
        expect_true(
            rules.aim_direction(Vector2.ZERO, Vector2(10.0, 0.0), Vector2.UP).is_equal_approx(Vector2.RIGHT),
            "aim direction should point from muzzle to mouse"
        )
        expect_true(
            rules.aim_direction(Vector2.ZERO, Vector2.ZERO, Vector2.UP).is_equal_approx(Vector2.UP),
            "zero-length aim should use fallback"
        )
        expect_true(not rules.wall_grip_expired(1.99), "wall grip must remain before 2 seconds")
        expect_true(rules.wall_grip_expired(2.0), "wall grip must expire at 2 seconds")
        expect_equal(rules.falling_damage(249.0), 0, "slow falling object should not hurt")
        expect_equal(rules.falling_damage(250.0), 1, "medium falling object should deal one damage")
        expect_equal(rules.falling_damage(521.0), 2, "fast falling object should deal two damage")
        expect_true(rules.can_act("dash", "shoot"), "dash should allow shooting")
        expect_true(not rules.can_act("hurt", "shoot"), "hurt should block shooting")
        expect_true(not rules.can_act("dead", "dash"), "dead should block dashing")
    if failures.is_empty():
        print("RULE_TESTS_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
