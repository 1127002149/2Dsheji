# Gravity Breaker Graybox

根据《横版闯关游戏设计工作文档 v0.6（准星、枪线与冲刺残影稿）》及后续修改意见制作的 Godot 4 可玩灰盒原型。当前原型版本为 v0.8。

## 运行

要求：Godot 4.7.1，或兼容的 Godot 4.x 版本。

1. 双击 `run_game.bat`。
2. 或在 Godot 中导入本目录的 `project.godot`，运行主场景。

本机验证使用：

`C:\Users\Administrator\Desktop\Godot_v4.7.1-stable_mono_win64`

## 操作

- A / D：左右移动
- A / D 朝墙方向：持续拉墙；松开朝墙方向键立即脱手
- S：空中快速下落
- Space：跳跃 / 二段跳；空中长按可轻微滞空最多 0.5 秒；拉墙时点按可反复催动墙面跳跃
- Left Shift：仅水平方向冲刺
- E：拾取或使用附近可交互物品
- B：打开 / 关闭 8×8、共 64 格背包
- 鼠标滚轮：在携带的 3 把武器间循环切换
- 鼠标：360° 瞄准
- 鼠标左键：射击
- R：重置关卡
- Esc：退出

## v0.8 新增

- 枪线起点和实际射击起点统一移动到角色正中心，并增加清晰的中心起点标记。
- 地图起始区域新增“能源核心”可拾取物，进入交互范围后显示 E 键提示。
- E 键执行附近物品交互；拾取成功后物品从地图移除并进入第一个空背包格。
- B 键打开或关闭背包；打开背包期间角色移动、射击和冲刺输入被锁定。
- 背包固定为 8×8、共 64 格；每格显示编号，物品格同时显示文字缩写、数量和颜色边框。
- 背包已满时拒绝新物品，不覆盖已有内容。

## v0.7 保留功能

- 预瞄最大距离由 900 缩短为 450 像素，各武器还可使用更短的独立预瞄距离。
- 武器库扩充为文档定义的完整 16 把武器；原型默认携带裂轨手枪、巡线步枪、破城霰弹枪。
- 右下角新增三槽武器 UI，显示当前武器、上一槽、下一槽、弹药/能量、切换阶段和禁用原因。
- 武器切换期间禁止开火；滚轮切换支持 3 槽循环，重武器使用更长切换时间。
- 命中扫描与实体弹丸使用统一伤害流程；重力弹丸产生抛物线，可破坏结构应用独立结构伤害倍率。
- 取消旧攀爬和 2 秒强制脱墙，改为无时限“拉墙”：必须持续按住朝墙方向键。
- 接触可交互墙面时不会瞬间清空动势，而是平滑衰减；墙面接触重置二段跳，可连续点按 Space 攀上高墙。
- 每次墙面跳跃重新获得 0.5 秒滞空；滞空结束后只要仍按住墙侧方向，就会回到拉墙。

## v0.6 保留功能

- 游戏绘制的世界准星替代系统光标。
- 准星包含 Normal、Breakable、Blocked、OutOfRange、Disabled 等不同轮廓，不只依赖颜色区分。
- 角色中心与枪口附近使用稳定瞄准死区，避免零向量和左右朝向抖动。
- 从角色中心到首个真实命中点显示预测线与半透明引导区域。
- 枪线、准星状态与实际开火共享同一瞄准快照；起点紧邻墙体时不生成、也不消耗子弹。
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
- 无时限拉墙、墙面重置二段跳和高墙连续墙面跳跃
- 鼠标世界坐标瞄准与射线子弹
- 固定清单驱动的 v0.7（16 把）枪械库、模板继承和字段/引用校验
- OwnerSnapshot、ShotContext、DamageEvent 和统一伤害结算
- 黄色可破坏墙体与黄色支撑点
- 支撑点被破坏后触发红色坠落物
- 坠落速度分档伤害
- 3 点生命、死亡复位、关卡重置和出口
- 生命、冲刺、拉墙状态与三槽武器 HUD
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
    'res://tests/test_weapon_roster_and_hud.gd'
    'res://tests/test_inventory_and_interaction.gd'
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
- 16 把武器均已完成数据注册和基础弹道/资源运行时；当前关卡默认直接携带其中 3 把，尚未制作拾取、军械库和关卡内配装流程。
- 背包已完成 64 格收纳与显示框架；当前只有一个测试物品，尚未制作物品使用、丢弃、堆叠、拖放和分类筛选。
- 准星已预留 Target 与 WeakPoint 形状，但当前关卡没有敌人或弱点目标。
- v0.8 的参数是灰盒手感假设；自动测试、渲染截图和启动验证不等同于人工手感测试。
