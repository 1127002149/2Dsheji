class_name Inventory
extends RefCounted

signal changed(snapshot: Dictionary)

const DEFAULT_CAPACITY := 64

var capacity := DEFAULT_CAPACITY
var slots: Array = []


func _init(new_capacity: int = DEFAULT_CAPACITY) -> void:
    capacity = maxi(1, new_capacity)
    slots.resize(capacity)
    for index in range(capacity):
        slots[index] = {}


func add_item(item: Dictionary) -> bool:
    if str(item.get("id", "")).is_empty():
        return false
    for index in range(capacity):
        if not slots[index].is_empty():
            continue
        slots[index] = _normalize_item(item)
        changed.emit(get_snapshot())
        return true
    return false


func get_slots() -> Array:
    return slots.duplicate(true)


func get_item_count() -> int:
    var count := 0
    for slot in slots:
        if not slot.is_empty():
            count += 1
    return count


func get_snapshot() -> Dictionary:
    var snapshot := {
        "capacity": capacity,
        "filled": get_item_count(),
        "slots": get_slots(),
    }
    _deep_freeze(snapshot)
    return snapshot


func _normalize_item(item: Dictionary) -> Dictionary:
    return {
        "id": str(item.get("id", "")),
        "display_name": str(item.get("display_name", "未命名物品")),
        "short_name": str(item.get("short_name", "物")),
        "quantity": maxi(1, int(item.get("quantity", 1))),
        "description": str(item.get("description", "")),
        "color": str(item.get("color", "#FFD84A")),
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
