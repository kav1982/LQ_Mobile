# 职业特效预览场景工具 — 开发需求

状态：需求已确认，**未开始编码**（新会话需先复述理解，得到「可以开始」后再动文件）  
日期：2026-11-30  
Unity 工程：`LQMobile_Unity/LQ_Mobile`（Unity 2022.3.62f3，URP）

---

## 1. 背景

职业技能特效已全量提取（6 职业 × 15 天赋 + `0_common` hit/buff）：

- 合并 catalog：`Assets/FX/_import_pack/catalog_class.json`，4459 个包（Class 4323 + Common 136），0 失败。
- 导入菜单：`MMN / FX / 2. Import Class FX / {0 Common, 1 Warrior … 6 Bard, All (slow)}`（`Assets/FX/Editor/FXImporter.cs` 的 `ImportClassBatch`）。
- 导入后 prefab 位于原始路径 `Assets/FX/1_effect/character/class/<职业>/<天赋>/*.prefab` 和 `Assets/FX/1_effect/character/0_common/{hit,buff}/`。

各批包数：

| 批次 | 包数 |
|---|---:|
| 0 Common | 136 |
| 1 Warrior | 714 |
| 2 Rogue | 462 |
| 3 Archer | 512 |
| 4 Mage | 993 |
| 5 Healer | 1045 |
| 6 Bard | 597 |

其中 1335 个是 `_lod1` / `_lod2` 变体。

2026-11-30 磁盘现状：新批次**尚未导入**，只有 9 月旧导入的 `4_mage` 407 个 prefab 和 `0_common` 135 个。工具开发与验证前需要先在 Unity 里跑导入菜单。

现有预览手段的不足：

- `MMN/FX/2c. Build Fire Mage Preview Scene`：只放 15 个写死的火法 id（`FireMagePreviewIds`），场景 `Assets/FX/Scene/FX_TestClassFire.unity`。
- 手动拖 prefab + Scene 视图 Particle Effect 面板：一次只能看一个。
- 技能特效多为一次性（不 loop），Play 模式下几秒后就停了。

## 2. 目标

一键为每个职业生成一个网格预览场景，能在 Play 模式下持续循环播放所有特效，用来快速目检导入结果。

## 3. 已确认的决策

- 形式：**每个职业生成一个预览场景**（不做 EditorWindow 浏览器）。
- 缺失 shader 不在本工具范围内，另见 `fx-class-missing-shaders.md`。

## 4. 功能需求

### 4.1 菜单

新文件 `Assets/FX/Editor/FXClassPreviewBuilder.cs`，菜单：

```
MMN/FX/2d. Build Class Preview Scene/0 Common
MMN/FX/2d. Build Class Preview Scene/1 Warrior
MMN/FX/2d. Build Class Preview Scene/2 Rogue
MMN/FX/2d. Build Class Preview Scene/3 Archer
MMN/FX/2d. Build Class Preview Scene/4 Mage
MMN/FX/2d. Build Class Preview Scene/5 Healer
MMN/FX/2d. Build Class Preview Scene/6 Bard
```

| 菜单 | 扫描根目录 | 输出场景 |
|---|---|---|
| 0 Common | `Assets/FX/1_effect/character/0_common` | `Assets/FX/Scene/FX_Preview_0_common.unity` |
| 1 Warrior | `Assets/FX/1_effect/character/class/1_warrior` | `Assets/FX/Scene/FX_Preview_1_warrior.unity` |
| 2 Rogue | `.../class/2_rogue` | `FX_Preview_2_rogue.unity` |
| 3 Archer | `.../class/3_archer` | `FX_Preview_3_archer.unity` |
| 4 Mage | `.../class/4_mage` | `FX_Preview_4_mage.unity` |
| 5 Healer | `.../class/5_healer` | `FX_Preview_5_healer.unity` |
| 6 Bard | `.../class/6_bard` | `FX_Preview_6_bard.unity` |

### 4.2 数据来源

