extends SceneTree

func fail(message: String) -> void:
    push_error(message)
    quit(1)

func _initialize() -> void:
    call_deferred("_run")

func _run() -> void:
    var player_script = load("res://scripts/player.gd")
    if player_script == null:
        fail("Player script must load")
        return
    var player = player_script.new()
    root.add_child(player)
    await process_frame
    if player.max_health != 3 or player.health != 3:
        fail("Player must start with three health")
        return
    if player.dashes_available != 1:
        fail("Player must start with one dash")
        return
    if player.get_node_or_null("CollisionShape2D") == null:
        fail("Player must create a collision shape")
        return
    if player.get_node_or_null("Camera2D") == null:
        fail("Player must create a camera")
        return
    if not player.has_signal("health_changed") or not player.has_signal("movement_status") or not player.has_signal("died"):
        fail("Player must expose HUD and death signals")
        return
    print("PLAYER_CONTRACT_OK")
    quit(0)
