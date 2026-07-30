class_name GameplayRules
extends RefCounted

const WALL_GRIP_LIMIT := 2.0
const FALLING_MEDIUM_SPEED := 250.0
const FALLING_HEAVY_SPEED := 520.0

static func aim_direction(muzzle: Vector2, mouse: Vector2, fallback: Vector2) -> Vector2:
    var delta := mouse - muzzle
    if delta.length_squared() < 1.0:
        return fallback.normalized() if fallback.length_squared() > 0.0 else Vector2.RIGHT
    return delta.normalized()

static func wall_grip_expired(elapsed: float) -> bool:
    return elapsed >= WALL_GRIP_LIMIT

static func falling_damage(speed: float) -> int:
    var absolute_speed := absf(speed)
    if absolute_speed > FALLING_HEAVY_SPEED:
        return 2
    if absolute_speed >= FALLING_MEDIUM_SPEED:
        return 1
    return 0

static func can_act(state: String, action: String) -> bool:
    if state in ["hurt", "dead", "respawn"]:
        return false
    if state == "dash" and action in ["jump", "dash"]:
        return false
    return true
