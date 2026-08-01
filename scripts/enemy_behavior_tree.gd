class_name EnemyBehaviorTree
extends RefCounted

enum Status {
    SUCCESS,
    FAILURE,
    RUNNING,
}


class BehaviorNode:
    extends RefCounted

    func tick(_delta: float) -> int:
        return Status.FAILURE

    func describe() -> Dictionary:
        return {}


class ConditionNode:
    extends BehaviorNode

    var condition_name := ""
    var predicate: Callable

    func _init(new_name: String, new_predicate: Callable) -> void:
        condition_name = new_name
        predicate = new_predicate

    func tick(_delta: float) -> int:
        return Status.SUCCESS if bool(predicate.call()) else Status.FAILURE

    func describe() -> Dictionary:
        return {"type": "condition", "name": condition_name}


class ActionNode:
    extends BehaviorNode

    var action_name := ""
    var action: Callable

    func _init(new_name: String, new_action: Callable) -> void:
        action_name = new_name
        action = new_action

    func tick(delta: float) -> int:
        return int(action.call(delta))

    func describe() -> Dictionary:
        return {"type": "action", "name": action_name}


class SequenceNode:
    extends BehaviorNode

    var children: Array = []

    func _init(new_children: Array) -> void:
        children = new_children

    func tick(delta: float) -> int:
        for child in children:
            var status: int = child.tick(delta)
            if status != Status.SUCCESS:
                return status
        return Status.SUCCESS

    func describe() -> Dictionary:
        var descriptions: Array = []
        for child in children:
            descriptions.append(child.describe())
        return {"type": "sequence", "children": descriptions}


class SelectorNode:
    extends BehaviorNode

    var children: Array = []

    func _init(new_children: Array) -> void:
        children = new_children

    func tick(delta: float) -> int:
        for child in children:
            var status: int = child.tick(delta)
            if status != Status.FAILURE:
                return status
        return Status.FAILURE

    func describe() -> Dictionary:
        var descriptions: Array = []
        for child in children:
            descriptions.append(child.describe())
        return {"type": "selector", "children": descriptions}


var actor
var root: BehaviorNode


func configure(new_actor) -> void:
    actor = new_actor
    root = SelectorNode.new([
        SequenceNode.new([
            ConditionNode.new(
                "player_visible_in_alert_range",
                Callable(actor, "can_detect_player")
            ),
            ActionNode.new("chase_player", Callable(actor, "perform_chase")),
        ]),
        ActionNode.new("patrol", Callable(actor, "perform_patrol")),
    ])


func tick(delta: float) -> int:
    if root == null:
        return Status.FAILURE
    return root.tick(delta)


func get_structure() -> Dictionary:
    return {} if root == null else root.describe()
