# Enemy Vision and Fire Rate Design

## Goal

Make enemies detect the player at half their previous alert distance, require an unobstructed physical line of sight before chasing or firing, and reduce enemy pistol fire frequency by 80 percent without changing the player's pistol.

## Design

- Alert radius becomes one third of viewport width, half of the previous two-thirds value.
- `can_detect_player()` requires both distance and a physics ray hit on the player. Terrain and breakables on collision layer 2 block vision.
- `_try_fire_pistol()` repeats the line-of-sight check immediately before consuming weapon cooldown and spawning a projectile.
- The enemy configures `WeaponRuntime` with a private copy whose shot interval is five times the shared pistol interval: `0.25 / 0.2 = 1.25` seconds.
- Projectile damage, pistol sound, player pistol RPM, patrol, and contact damage remain unchanged.

## Verification

Use a real `StaticBody2D` blocker in the enemy integration test. Assert the reduced radii, no chase or shot through the blocker, normal chase after removal, and an exact 1.25-second enemy shot interval.
