class_name Projectile
extends Node2D

const SPEED := 1150.0
const LIFETIME := 1.5

var direction := Vector2.RIGHT
var source_body: CollisionObject2D
var age := 0.0

func setup(new_direction: Vector2, owner_body: CollisionObject2D) -> void:
    direction = new_direction.normalized()
    source_body = owner_body
    rotation = direction.angle()

func _ready() -> void:
    z_index = 12
    queue_redraw()

func _physics_process(delta: float) -> void:
    var start := global_position
    var finish := start + direction * SPEED * delta
    var query := PhysicsRayQueryParameters2D.create(start, finish)
    query.collide_with_areas = true
    query.collide_with_bodies = true
    if is_instance_valid(source_body):
        query.exclude = [source_body.get_rid()]
    var hit := get_world_2d().direct_space_state.intersect_ray(query)
    if not hit.is_empty():
        global_position = hit.position
        var collider: Object = hit.collider
        if collider.has_method("apply_damage"):
            collider.apply_damage(1, hit.position)
        queue_free()
        return
    global_position = finish
    age += delta
    if age >= LIFETIME:
        queue_free()

func _draw() -> void:
    draw_line(Vector2(-12, 0), Vector2.ZERO, Color(1.0, 0.92, 0.45, 0.55), 3.0)
    draw_circle(Vector2.ZERO, 5.0, Color.WHITE)

