# Godot 横版闯关灰盒原型 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 构建一个 Godot 4.7.1 可运行的单关卡灰盒原型，完整验证移动、冲刺、限时攀墙、鼠标射击、黄色破坏物和红色坠落伤害。

**Architecture:** 使用混合模块化结构：独立脚本组件处理玩家、子弹、破坏物、坠落物和 HUD；主关卡脚本按用户草图组合节点。可计算规则集中在无状态 `GameplayRules` 中，先通过 Godot 无界面测试，再接入场景。

**Tech Stack:** Godot 4.7.1 Mono 版（仅使用 GDScript 4.x）、Godot 内置 2D 物理、无第三方插件、Windows PC。

## Global Constraints

- 设计分辨率 1600 × 900，拉伸模式 `canvas_items`，物理 60 Hz。
- 输入固定为 A/D/W/S、Space、Left Shift、鼠标、R 和 Esc。
- 角色 3 点生命；墙面上限 2.0 秒；空中冲刺 1 次。
- 只使用程序生成的几何图形和 Godot 默认字体，不依赖外部素材。
- 所有行为参数集中为导出变量或规则常量。
- 每个生产脚本先有失败测试，再实现通过。

---

### Task 1: 项目骨架与纯规则

**Files:**
- Create: `project.godot`
- Create: `scripts/gameplay_rules.gd`
- Create: `tests/test_gameplay_rules.gd`
- Create: `tests/run_tests.gd`

**Interfaces:**
- Produces: `GameplayRules.aim_direction(muzzle, mouse, fallback) -> Vector2`
- Produces: `GameplayRules.wall_grip_expired(elapsed) -> bool`
- Produces: `GameplayRules.falling_damage(speed) -> int`
- Produces: `GameplayRules.can_act(state, action) -> bool`

- [ ] **Step 1: Write the failing rule tests**

```gdscript
extends SceneTree

func _init() -> void:
    var rules = load("res://scripts/gameplay_rules.gd")
    assert(rules.aim_direction(Vector2.ZERO, Vector2.RIGHT * 10.0, Vector2.UP).is_equal_approx(Vector2.RIGHT))
    assert(rules.aim_direction(Vector2.ZERO, Vector2.ZERO, Vector2.UP).is_equal_approx(Vector2.UP))
    assert(not rules.wall_grip_expired(1.99))
    assert(rules.wall_grip_expired(2.0))
    assert(rules.falling_damage(249.0) == 0)
    assert(rules.falling_damage(250.0) == 1)
    assert(rules.falling_damage(521.0) == 2)
    assert(rules.can_act("dash", "shoot"))
    assert(not rules.can_act("hurt", "shoot"))
    quit(0)
```

- [ ] **Step 2: Run test to verify it fails**

Run:

```powershell
Godot_v4.7.1-stable_mono_win64_console.exe --headless --path . --script tests/run_tests.gd
```

Expected: non-zero exit because `scripts/gameplay_rules.gd` does not exist.

- [ ] **Step 3: Implement minimal rules**

Create a `RefCounted` script with the four exact static interfaces and literal thresholds from the design spec.

- [ ] **Step 4: Run test to verify it passes**

Expected: exit 0 and `RULE_TESTS_OK`.

- [ ] **Step 5: Commit**

```bash
git add project.godot scripts/gameplay_rules.gd tests
git commit -m "test: define core gameplay rules"
```

### Task 2: 玩家动作与鼠标射击

**Files:**
- Create: `scripts/player.gd`
- Create: `scripts/projectile.gd`
- Create: `tests/test_player_contract.gd`

**Interfaces:**
- Consumes: `GameplayRules`
- Produces: `Player.take_damage(amount: int, source_position: Vector2) -> void`
- Produces: signals `health_changed(current, maximum)`, `movement_status(dash_ready, grip_ratio)`, `died`
- Produces: projectile contract `setup(direction: Vector2, owner_body: Node) -> void`

- [ ] **Step 1: Write failing contract test**

Load `player.gd`, instantiate it, call `_ready()`, and assert that it has a collision shape, a camera, 3 health, one available dash, and the three signals.

- [ ] **Step 2: Verify RED**

Run the test script headlessly and confirm failure because `player.gd` is absent.

- [ ] **Step 3: Implement player and projectile**

Implement acceleration, jump buffer, coyote time, wall contact, 2-second grip expiry, wall jump, directional dash, mouse aim, fire cooldown, health, death and procedural drawing.

