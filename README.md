# Gravity Breaker Graybox

依据《横版闯关游戏设计工作文档 v0.4（枪械库架构与统一结算钩子增补稿）》制作的 Godot 4 可玩灰盒原型。

## 运行

要求：Godot 4.7.1 或兼容的 Godot 4.x 版本。

最简单的方式：

1. 双击 `run_game.bat`。
2. 或在 Godot 中导入本目录的 `project.godot`，运行主场景。

本机 Godot 位于：

`C:\Users\Administrator\Desktop\Godot_v4.7.1-stable_mono_win64`

## 操作

- A / D：左右移动
- W：贴墙时向上攀爬
- S：空中快速下落
- Space：跳跃 / 二段跳；空中长按可轻微滞空最多 0.5 秒；贴墙长按可短距离缓慢上爬
- Left Shift：仅水平方向冲刺
- 鼠标：360° 瞄准
- 鼠标左键：射击
- R：重置关卡
- Esc：退出

## 已实现

- 带加速度、土狼时间和跳跃缓冲的横版移动
- 一次空中二段跳
- 接近最高点或下落时长按 Space，可消耗总计 0.5 秒的轻微滞空
- 单次空中冲刺
- 纯水平冲刺，不响应向上或向下输入
- 墙滑、主动攀爬、Space 短距离缓爬和连续 2 秒强制脱墙
- 鼠标世界坐标瞄准与射线子弹
- 固定清单驱动的 v0.4 枪械库、模板继承和严格字段/引用校验
- 不可变 OwnerSnapshot / ShotContext / DamageEvent
- 统一射击间隔、护甲与最终伤害结算器
- 钩子阶段顺序、同事件幂等和最大深度保护
- 静态枪械定义与冷却、射击序列等运行时状态分离
- 黄色可破坏墙体
- 黄色支撑点触发红色坠落物
- 坠落速度分档伤害
- 3 点生命、死亡复位、关卡重置和出口
- 生命、冲刺与攀墙状态 HUD
- 按用户草图构建的单关卡灰盒布局

## 自动验证

在 PowerShell 中运行：

```powershell
$godot = 'C:\Users\Administrator\Desktop\Godot_v4.7.1-stable_mono_win64\Godot_v4.7.1-stable_mono_win64_console.exe'
& $godot --headless --path . --script res://tests/run_tests.gd
& $godot --headless --path . --script res://tests/test_player_contract.gd
& $godot --headless --path . --script res://tests/test_interaction_contract.gd
& $godot --headless --path . --script res://tests/test_main_scene.gd
& $godot --headless --path . --script res://tests/smoke_test.gd
& $godot --headless --path . --script res://tests/test_weapon_architecture.gd
& $godot --headless --path . --script res://tests/test_weapon_gameplay_integration.gd
& $godot --headless --path . --script res://tests/test_movement_revision.gd
& $godot --headless --path . --editor --quit
```

## 灰盒限制

- 使用程序绘制的色块，没有正式角色动画、音效或外部美术素材。
- 只有一个验证关卡，不包含敌人、成长、存档或多关卡流程。
- v0.4 本轮只注册并接入 1 把无限弹药基础手枪；霰弹、束流、爆炸等行为模板保留为后续扩展方向，不虚构未验证内容。
- 参数是首轮手感假设，应在实际游玩后调整。

