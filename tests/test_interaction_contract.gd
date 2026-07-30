extends SceneTree

var failures: Array[String] = []

func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var breakable_script = load("res://scripts/breakable.gd")
    var hazard_script = load("res://scripts/falling_hazard.gd")
    expect(breakable_script != null, "Breakable script must load")
    expect(hazard_script != null, "FallingHazard script must load")
    if breakable_script != null and hazard_script != null:
        var hazard = hazard_script.new()
        root.add_child(hazard)
        hazard.configure(Vector2(180, 44))
        var support = breakable_script.new()
        root.add_child(support)
        support.configure(Vector2(22, 170), "SUPPORT", 3)
        support.target_hazard = hazard
        var broken_count := [0]
        support.broken.connect(func(_kind: String): broken_count[0] += 1)
        support.apply_damage(1, Vector2.ZERO)
        support.apply_damage(1, Vector2.ZERO)
        support.apply_damage(1, Vector2.ZERO)
        support.apply_damage(1, Vector2.ZERO)
        await process_frame
        expect(broken_count[0] == 1, "Support must emit broken exactly once")
        expect(hazard.armed, "Support destruction must arm its hazard")
        hazard.arm_and_release()
        expect(hazard.release_requested_count == 1, "Hazard release must be idempotent")
    if failures.is_empty():
        print("INTERACTION_CONTRACT_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
