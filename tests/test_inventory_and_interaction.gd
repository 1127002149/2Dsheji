extends SceneTree

var failures: Array[String] = []


func expect(value: bool, message: String) -> void:
    if not value:
        failures.append(message)


func expect_equal(actual: Variant, expected: Variant, message: String) -> void:
    if actual != expected:
        failures.append("%s (actual=%s expected=%s)" % [message, actual, expected])


func _initialize() -> void:
    call_deferred("_run")


func _run() -> void:
    var inventory_script = load("res://scripts/inventory.gd")
    var pickup_script = load("res://scripts/item_pickup.gd")
    var player_script = load("res://scripts/player.gd")
    var hud_script = load("res://scripts/hud.gd")
    expect(inventory_script != null, "A real inventory model must exist")
    expect(pickup_script != null, "A real world pickup must exist")
    expect(player_script != null, "Player must load")
    expect(hud_script != null, "HUD must load")
    if (
        inventory_script == null
        or pickup_script == null
        or player_script == null
        or hud_script == null
    ):
        _finish()
        return

    var inventory = inventory_script.new()
    expect_equal(inventory.capacity, 64, "Backpack capacity must be exactly 64 slots")
    expect_equal(inventory.get_slots().size(), 64, "Backpack must expose all 64 slots")
    expect_equal(inventory.get_item_count(), 0, "New backpack must start empty")
    var first_item := {
        "id": "itm_energy_core",
        "display_name": "能源核心",
        "short_name": "芯",
        "quantity": 1,
        "color": "#FFD84A",
    }
    expect(inventory.add_item(first_item), "The first pickup must enter the backpack")
    expect_equal(inventory.get_item_count(), 1, "Collecting must occupy one slot")
    expect_equal(
        inventory.get_slots()[0].get("id"),
        "itm_energy_core",
        "Collected item must use the first empty slot",
    )
    for index in range(1, 64):
        inventory.add_item(
            {
                "id": "itm_test_%02d" % index,
                "display_name": "测试物品",
                "short_name": "物",
                "quantity": 1,
                "color": "#7BE7FF",
            }
        )
    expect_equal(inventory.get_item_count(), 64, "All 64 backpack slots must be usable")
    expect(
        not inventory.add_item(first_item),
        "A full backpack must reject another item without overwriting a slot",
    )

    var world := Node2D.new()
    root.add_child(world)
    current_scene = world
    var player = player_script.new()
    world.add_child(player)
    player.global_position = Vector2(100, 100)
    var pickup = pickup_script.new()
    pickup.configure(first_item)
    pickup.global_position = Vector2(130, 100)
    world.add_child(pickup)
    await process_frame

    expect(InputMap.has_action("interact"), "E interaction action must be registered")
    expect(InputMap.has_action("toggle_backpack"), "B backpack action must be registered")
    expect(
        player.has_method("set_nearby_interactable")
        and player.has_method("try_interact"),
        "Player must expose proximity interaction behavior",
    )
    if (
        player.has_method("set_nearby_interactable")
        and player.has_method("try_interact")
    ):
        player.set_nearby_interactable(pickup)
        expect(player.try_interact(), "E interaction must collect the nearby item")
        await process_frame
        expect_equal(
            player.inventory.get_item_count(),
            1,
            "Collected world item must be stored in the player's backpack",
        )

    var hud = hud_script.new()
    world.add_child(hud)
    await process_frame
    hud.bind_player(player)
    expect(hud.inventory_hud != null, "HUD must build the backpack interface")
    if hud.inventory_hud != null:
        expect_equal(
            hud.inventory_hud.slot_views.size(),
            64,
            "Backpack UI must render a complete 8 by 8 grid",
        )
        expect(
            not hud.inventory_hud.visible,
            "Backpack must be closed before the player presses B",
        )
        player.toggle_inventory()
        await process_frame
        expect(
            hud.inventory_hud.visible,
            "B action must open the backpack interface",
        )
        expect_equal(
            hud.inventory_hud.filled_slot_count,
            1,
            "Backpack UI must reflect the collected item",
        )

    var main_scene: PackedScene = load("res://scenes/main.tscn")
    var main = main_scene.instantiate()
    root.add_child(main)
    await process_frame
    expect_equal(
        get_nodes_in_group("item_pickup").size(),
        1,
        "The graybox map must contain one collectible item",
    )

    world.queue_free()
    main.queue_free()
    _finish()


func _finish() -> void:
    if failures.is_empty():
        print("INVENTORY_AND_INTERACTION_OK")
        call_deferred("quit", 0)
        return
    for failure in failures:
        push_error(failure)
    call_deferred("quit", 1)
