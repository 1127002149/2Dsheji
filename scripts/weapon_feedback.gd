class_name WeaponFeedback
extends Node

var target_camera: Camera2D
var neutral_offset := Vector2.ZERO
var remaining := 0.0
var shake_duration := 0.0
var shake_amplitude := 0.0
var shake_frequency_hz := 0.0
var phase := 0.0


func configure(camera: Camera2D) -> void:
    target_camera = camera
    neutral_offset = camera.offset if camera != null else Vector2.ZERO


static func shake_profile_for(weapon_definition: Dictionary) -> Dictionary:
    var damage := maxf(float(weapon_definition.get("base_damage", 0.0)), 0.0)
    var projectile_speed := maxf(
        float(weapon_definition.get("speed", 0.0)),
        0.0
    )
    var rpm := maxf(float(weapon_definition.get("rpm", 0.0)), 0.0)
    var kinetic_proxy := damage * projectile_speed / 1000.0
    var kinetic_ratio := clampf(kinetic_proxy / 320.0, 0.0, 1.0)
    var amplitude := clampf(
        1.1 + sqrt(kinetic_proxy) * 0.25,
        1.2,
        6.0
    )
    amplitude = clampf(
        amplitude * float(weapon_definition.get("camera_shake_multiplier", 1.0)),
        0.2,
        6.0
    )
    var frequency_hz := clampf(
        lerpf(38.0, 16.0, kinetic_ratio) + minf(rpm / 240.0, 2.5),
        16.0,
        40.0
    )
    var duration := clampf(
        0.055 + amplitude * 0.015,
        0.075,
        0.15
    )
    var profile := {
        "weapon_id": str(weapon_definition.get("id", "")),
        "kinetic_proxy": kinetic_proxy,
        "amplitude": amplitude,
        "frequency_hz": frequency_hz,
        "duration": duration,
    }
    profile.make_read_only()
    return profile


func trigger_weapon(weapon_definition: Dictionary) -> Dictionary:
    var profile := shake_profile_for(weapon_definition)
    var new_amplitude := float(profile.get("amplitude", 0.0))
    var carried_amplitude := shake_amplitude * 0.25 if remaining > 0.0 else 0.0
    shake_amplitude = minf(
        minf(new_amplitude + carried_amplitude, new_amplitude * 1.25),
        7.0,
    )
    shake_frequency_hz = float(profile.get("frequency_hz", 20.0))
    shake_duration = float(profile.get("duration", 0.1))
    remaining = shake_duration
    phase = 0.0
    return profile


func clear() -> void:
    remaining = 0.0
    shake_duration = 0.0
    shake_amplitude = 0.0
    phase = 0.0
    if is_instance_valid(target_camera):
        target_camera.offset = neutral_offset


func _process(delta: float) -> void:
    if not is_instance_valid(target_camera):
        return
    if remaining <= 0.0 or shake_duration <= 0.0:
        target_camera.offset = neutral_offset
        return
    remaining = maxf(0.0, remaining - delta)
    if remaining <= 0.0:
        target_camera.offset = neutral_offset
        return
    phase += TAU * shake_frequency_hz * delta
    var envelope := sqrt(remaining / shake_duration)
    var current_amplitude := shake_amplitude * envelope
    target_camera.offset = neutral_offset + Vector2(
        sin(phase * 1.73) * current_amplitude * 0.42,
        sin(phase) * current_amplitude
    )
