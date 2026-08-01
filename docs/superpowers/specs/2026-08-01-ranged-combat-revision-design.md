# Ranged Combat Revision Design

## Goal

Make bullets faster and visually linear, reduce pistol camera shake, let enemies fire the shared pistol, and rebalance combat damage for the current 10-health enemy and 3-health player model.

## Weapon Tuning

Pistol, rifle, and sniper projectile speeds become 6800, 7600, and 10500 pixels per second. Their lifetimes become 0.30, 0.27, and 0.20 seconds so each still covers the expanded-map diagonal after the existing projectile lifetime multiplier. Base damage becomes 2, 1, and 6 respectively: pistol kills a 10-health enemy in five hits, rifle in ten hits, and sniper in two hits.

Projectile rendering changes from a round bullet with a trail to a stable short line tracer. Collision and motion remain physical ray-stepped projectiles, so only the visual representation changes.

## Feedback

Weapon data gains `camera_shake_multiplier`. The shared template defaults to 1.0 and the pistol uses 0.45. `WeaponFeedback` applies the multiplier after deriving its kinetic profile, reducing only pistol shake without weakening rifle or sniper feedback.

## Enemy Pistol

Each enemy loads `wpn_pistol_01` through `WeaponLibrary` and owns a `WeaponRuntime`, `AudioStreamPlayer`, and projectile source. During its chase behavior it continues moving toward the player and attempts to fire on the pistol cooldown. Enemy owner snapshots use the enemy's unique team ID and a 0.5 power multiplier, producing one point of pistol damage against the player. The projectile excludes only its source enemy, so another enemy can intercept and receive damage.

## Testing

Tests verify exact speed and damage values, line-tracer metrics, reduced pistol shake, real resolver damage, enemy-generated pistol ShotContext, enemy projectile ownership/team, and the newly bound pistol audio stream. All existing SceneTree tests remain mandatory.
