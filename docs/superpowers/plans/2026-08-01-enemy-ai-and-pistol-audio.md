# Enemy AI and Pistol Audio Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Rebind the pistol fire sound and add two behavior-tree enemies with patrol, alert chase, disengage, 10 health, and enemy friendly fire.

**Architecture:** Keep AI decisions in `EnemyBehaviorTree`, movement and combat in `Enemy`, and instance placement in `GrayboxMain`. Reuse `CombatResolver` for player-to-enemy and enemy-to-enemy damage.

**Tech Stack:** Godot 4.7.1, GDScript, JSON weapon definitions, imported MP3 audio, SceneTree integration tests.

## Global Constraints

- Spawn exactly two enemies.
- Alert radius equals two thirds of the current viewport width.
- Enemy maximum and starting health equal 10.
- Leaving alert range returns immediately to patrol.
- Enemy contact damage must be capable of damaging another enemy.
- Preserve all existing map, target dummy, movement, and weapon behavior.

---

### Task 1: Pistol Audio Rebinding

**Files:**
- Modify: `tests/test_weapon_roster_and_hud.gd`
- Modify: `weapon-library/weapons/wpn_pistol_01.json`

**Interfaces:**
- Produces: compiled pistol `fire_sound = "res://assets/audio/手枪开火.mp3"`.

- [ ] **Step 1: Write the failing test.** Assert the compiled pistol fire resource path is exactly `res://assets/audio/手枪开火.mp3` and loads as `AudioStream`.
- [ ] **Step 2: Run the focused weapon test.** Run Godot with `--script res://tests/test_weapon_roster_and_hud.gd`; expect the old cleaned-WAV path assertion to fail.
- [ ] **Step 3: Bind the supplied MP3.** Set the pistol JSON `fire_sound` to `res://assets/audio/手枪开火.mp3` and remove the obsolete duration assertion.
- [ ] **Step 4: Reimport and verify.** Run headless editor import, then the focused weapon test; expect `WEAPON_ROSTER_AND_HUD_OK`.

### Task 2: Enemy Behavior and Combat

**Files:**
- Create: `tests/test_enemy_behavior_tree.gd`
- Create: `scripts/enemy_behavior_tree.gd`
- Create: `scripts/enemy.gd`
- Modify: `scripts/player.gd`

**Interfaces:**
- Produces: `EnemyBehaviorTree.configure(enemy)` and `tick(delta) -> int`.
- Produces: `Enemy.get_alert_radius() -> float`, `can_detect_player() -> bool`, `perform_chase(delta) -> int`, `perform_patrol(delta) -> int`, `attack_target(target) -> bool`, `get_combat_snapshot() -> Dictionary`, and `apply_damage(amount, hit_point)`.
- Produces: Player `get_combat_snapshot()` and `apply_damage(amount, hit_point)`.

- [ ] **Step 1: Write the failing enemy test.** Instantiate real enemy and player bodies; assert 10 health, a `1600 * 2 / 3` alert radius, patrol outside range, chase inside range, patrol after leaving, damage acceptance, and enemy-to-enemy attack damage.
- [ ] **Step 2: Run the focused enemy test.** Expect failure because enemy scripts do not exist.
- [ ] **Step 3: Implement the priority selector.** The behavior tree returns chase when `can_detect_player()` succeeds and otherwise returns patrol.
- [ ] **Step 4: Implement Enemy.** Add collision, gravity movement, patrol bounds, alert lookup, behavior labels, 10 health, contact attack area, distinct team IDs, resolver-based attacks, and damageable snapshots.
- [ ] **Step 5: Add player damage adapters.** Return a player combat snapshot and forward `apply_damage()` to existing `take_damage()`.
- [ ] **Step 6: Run the focused enemy test.** Expect `ENEMY_BEHAVIOR_TREE_OK`.

### Task 3: Main Scene Integration

**Files:**
- Modify: `tests/test_main_scene.gd`
- Modify: `scripts/main.gd`

**Interfaces:**
- Produces: exactly two nodes in group `enemy` and `get_prototype_status().enemies = 2`.

- [ ] **Step 1: Add failing scene assertions.** Require exactly two enemy nodes, 10 maximum health on each, and diagnostics count 2.
- [ ] **Step 2: Run the main-scene test.** Expect failure with zero enemies.
- [ ] **Step 3: Spawn two enemies.** Preload `enemy.gd`, build enemies after the player, and place them at ground-level patrol anchors in the expanded map.
- [ ] **Step 4: Expose diagnostics.** Add the enemy group count to `get_prototype_status()`.
- [ ] **Step 5: Run the main-scene test.** Expect `MAIN_SCENE_CONTRACT_OK`.

### Task 4: Verification and Preview

**Files:**
- Inspect: all changed scripts, tests, JSON, and imported resource paths.

- [ ] **Step 1: Run all SceneTree tests.** Require every `tests/*.gd` script to print its `_OK` marker.
- [ ] **Step 2: Parse the main project.** Run Godot headless with `--quit-after 3` and require exit code 0.
- [ ] **Step 3: Check the worktree.** Run `git diff --check` and review the scoped diff without reverting unrelated changes.
- [ ] **Step 4: Restart preview.** Stop only the current project Godot process, launch the new build, and verify the debug window remains responsive.