- [ ] **Step 4: Verify GREEN**

Run rule tests and player contract tests; both must exit 0.

- [ ] **Step 5: Commit**

```bash
git add scripts/player.gd scripts/projectile.gd tests/test_player_contract.gd
git commit -m "feat: add player movement and mouse shooting"
```

### Task 3: 可破坏结构与坠落物

**Files:**
- Create: `scripts/breakable.gd`
- Create: `scripts/falling_hazard.gd`
- Create: `tests/test_interaction_contract.gd`

**Interfaces:**
- Produces: `Breakable.configure(size, kind, durability) -> void`
- Produces: `Breakable.apply_damage(amount, hit_point) -> void`
- Produces: signal `broken(kind)`
- Produces: `FallingHazard.configure(size) -> void`
- Produces: `FallingHazard.arm_and_release() -> void`

- [ ] **Step 1: Write failing interaction tests**

Instantiate a wall and support, apply exactly three damage, assert each emits `broken` once, and call `arm_and_release()` twice on a hazard to assert it arms only once.

- [ ] **Step 2: Verify RED**

Expected failure because both production scripts are absent.

- [ ] **Step 3: Implement minimal interactions**

Use programmatic collision shapes and drawing. `WALL` disables collision and queues free; `SUPPORT` emits once and calls its bound hazard. Hazard flashes for 0.45 seconds, unfreezes, stores pre-impact speed and applies tiered damage once per armed impact.

- [ ] **Step 4: Verify GREEN**

Run all headless tests and confirm zero failures.

- [ ] **Step 5: Commit**

```bash
git add scripts/breakable.gd scripts/falling_hazard.gd tests/test_interaction_contract.gd
git commit -m "feat: add destructibles and falling hazards"
```

### Task 4: 草图关卡、HUD 与完成流程

**Files:**
- Create: `scripts/main.gd`
- Create: `scripts/hud.gd`
- Create: `scenes/main.tscn`
- Create: `tests/test_main_scene.gd`

**Interfaces:**
- Consumes: Player, Breakable, FallingHazard
- Produces: main scene at `res://scenes/main.tscn`
- Produces: `Main.reset_level()`, `Main.show_victory()`

- [ ] **Step 1: Write failing scene test**

Load `main.tscn`, instantiate it, wait two frames, and assert groups contain one player, at least two breakables, two hazards, one exit area and one HUD.

- [ ] **Step 2: Verify RED**

Expected failure because the scene does not exist.

- [ ] **Step 3: Implement scene and scripts**

Construct red boundaries, platforms, central wall, right corridor, yellow wall, two yellow supports, two red falling blocks, spawn point and green exit. Add HUD for health, dash, grip and controls. R reloads scene; exit displays victory.

- [ ] **Step 4: Verify GREEN**

Run all test scripts and a 180-frame headless scene smoke test.

- [ ] **Step 5: Commit**

```bash
git add scenes/main.tscn scripts/main.gd scripts/hud.gd tests/test_main_scene.gd
git commit -m "feat: build playable graybox level"
```

### Task 5: 自动验证、说明与可运行交付

**Files:**
- Create: `README.md`
- Create: `run_game.bat`
- Create: `tests/smoke_test.gd`
- Modify: `project.godot`

**Interfaces:**
- Produces: one-command startup via `run_game.bat`
- Produces: one-command validation via Godot console executable

- [ ] **Step 1: Write failing smoke test**

Load the project main scene, run 180 frames, verify the player remains valid, manually release the first hazard, verify it becomes dynamic, and exit 0.

- [ ] **Step 2: Verify RED**

Temporarily target a missing group or release method and observe the expected assertion failure.

- [ ] **Step 3: Complete project metadata and documentation**

Document controls, Godot version, launch steps, mechanic coverage, known graybox limitations and verification command. Configure application name, main scene, display stretch and input actions.

- [ ] **Step 4: Final verification**

Run:

```powershell
Godot_v4.7.1-stable_mono_win64_console.exe --headless --path . --script tests/run_tests.gd
Godot_v4.7.1-stable_mono_win64_console.exe --headless --path . --editor --quit
Godot_v4.7.1-stable_mono_win64_console.exe --headless --path . --path . --quit-after 180
```

Expected: all exit 0, no parser errors, no invalid node access, and all test markers printed.

- [ ] **Step 5: Commit**

```bash
git add README.md run_game.bat project.godot tests/smoke_test.gd
git commit -m "docs: add launch and verification workflow"
```

