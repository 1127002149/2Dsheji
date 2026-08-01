# Gravity Breaker v0.13 Test Revision Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the v0.13 testing revision with finite wall climbing, infinite reserve ammo, map-wide weapon reach, firing sounds, a double-width map, and three target dummies.

**Architecture:** Keep the existing Godot 4 programmatic graybox architecture. Extend focused modules in place: movement logic stays in `Player`, weapon metadata validation stays in `WeaponLibrary`, weapon audio playback stays in `Player`, and map/targets stay in `GrayboxMain`.

**Tech Stack:** Godot 4.7.1 GDScript, JSON weapon library records, generated WAV assets, existing headless SceneTree tests.

## Global Constraints

- Preserve the current three-slot player loadout: pistol, rifle, sniper.
- Keep magazine size and reload behavior; only reserve ammunition becomes infinite for testing.
- Use self-contained local audio assets.
- Expand world width to exactly `3200` and keep height at `900`.
- Add exactly three target dummies with sizes large, medium, and small.

---

### Task 1: Movement Cooldown

**Files:**
- Modify: `scripts/player.gd`
- Modify: `tests/test_movement_revision.gd`

**Interfaces:**
- Produces: `wall_jump_rearm_cooldown: float`, `wall_jump_rearm_timer: float`
- Produces: `max_wall_climb_jumps: int`, `wall_climb_jumps_remaining: int`
- Produces: `apply_wall_pull(delta: float, wall_side: int, holding_toward_wall: bool, jump_pressed: bool, jump_held: bool) -> bool` that refreshes `air_jumps_available` only while cooldown and airborne wall-climb budget allow it.

- [ ] Add a failing test that performs two wall-assisted jumps, waits out the cooldown, and verifies a third jump is rejected.
- [ ] Run `Godot_v4.7.1-stable_mono_win64_console.exe --headless --path . --script res://tests/test_movement_revision.gd` and confirm the new test fails before implementation.
- [ ] Add `wall_jump_rearm_cooldown = 0.45`, `max_wall_climb_jumps = 2`, and their runtime state in `Player`.
- [ ] Tick the timer in `_physics_process` and `apply_wall_pull`, consume one wall-climb jump after each successful wall-assisted jump, and reset the budget only on landing.
- [ ] Do not refresh air jumps when either the cooldown is active or the wall-climb budget is exhausted.
- [ ] Re-run the movement test and confirm it passes.

### Task 2: Weapon Range, Ammo, and Sound Metadata

**Files:**
- Modify: `scripts/weapon_library.gd`
- Modify: `scripts/player.gd`
- Modify: `weapon-library/templates/weapon_base.json`
- Modify: `weapon-library/weapons/*.json`
- Modify: `tests/test_weapon_roster_and_hud.gd`

**Interfaces:**
- Produces: `WeaponLibrary.MAX_GUIDE_RANGE = 3400.0`
- Produces: optional weapon field `fire_sound: String`
- Consumes: `reserve_ammo = -1` as existing infinite reserve convention.

- [ ] Add failing tests that all weapons have `reserve_ammo == -1`, `guide_range >= 3300.0`, and pistol/rifle/sniper have existing `fire_sound` paths.
- [ ] Run the weapon roster test and confirm it fails before implementation.
- [ ] Add `fire_sound` to weapon template and weapon allowed field lists.
- [ ] Relax guide range validation to `1..3400`.
- [ ] Set base and weapon guide ranges to `3400.0`.
- [ ] Set all weapon `reserve_ammo` values to `-1`.
- [ ] Add pistol/rifle/sniper `fire_sound` fields.
- [ ] Re-run the weapon roster test and confirm it passes.

### Task 3: Weapon Fire Audio Playback

**Files:**
- Create: `assets/audio/sfx_pistol_fire.wav`
- Create: `assets/audio/sfx_rifle_fire.wav`
- Create: `assets/audio/sfx_sniper_fire.wav`
- Modify: `scripts/player.gd`
- Modify: `tests/test_weapon_roster_and_hud.gd`

**Interfaces:**
- Produces: Player child node `WeaponAudio: AudioStreamPlayer`
- Produces: `_play_weapon_sound(weapon_definition: Dictionary) -> void`

- [ ] Generate three short WAV files with distinct pistol, rifle, and sniper firing shapes.
- [ ] Add a failing test that a new player has a `WeaponAudio` child.
- [ ] Run the weapon roster test and confirm it fails before implementation.
- [ ] Add `AudioStreamPlayer` creation in player setup.
- [ ] Load and play `fire_sound` after a successful shot context.
- [ ] Re-run the weapon roster test and confirm it passes.

### Task 4: Double-Width Map and Target Dummies

**Files:**
- Create: `scripts/target_dummy.gd`
- Modify: `scripts/main.gd`
- Modify: `tests/test_main_scene.gd`

**Interfaces:**
- Produces: constants `WORLD_WIDTH = 3200.0`, `WORLD_HEIGHT = 900.0`
- Produces: `TargetDummy.configure(new_size: Vector2, new_label: String, new_health: int) -> void`
- Produces: target dummy group `target_dummy`

- [ ] Add failing main-scene tests for three target dummies and the expanded right boundary near x=3200.
- [ ] Run the main scene test and confirm it fails before implementation.
- [ ] Add `TargetDummy` script with collision, combat snapshot, damage handling, and simple drawing.
- [ ] Update terrain, camera limits, background, grid, exit, and right-side platforms for width `3200`.
- [ ] Add three target dummies in the right-side extension with large, medium, and small sizes.
- [ ] Re-run the main scene test and confirm it passes.

### Task 5: Full Verification

**Files:**
- Test existing `tests/*.gd`

**Interfaces:**
- Consumes: all previous tasks.
- Produces: verified local source tree and clear runtime limitation report if Mono/.NET blocks Godot execution.

- [ ] Run the existing Godot test scripts listed in `README.md`.
- [ ] Run a headless editor import check if the local Godot Mono runtime can start.
- [ ] If Godot cannot start because .NET 8 is missing, run static source checks for expected files, JSON validity, and required strings, then report the runtime blocker.