- 扫描**磁盘上已导入的 prefab**（`AssetDatabase.FindAssets("t:Prefab", new[]{root})`），不读 catalog。没导入的不出现。
- 跳过文件名（去掉 `.prefab`）以 `_lod1` 或 `_lod2` 结尾的 prefab。
- 扫描结果为 0 时 `Debug.LogWarning` 提示先跑对应的导入菜单，不生成空场景。

### 4.3 排布

- 按 prefab 所在的直接父目录分带（band）：
  - 职业根目录（如 `class/4_mage/` 下直接的 prefab）为第一条带；
  - 之后每个天赋子目录（如 `4_mage/mage_fire`、`mage_ice`、`mage_lightning`）各一条带，按名称排序；
  - `0_common` 按 `hit`、`buff` 分带。
- 带内按文件名排序，网格排列；列数和间距参照 `FXRestorePreviewBuilder`（建议固定列数，例如 12，间距 6）。
- 每条带开头放一个带名标签（TextMesh，较大字号）。
- 每个特效上方放 TextMesh 标签，显示 prefab 文件名。
- 实例用 `PrefabUtility.InstantiatePrefab` 保持 prefab 连接；**不修改 prefab 本身**。

### 4.4 场景环境

照搬 `Assets/FX/Editor/FXRestorePreviewBuilder.cs`（菜单 `MMN/FX/8. Build Restored FX Preview Scene`）的写法：

- 新建空场景、相机、Directional Light、flat ambient；
- 相机自动对准整个网格；
- 保存到 4.1 表中的路径，重复执行时覆盖。

### 4.5 自动重播组件

新文件 `Assets/FX/Runtime/FXAutoReplay.cs`（`Assets/FX/Runtime/` 已存在，无 asmdef）：

- `MonoBehaviour`，只挂在预览场景根节点上一个；
- 字段 `interval`（默认 3 秒）；
- Play 模式下每隔 `interval` 对子层级所有 `ParticleSystem` 执行 `Clear(true)` + `Play(true)`；
- 不在编辑模式运行，不影响其他场景。

## 5. 不做的事

- 不做 EditorWindow 浏览器、搜索、过滤 UI。
- 不改 `FXImporter.cs`；现有 `2c. Build Fire Mage Preview Scene` 保留不动。
- 不处理缺失 shader（导入时已回退到 `FX_Default` / `SimpleLit`）。
- 不修改任何特效 prefab、材质、贴图。

## 6. 待新会话与用户确认

1. 一个职业一个场景。战士、法师去掉 LOD 后仍有约 600–700 个特效。如果编辑器明显卡顿，是否改为每个天赋一个场景？
2. 网格列数和间距是否用上面的建议值（12 列、间距 6）？
3. 重播间隔默认 3 秒是否合适？

## 7. 验收

1. 在 Unity 里跑 `2. Import Class FX / 4 Mage`，再跑 `2d. Build Class Preview Scene / 4 Mage`：
   - 生成 `Assets/FX/Scene/FX_Preview_4_mage.unity`；
   - Console 无 error（缺 shader 的 warning 允许）；
   - 场景里的特效数 = `4_mage` 下非 LOD prefab 数（打一条 log 输出数量便于核对）；
   - 带顺序为：职业根目录 → `mage_fire` → `mage_ice` → `mage_lightning`。
2. 进入 Play 模式，特效每 3 秒重播一次，一次性特效不会停住。
3. 对一个尚未导入的职业执行菜单：只出 warning，不生成场景。
4. `git diff` 只有两个新 `.cs` 文件（加上 `.meta`）和生成的场景，没有改动其他文件。

## 8. 参考文件

- `Assets/FX/Editor/FXImporter.cs`：`ImportClassBatch`、`ImportPackages`、`FireMagePreviewIds`、`2c` 菜单。
- `Assets/FX/Editor/FXRestorePreviewBuilder.cs`：网格预览场景的现有写法。
- `Doc/asset-paths.md`、`Assets/FX/README.md`：菜单说明。工具完成后在这两处补上 `2d` 菜单的说明。
- 提取脚本：`appdata/_re_work/extract_fx_class.py`（`--merge-catalogs` 生成 catalog）。
