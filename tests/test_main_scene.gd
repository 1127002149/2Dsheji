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
        var status: Dictionary = scene.get_prototype_status()
        expect(get_nodes_in_group("player").size() == 1, "Scene must contain exactly one player")
        expect(get_nodes_in_group("breakable").size() >= 3, "Scene must contain breakable walls and supports")
        expect(get_nodes_in_group("hazard").size() >= 2, "Scene must contain two falling hazards")
        expect(get_nodes_in_group("pushable_rigidbody").size() >= 3, "Scene must contain a pushable crate and two releasable hazards")
        expect(get_nodes_in_group("target_dummy").size() == 3, "Scene must contain large, medium, and small target dummies")
        expect(get_nodes_in_group("enemy").size() == 2, "Scene must contain exactly two enemies")
        for enemy in get_nodes_in_group("enemy"):
            expect(enemy.max_health == 10, "Every enemy must have 10 maximum health")
            expect(enemy.health == 10, "Every enemy must start with 10 health")
            expect(enemy.behavior_tree != null, "Every enemy must own a behavior tree")
        expect(get_nodes_in_group("exit").size() == 1, "Scene must contain one exit")
        expect(get_nodes_in_group("hud").size() == 1, "Scene must contain one HUD")
        expect(status.get("world_width", 0.0) == 3200.0, "Scene must report a doubled 3200-pixel world width")
        expect(status.get("target_dummies", 0) == 3, "Diagnostics must report three target dummies")
        expect(status.get("enemies", 0) == 2, "Diagnostics must report two enemies")
        var expected_sizes := [Vector2(120, 160), Vector2(82, 118), Vector2(48, 78)]
        for size in expected_sizes:
            var found := false
            for dummy in get_nodes_in_group("target_dummy"):
                if dummy.has_method("get_target_size") and dummy.get_target_size() == size:
                    found = true
            expect(found, "Target dummy size %s must be present" % [size])
    if failures.is_empty():
        print("MAIN_SCENE_CONTRACT_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
