extends SceneTree

var failures: Array[String] = []

func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var scene_resource = load("res://scenes/main.tscn")
    expect(scene_resource != null, "Main scene must load")
    if scene_resource != null:
        var scene = scene_resource.instantiate()
        root.add_child(scene)
        current_scene = scene
        await process_frame
        await process_frame
        expect(get_nodes_in_group("player").size() == 1, "Scene must contain exactly one player")
        expect(get_nodes_in_group("breakable").size() >= 3, "Scene must contain breakable walls and supports")
        expect(get_nodes_in_group("hazard").size() >= 2, "Scene must contain two falling hazards")
        expect(get_nodes_in_group("pushable_rigidbody").size() >= 3, "Scene must contain a pushable crate and two releasable hazards")
        expect(get_nodes_in_group("exit").size() == 1, "Scene must contain one exit")
        expect(get_nodes_in_group("hud").size() == 1, "Scene must contain one HUD")
    if failures.is_empty():
        print("MAIN_SCENE_CONTRACT_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
