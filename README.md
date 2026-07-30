# Gravity Breaker Graybox

根据《横版闯关游戏设计工作文档 v0.6（准星、枪线与冲刺残影稿）》制作的 Godot 4 可玩灰盒原型。

## 运行

要求：Godot 4.7.1，或兼容的 Godot 4.x 版本。

1. 双击 `run_game.bat`。
2. 或在 Godot 中导入本目录的 `project.godot`，运行主场景。

本机验证使用：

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

## v0.6 新增

- 游戏绘制的世界准星替代系统光标。
- 准星包含 Normal、Breakable、Blocked、OutOfRange、Disabled 等不同轮廓，不只依赖颜色区分。
- 角色中心与枪口附近使用稳定瞄准死区，避免零向量和左右朝向抖动。
- 从逻辑枪口到首个真实命中点显示中心预测线与半透明引导区域。
- 枪线、准星状态与实际开火共享同一瞄准快照；枪口被墙遮挡时不生成、也不消耗子弹。
- 枪线在地形或黄色结构处截断，不穿墙显示；普通射速冷却期间仍保持瞄准反馈可读。
- 水平冲刺按 0.045 秒或 35 像素位移双阈值采样角色残影。
- 残影生命周期 0.22 秒，常态最多 6 个、对象池硬上限 8 个。
- 残影纯视觉、无碰撞和伤害；受伤时加速淡出，死亡或复位时立即清空。
- 残影位于角色后方；黄色结构轮廓和红色危险预警位于枪线之上。

## 已实现的其他灰盒功能

- 带加速度、土狼时间和跳跃缓冲的横版移动
- 一次空中二段跳
- 接近最高点或下落时长按 Space，可消耗总计 0.5 秒的轻微滞空
- 纯水平单次空中冲刺
- 墙滑、主动攀爬、Space 短距离缓爬和连续 2 秒强制脱墙
- 鼠标世界坐标瞄准与射线子弹
- 固定清单驱动的 v0.4 枪械库、模板继承和字段/引用校验
- OwnerSnapshot、ShotContext、DamageEvent 和统一伤害结算
- 黄色可破坏墙体与黄色支撑点
- 支撑点被破坏后触发红色坠落物
- 坠落速度分档伤害
- 3 点生命、死亡复位、关卡重置和出口
- 生命、冲刺与攀墙状态 HUD
- 按用户草图构建的单关卡灰盒布局

## 自动验证

在 PowerShell 中运行：

```powershell
$godot = 'C:\Users\Administrator\Desktop\Godot_v4.7.1-stable_mono_win64\Godot_v4.7.1-stable_mono_win64_console.exe'
$tests = @(
    'res://tests/run_tests.gd',
    'res://tests/test_player_contract.gd',
    'res://tests/test_interaction_contract.gd',
    'res://tests/test_main_scene.gd',
    'res://tests/smoke_test.gd',
    'res://tests/test_weapon_architecture.gd',
    'res://tests/test_weapon_gameplay_integration.gd',
    'res://tests/test_movement_revision.gd',
    'res://tests/test_aim_visuals_and_dash_trail.gd',
    'res://tests/test_v06_player_integration.gd'
)
foreach ($test in $tests) {
    & $godot --headless --path . --script $test
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
& $godot --headless --path . --editor --quit
```

## 灰盒限制

- 使用程序绘制色块，没有正式角色动画、音效或外部美术素材。
- 只有一个验证关卡，不包含敌人、成长、存档或多关卡流程。
- 当前只接入 1 把无限弹药基础手枪；其他枪械形态仍属于文档后续范围。
- 准星已预留 Target 与 WeakPoint 形状，但当前关卡没有敌人或弱点目标。
- v0.6 的参数是首轮手感假设；自动测试验证规则和边界，不等同于人工手感测试。
