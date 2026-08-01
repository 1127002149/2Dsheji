class_name WeaponLoadout
extends RefCounted

const WeaponRuntimeScript = preload("res://scripts/weapon_runtime.gd")

var library
var owner_id := ""
var equipped_ids: Array[String] = []
var slots: Array[Dictionary] = []
var runtimes: Array = []
var active_slot := 0
var target_slot := -1
var queued_target := -1
var switch_phase := "Ready"
var switch_duration := 0.0
var switch_remaining := 0.0
var expanded_remaining := 0.0
var block_reason := ""
var switch_sequence := 0
var reload_sequence := 0
var last_reload_weapon_id := ""


func configure(
    new_library,
    new_equipped_ids: Array,
    new_owner_id: String
) -> void:
    library = new_library
    owner_id = new_owner_id
    equipped_ids.clear()
    for weapon_id in new_equipped_ids:
        equipped_ids.append(str(weapon_id))
    slots.clear()
    runtimes.clear()
    active_slot = 0
    target_slot = -1
    queued_target = -1
    switch_phase = "Ready"
    switch_duration = 0.0
    switch_remaining = 0.0
    expanded_remaining = 0.0
    block_reason = ""
    switch_sequence = 0
    reload_sequence = 0
    last_reload_weapon_id = ""

    for index in range(equipped_ids.size()):
        var definition: Dictionary = library.require_weapon(equipped_ids[index])
        var runtime = WeaponRuntimeScript.new()
        runtime.configure(definition, "%s:slot:%d" % [owner_id, index + 1])
        runtimes.append(runtime)
        slots.append(
            {
                "slot_index": index,
                "weapon_id": equipped_ids[index],
                "ammo_in_magazine": float(definition.get("magazine_size", 1)),
                "reserve": int(definition.get("reserve_ammo", 0)),
                "heat": 0.0,
                "cooldown": 0.0,
                "reload_state": "Ready",
                "reload_remaining": 0.0,
            }
        )


func tick(delta: float, locomotion_state: String = "") -> bool:
    expanded_remaining = maxf(0.0, expanded_remaining - delta)
    for index in range(runtimes.size()):
        runtimes[index].tick(delta)
        slots[index]["cooldown"] = runtimes[index].cooldown_remaining
        _tick_slot_resource(index, delta)

    if switch_phase == "Ready":
        if queued_target >= 0 and _state_allows_switch(locomotion_state):
            var next_target := queued_target
            queued_target = -1
            _start_switch(next_target)
        return false

    switch_remaining = maxf(0.0, switch_remaining - delta)
    if switch_duration > 0.0 and switch_remaining <= switch_duration * 0.5:
        switch_phase = "Equip"
    if switch_remaining > 0.0:
        return false

    active_slot = target_slot
    target_slot = -1
    switch_phase = "Ready"
    block_reason = ""
    expanded_remaining = 1.5
    switch_sequence += 1
    return true


func _tick_slot_resource(index: int, delta: float) -> void:
    var definition: Dictionary = library.require_weapon(equipped_ids[index])
    var slot := slots[index]
    if slot["reload_state"] == "Reloading":
        slot["reload_remaining"] = maxf(
            0.0,
            float(slot["reload_remaining"]) - delta
        )
        if float(slot["reload_remaining"]) <= 0.0:
            _commit_reload(index)
    if str(definition.get("ammo_model", "magazine")) == "energy":
        var capacity := float(definition.get("magazine_size", 1))
        slot["ammo_in_magazine"] = minf(
            capacity,
            float(slot["ammo_in_magazine"])
            + float(definition.get("resource_regen", 0.0)) * delta
        )


func request_switch(direction: int, locomotion_state: String) -> bool:
    if equipped_ids.size() <= 1 or direction == 0:
        return false
    if not _state_allows_switch(locomotion_state):
        block_reason = _state_block_reason(locomotion_state)
        return false
    var base_slot := target_slot if target_slot >= 0 else active_slot
    var next_slot := posmod(base_slot + signi(direction), equipped_ids.size())
    if switch_phase != "Ready":
        queued_target = next_slot
        expanded_remaining = 1.5
        return true
    _start_switch(next_slot)
    return true


func _start_switch(next_slot: int) -> void:
    target_slot = next_slot
    switch_phase = "Holster"
    switch_duration = float(
        library.require_weapon(equipped_ids[next_slot]).get("switch_time", 0.18)
    )
    switch_remaining = switch_duration
    expanded_remaining = 1.5
    block_reason = ""


func _state_allows_switch(locomotion_state: String) -> bool:
    return locomotion_state not in [
        "hurt",
        "dead",
        "respawn",
        "victory",
        "configuration_error",
    ]


func _state_block_reason(locomotion_state: String) -> String:
    match locomotion_state:
        "hurt":
            return "受伤硬直"
        "dead", "respawn":
            return "无法操作"
        "victory":
            return "关卡完成"
        "configuration_error":
            return "武器库错误"
        _:
            return "当前状态不可切换"


