# Enemy Vision and Fire Rate Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add occlusion-aware enemy detection, halve alert distance, and reduce enemy pistol frequency by 80 percent.

**Architecture:** Keep the existing behavior tree and shared weapon pipeline. Add physical visibility as part of detection and before firing, while giving only the enemy runtime a five-times-longer shot interval.

**Tech Stack:** Godot 4.7, GDScript, PhysicsRayQueryParameters2D, existing WeaponRuntime and integration tests.

## Global Constraints

- Alert radius is viewport width divided by three.
- Collision layer 2 blocks enemy sight.
- Enemy fire interval is exactly 1.25 seconds; player pistol data remains unchanged.

---

### Task 1: Lock Behavior With Tests

**Files:**
- Modify: `tests/test_enemy_behavior_tree.gd`

- [ ] Assert 1600px and 900px viewports produce 533.33px and 300px alert radii.
- [ ] Add a real layer-2 static blocker and assert patrol plus zero shots while blocked.
- [ ] Remove the blocker and assert chase plus a real pistol shot.
- [ ] Assert the enemy runtime uses a 1.25-second shot interval.
- [ ] Run the focused test and verify these assertions fail before implementation.

### Task 2: Implement Detection and Fire Rate

**Files:**
- Modify: `scripts/enemy.gd`
- Modify: `scripts/enemy_behavior_tree.gd`

- [ ] Return viewport width divided by three from `get_alert_radius()`.
- [ ] Add `_has_line_of_sight_to(target: CollisionObject2D) -> bool` using a layer 1 and 2 physics ray that excludes the enemy.
- [ ] Require that visibility from `can_detect_player()` and `_try_fire_pistol()`.
- [ ] Configure the enemy `WeaponRuntime` from a private definition copy with `shot_interval = 1.25`.
- [ ] Run the focused test and verify it passes.

### Task 3: Regression and Preview

**Files:**
- Test: `tests/*.gd`

- [ ] Run all Godot test scripts and confirm no assertion failures.
- [ ] Run the main scene headlessly to catch startup errors.
- [ ] Restart the visible Gravity Breaker preview with the final code.
