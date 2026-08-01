# Ranged Combat Revision Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Deliver faster line-tracer bullets, lower pistol shake, enemy pistol fire, and balanced weapon damage.

**Architecture:** Keep projectile motion in `Projectile`, feedback in `WeaponFeedback`, weapon values in JSON, and enemy decisions in the existing behavior tree. Enemies reuse `WeaponLibrary`, `WeaponRuntime`, and `Projectile` instead of introducing a second weapon system.

**Tech Stack:** Godot 4.7.1, GDScript, JSON weapon data, SceneTree tests.

## Global Constraints

- Pistol/rifle/sniper speeds are 6800/7600/10500.
- Pistol/rifle/sniper damage is 2/1/6.
- Pistol camera shake multiplier is 0.45.
- Enemy pistol shots resolve to one damage against the player.
- Projectile visuals are line tracers while physical collision remains unchanged.

---

### Task 1: Projectile Speed, Shape, and Damage

**Files:**
- Modify: `tests/test_weapon_physics_feedback_revision.gd`
- Modify: `tests/test_projectile_and_dash_visual_revision.gd`
- Modify: `scripts/projectile.gd`
- Modify: `weapon-library/weapons/wpn_pistol_01.json`
- Modify: `weapon-library/weapons/wpn_rifle_01.json`
- Modify: `weapon-library/weapons/wpn_sniper_01.json`

- [ ] Add failing assertions for speed 6800/7600/10500, damage 2/1/6, and line-tracer metrics.
- [ ] Run both focused tests and confirm old values and round metrics fail.
- [ ] Update JSON speed, lifetime, and damage values.
- [ ] Replace round projectile metrics/drawing with fixed line length and width.
- [ ] Run focused tests and confirm both pass.

### Task 2: Pistol Camera Shake

**Files:**
- Modify: `tests/test_weapon_physics_feedback_revision.gd`
- Modify: `scripts/weapon_feedback.gd`
- Modify: `scripts/weapon_library.gd`
- Modify: `weapon-library/templates/weapon_base.json`
- Modify: `weapon-library/weapons/wpn_pistol_01.json`

- [ ] Add a failing assertion that pistol amplitude is below 1.2 and lower than rifle/sniper.
- [ ] Run the feedback test and confirm the old profile fails.
- [ ] Add `camera_shake_multiplier` to weapon schema fields and template data.
- [ ] Apply the multiplier in `shake_profile_for()` and set pistol to 0.45.
- [ ] Run the focused feedback test and confirm it passes.

### Task 3: Enemy Pistol Runtime

**Files:**
- Modify: `tests/test_enemy_behavior_tree.gd`
- Modify: `scripts/enemy.gd`

- [ ] Add a failing test that chase behavior creates one `wpn_pistol_01` projectile with the enemy team owner snapshot and loads pistol audio.
- [ ] Run the enemy test and confirm no projectile is created.
- [ ] Configure shared weapon library/runtime/audio in enemy setup.
- [ ] Tick the runtime and fire toward the tracked player from chase behavior.
- [ ] Use an enemy owner snapshot with power 0.5 and the existing projectile script.
- [ ] Run the focused enemy test and confirm it passes.

### Task 4: Full Verification

**Files:**
- Inspect: all changed scripts, tests, JSON, and imported resources.

- [ ] Run every `tests/*.gd` SceneTree script and require all `_OK` markers.
- [ ] Run the main scene for 120 headless frames and require exit code 0.
- [ ] Run `git diff --check` and review scoped changes.
- [ ] Restart the final Godot preview and verify the window remains responsive.