func can_fire() -> bool:
    if switch_phase != "Ready" or runtimes.is_empty():
        return false
    var slot := slots[active_slot]
    if slot["reload_state"] == "Reloading":
        return false
    var definition := get_active_definition()
    return (
        float(slot["ammo_in_magazine"])
        >= float(definition.get("ammo_cost", 1.0))
        and runtimes[active_slot].can_fire()
    )


func try_create_shot(owner_snapshot: Dictionary) -> Dictionary:
    if not can_fire():
        if switch_phase == "Ready":
            _start_reload_if_needed(active_slot)
        return {}
    var shot: Dictionary = runtimes[active_slot].try_create_shot(owner_snapshot)
    if shot.is_empty():
        return {}
    var definition := get_active_definition()
    var slot := slots[active_slot]
    slot["ammo_in_magazine"] = maxf(
        0.0,
        float(slot["ammo_in_magazine"])
        - float(definition.get("ammo_cost", 1.0))
    )
    slot["cooldown"] = runtimes[active_slot].cooldown_remaining
    _start_reload_if_needed(active_slot)
    return shot


func _start_reload_if_needed(index: int) -> void:
    var definition: Dictionary = library.require_weapon(equipped_ids[index])
    var slot := slots[index]
    if str(definition.get("ammo_model", "magazine")) != "magazine":
        return
    if float(slot["ammo_in_magazine"]) >= float(
        definition.get("ammo_cost", 1.0)
    ):
        return
    if int(slot["reserve"]) == 0 or slot["reload_state"] == "Reloading":
        return
    slot["reload_state"] = "Reloading"
    slot["reload_remaining"] = float(definition.get("reload_time", 1.0))
    reload_sequence += 1
    last_reload_weapon_id = equipped_ids[index]


func _commit_reload(index: int) -> void:
    var definition: Dictionary = library.require_weapon(equipped_ids[index])
    var slot := slots[index]
    var capacity := int(definition.get("magazine_size", 1))
    var needed := maxi(0, capacity - int(floor(float(slot["ammo_in_magazine"]))))
    var reserve := int(slot["reserve"])
    var loaded := needed if reserve < 0 else mini(needed, reserve)
    slot["ammo_in_magazine"] = float(
        int(floor(float(slot["ammo_in_magazine"]))) + loaded
    )
    if reserve >= 0:
        slot["reserve"] = reserve - loaded
    slot["reload_state"] = "Ready"
    slot["reload_remaining"] = 0.0


func get_active_definition() -> Dictionary:
    if equipped_ids.is_empty():
        return {}
    return library.require_weapon(equipped_ids[active_slot])


func get_active_runtime():
    return null if runtimes.is_empty() else runtimes[active_slot]


func get_active_weapon_id() -> String:
    return "" if equipped_ids.is_empty() else equipped_ids[active_slot]


func get_reload_sequence() -> int:
    return reload_sequence


func get_equipped_ids() -> Array[String]:
    return equipped_ids.duplicate()


func is_switching() -> bool:
    return switch_phase != "Ready"


func get_hud_view_model() -> Dictionary:
    if equipped_ids.is_empty():
        return {}
    var previous_slot := posmod(active_slot - 1, equipped_ids.size())
    var next_slot := posmod(active_slot + 1, equipped_ids.size())
    var progress := (
        1.0
        if switch_phase == "Ready"
        else 1.0 - switch_remaining / maxf(switch_duration, 0.001)
    )
    var view_model := {
        "current": _slot_view(active_slot),
        "previous": _slot_view(previous_slot),
        "next": _slot_view(next_slot),
        "active_slot": active_slot,
        "target_slot": target_slot,
        "phase": switch_phase,
        "switch_progress": clampf(progress, 0.0, 1.0),
        "block_reason": block_reason,
        "expanded": expanded_remaining > 0.0 or switch_phase != "Ready",
        "switch_sequence": switch_sequence,
    }
    _deep_freeze(view_model)
    return view_model


func _slot_view(index: int) -> Dictionary:
    var definition: Dictionary = library.require_weapon(equipped_ids[index])
    var slot := slots[index]
    var ammo_model := str(definition.get("ammo_model", "magazine"))
    var ammo_value := int(floor(float(slot["ammo_in_magazine"])))
    var reserve := int(slot["reserve"])
    var ammo_text := (
        "%d%%" % ammo_value
        if ammo_model == "energy"
        else "%d / %s" % [ammo_value, "∞" if reserve < 0 else str(reserve)]
    )
    return {
        "slot_index": index,
        "weapon_id": equipped_ids[index],
        "display_name": definition.get("display_name", ""),
        "role": definition.get("role", ""),
        "ammo_model": ammo_model,
        "ammo_in_magazine": ammo_value,
        "reserve": reserve,
        "ammo_text": ammo_text,
        "reload_state": slot["reload_state"],
        "reload_remaining": slot["reload_remaining"],
        "cooldown": slot["cooldown"],
        "hud_color": definition.get("hud_color", "#65D9FF"),
        "traits": definition.get("traits", []),
    }


func _deep_freeze(value: Variant) -> void:
    if value is Dictionary:
        for key in value:
            _deep_freeze(value[key])
        value.make_read_only()
    elif value is Array:
        for item in value:
            _deep_freeze(item)
        value.make_read_only()
