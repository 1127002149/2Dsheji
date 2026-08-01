# Weapon Audio Integration Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace prototype firing audio with the six downloaded Pixabay MP3 files and play one weapon-specific reload sound whenever a magazine reload begins.

**Architecture:** Weapon definitions declare both `fire_sound` and `reload_sound`. `WeaponLoadout` records a monotonic reload event and the weapon that caused it; `Player` consumes that event during the weapon tick and plays it through a dedicated audio node so reload audio does not interrupt firing audio.

**Tech Stack:** Godot 4.7, GDScript, JSON weapon definitions, MP3 assets, headless SceneTree tests.

## Global Constraints

- Preserve all existing gameplay changes and unrelated dirty-worktree files.
- Use stable `res://assets/audio/sfx_<weapon>_<event>.mp3` resource paths.
- Keep firing and reload playback on separate `AudioStreamPlayer` nodes.
- Start reload audio once per Ready-to-Reload transition, including infinite reserve ammunition.

---

### Task 1: Normalize and document audio assets

**Files:**
- Rename: `assets/audio/freesound_community-single-pistol-gunshot-3-101923.mp3` to `assets/audio/sfx_pistol_fire.mp3`
- Rename: `assets/audio/freesound_community-rifle-gunshot-99749.mp3` to `assets/audio/sfx_rifle_fire.mp3`
- Rename: `assets/audio/freesound_community-single-gunshot-81062.mp3` to `assets/audio/sfx_sniper_fire.mp3`
- Rename: `assets/audio/freesound_community-1911-reload-6248.mp3` to `assets/audio/sfx_pistol_reload.mp3`
- Rename: `assets/audio/squarebun-m4a1-reload-sound-316890.mp3` to `assets/audio/sfx_rifle_reload.mp3`
- Rename: `assets/audio/dragon-studio-gun-reload-511309.mp3` to `assets/audio/sfx_sniper_reload.mp3`
- Create: `assets/audio/PIXABAY_SOURCES.md`

- [ ] **Step 1:** Verify all six source files exist, all six destination paths are unused, and every resolved path stays inside `assets/audio`.
- [ ] **Step 2:** Rename the six files with literal filesystem paths.
- [ ] **Step 3:** Record each Pixabay source page and the Pixabay Content License summary in `PIXABAY_SOURCES.md`.
- [ ] **Step 4:** Run Godot editor import and verify all six `.mp3.import` files are generated without import errors.

### Task 2: Define firing and reload audio contracts

**Files:**
- Modify: `tests/test_weapon_roster_and_hud.gd`
- Modify: `scripts/weapon_library.gd`
- Modify: `weapon-library/templates/weapon_base.json`
- Modify: `weapon-library/weapons/wpn_pistol_01.json`
- Modify: `weapon-library/weapons/wpn_rifle_01.json`
- Modify: `weapon-library/weapons/wpn_sniper_01.json`

**Interfaces:**
- Produces: optional `fire_sound: String` and `reload_sound: String` fields on compiled weapon definitions.

- [ ] **Step 1:** Add failing assertions that the three equipped weapons declare existing MP3 fire and reload resources.
- [ ] **Step 2:** Run `test_weapon_roster_and_hud.gd` and confirm it fails because `reload_sound` and `ReloadAudio` are absent.
- [ ] **Step 3:** Add `reload_sound` to the template and weapon field allowlists, and point pistol, rifle, and sniper JSON records at their normalized MP3 files.
- [ ] **Step 4:** Run the focused test and confirm the resource contract passes while runtime reload playback remains red.

### Task 3: Play one reload sound per reload start

**Files:**
- Modify: `tests/test_weapon_roster_and_hud.gd`
- Modify: `scripts/weapon_loadout.gd`
- Modify: `scripts/player.gd`

**Interfaces:**
- Produces: `WeaponLoadout.reload_sequence: int` and `WeaponLoadout.last_reload_weapon_id: String`.
- Consumes: `reload_sound` from the weapon definition compiled by Task 2.

- [ ] **Step 1:** Add a failing runtime test that empties the pistol magazine, starts reload, ticks the player, and expects `ReloadAudio` to contain the pistol reload stream.
- [ ] **Step 2:** Run the focused test and confirm the reload event is not yet consumed.
- [ ] **Step 3:** Increment `reload_sequence` only when `_start_reload_if_needed()` transitions a slot into `Reloading`, and record that slot's weapon ID.
- [ ] **Step 4:** Create `ReloadAudio`, consume new reload events during `tick_weapon_system()`, and generalize audio loading to play either definition field on the requested audio node.
- [ ] **Step 5:** Run the focused test and confirm it passes.

### Task 4: Verify and refresh the preview

**Files:**
- Inspect: all changed source, test, JSON, and audio paths.

- [ ] **Step 1:** Run all Godot SceneTree test scripts and confirm every script exits successfully.
- [ ] **Step 2:** Run a headless project parse/import check and inspect output for script or resource errors.
- [ ] **Step 3:** Review `git diff --check`, `git status --short`, and the scoped diff to ensure no unrelated edits were reverted.
- [ ] **Step 4:** Restart the local Godot game preview and verify the debug window remains running.
