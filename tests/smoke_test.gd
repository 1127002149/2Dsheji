extends SceneTree

var failures: Array[String] = []

func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var packed: PackedScene = load("res://scenes/main.tscn")
    var scene := packed.instantiate()
    root.add_child(scene)
    current_scene = scene
    await process_frame
    await process_frame
    expect(scene.has_method("get_prototype_status"), "Main must expose diagnostic status")
    if scene.has_method("get_prototype_status"):
        var status: Dictionary = scene.get_prototype_status()
        expect(status.get("players", 0) == 1, "Diagnostic status must report one player")
        expect(status.get("breakables", 0) >= 3, "Diagnostic status must report breakables")
        expect(status.get("hazards", 0) >= 2, "Diagnostic status must report hazards")
        expect(status.get("weapon_ready", false), "Diagnostic status must report a valid weapon library")
        expect(status.get("weapon_id", "") == "wpn_pistol_01", "Diagnostic status must report the equipped weapon ID")
        expect(status.get("weapon_library_version", "") == "0.10.0", "Diagnostic status must report library version 0.10.0")
        expect(status.get("formula_version", "") == "1.0.0", "Diagnostic status must report the unified formula version")
    var hazards := get_nodes_in_group("hazard")
    if not hazards.is_empty():
        hazards[0].arm_and_release()
        await create_timer(0.75).timeout
        expect(hazards[0].released, "Hazard must release after warning")
        expect(not hazards[0].freeze, "Released hazard must become dynamic")
    if failures.is_empty():
        print("SMOKE_TEST_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
