# Gravity Breaker v0.13 Test Revision Design

## Goal

Update the playable Godot graybox for testing: stop repeated wall climbing, make reserve ammunition unlimited, extend weapon reach across the expanded map, add weapon firing sounds, double the map width to the right, and add large, medium, and small target dummies.

## Scope

- Keep the current programmatic scene construction pattern in `scripts/main.gd`.
- Keep the current three-slot player loadout: pistol, rifle, sniper.
- Treat this as a testing build, not a balance-complete release.
- Use generated local audio assets so the project has self-contained firing sounds.

## Gameplay Design

Wall contact still allows the player to cling by holding toward an interactable wall. Each airtime has a budget of two wall-assisted jumps, with a `0.45` second cooldown between them. The budget only resets on landing; once exhausted, continued contact can only slide down the wall and cannot re-arm another jump. This limits each wall climb to a short section and prevents waiting on the same wall from producing unlimited height.

Magazine behavior remains intact, but all magazine weapons use infinite reserve ammo for testing. The HUD should continue to show finite magazine contents and an infinite reserve marker.

Weapon guide range validation and player aim range expand to cover the 3200 by 900 map diagonal. Pistol, rifle, and sniper projectiles should be able to reach from one map corner to the opposite map corner when unobstructed.

## Audio Design

Add three generated WAV assets:

- `assets/audio/sfx_pistol_fire.wav`
- `assets/audio/sfx_rifle_fire.wav`
- `assets/audio/sfx_sniper_fire.wav`

Weapon JSON records for pistol, rifle, and sniper reference those paths through a new `fire_sound` field. The player owns an `AudioStreamPlayer` and plays the active weapon sound after a shot context is successfully created.

## Map Design

The world width changes from `1600` to `3200`, while height remains `900`. Camera limits, background fill, grid drawing, bounds, floor, ceiling, right wall, exit, and right-side test platforms move or expand to match the new width.

Three target dummies live in the right-side extension. They are large, medium, and small, with collision and visual sizes that make accuracy testing obvious. They are damageable and belong to a `target_dummy` group so tests and later systems can identify them.

## Testing

Add or update Godot script tests for:

- Wall jump cooldown prevents immediate repeats, and the two-jump airborne budget blocks a third wall-assisted jump even after waiting out the cooldown.
- Weapon library allows expanded range and infinite reserve ammo.
- Pistol, rifle, and sniper expose firing sound paths that exist.
- Main scene has doubled width markers, one exit, and three target dummies with large, medium, and small sizes.

Headless Godot verification remains the primary check. If the local Mono runtime cannot start because .NET 8 is missing, run static checks and report that runtime blocker explicitly.
