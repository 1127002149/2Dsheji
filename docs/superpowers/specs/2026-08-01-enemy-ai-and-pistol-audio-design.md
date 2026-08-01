# Enemy AI and Pistol Audio Design

## Goal

Bind the pistol to the newly supplied `手枪开火.mp3` resource and add two damageable enemies with patrol, alert, chase, disengage, and monster-to-monster damage behavior.

## Audio

The pistol `fire_sound` points directly to `res://assets/audio/手枪开火.mp3`. Reload audio remains `sfx_pistol_reload.mp3`. Godot must import and load the new MP3 as an `AudioStream`; the earlier cleaned pistol WAV remains available but is no longer active.

## Enemy Architecture

`EnemyBehaviorTree` is a priority selector with two branches. The first branch is a sequence containing "player is inside alert radius" and "chase player". When that condition fails, the selector runs the patrol action. This keeps decisions separate from movement and combat implementation.

`Enemy` is a `CharacterBody2D` with 10 health, gravity, horizontal patrol bounds, a collision body, a contact attack area, and a compact graybox visual with a health bar. Its alert radius is recalculated from the current viewport width as `viewport_width * 2.0 / 3.0`; with the configured 1600-pixel viewport this is approximately 1066.67 pixels.

Two enemies spawn on the ground in the expanded right side of the map. Outside alert range they patrol left and right around their spawn anchors. Inside range they move horizontally toward the player. Leaving range immediately clears the tracked target and returns the tree to patrol.

## Damage

Enemies implement `get_combat_snapshot()` and `apply_damage()` so player projectiles use the existing `CombatResolver` without a second damage system. Each enemy has a distinct team ID. Contact attacks also go through `CombatResolver`, so enemy contact can damage the player or another enemy while self-damage is rejected. Player adds the matching combat snapshot and `apply_damage()` adapter around its existing `take_damage()` behavior.

## Testing

An enemy integration test verifies 10 health, viewport-relative alert radius, patrol, chase, disengage, direct damage, and monster-to-monster contact damage. The main-scene test verifies exactly two enemies and diagnostics. The weapon test verifies the newly supplied MP3 is the compiled pistol fire stream. All existing SceneTree tests remain required.
