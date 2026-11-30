# 职业特效缺失 Shader — 原始数据提取与复原

状态：阶段 A、B、C 完成，9 个 shader 均已按 DXBC 转写（2026-11-30）。`FX_Monster_GiantTree` 原版 LOD 300 / LOD 100 两个 SubShader 指令相同，保留两个 SubShader，代码放在 Shader 级 HLSLINCLUDE 中共用  
日期：2026-11-30  
Unity 工程：`LQMobile_Unity/LQ_Mobile`（Unity 2022.3.62f3，URP）  
上位规范：`appdata/_re_work/PLAN_SHADER_FORMALIZATION.md`（契约模型、DoD、`// NOT-IMPLEMENTED:` 标注约定）

---

## 1. 问题

`Assets/FX/_import_pack/catalog_class.json` 共引用 44 个 shader，其中 9 个在工程里没有。`FXImporter.CreateMaterial` 找不到 shader 时会把材质回退到 `MMN/FX/Amplify shader/FX_Default`（再找不到则用 `MMN/BG/SimpleLit`），并在 Console 输出 `[FX] shaders missing from the project ...` 的 warning。

影响范围：286 / 4459 个包。按职业：战士 93、法师 96、治疗 86、弓手 9、盗贼 1、`0_common` 1。

## 2. 缺失清单

数据来自 `appdata/_re_work/_shader_index_full.json`（`byname[*].copies[0]`）和各包的 `package.json`。9 个都能在索引里定位，`shader_contracts/` 和 `Contracts/Original/` 里目前都没有对应契约。

| # | Shader | 索引位置 (src / pathID) | 包数 | 材质数 | 分布 | 示例包 |
|---|---|---|---:|---:|---|---|
| 1 | `MMN/FX/Amplify shader/FX_Ice_01` | `0031.blob#83` / -9103514324701943463 | 96 | 120 | mage 86, healer 10 | `class/4_mage/fx_expertmage_boltmagiccombination_hit_02` |
| 2 | `MMN/FX/Amplify shader/FX_Dissolve_Div_2C_FakeHeight` | `0031.blob#65` / -1918934814392117779 | 73 | 80 | warrior 65, archer 5, mage 2, rogue 1 | `class/1_warrior/fx_expertwarrior_rapidslash_tier2e_casting_01` |
| 3 | `MMN/FX/Amplify shader/FX_AlphaTest_01` | `0031.blob#56` / -1873705403946040997 | 64 | 72 | healer 55, mage 7, archer 2 | `class/3_archer/fx_expertarcher_escapestep_tier2c_arrowcast` |
| 4 | `MMN/FX/Amplify shader/FX_FlipBook_01` | `0031.blob#82` / 6543460761959187119 | 29 | 30 | warrior 27, archer 2 | `class/1_warrior/greatsword/fx_greatsword_finish_2_sword_02` |
| 5 | `MMN/FX/Amplify shader/FX_Beam` | `0387.blob#206` / 8969662738135968185 | 12 | 12 | healer 12 | `class/5_healer/darkshaman/fx_darkshaman_possession_shadowspear_tier2a_projectile` |
| 6 | `MMN/FX/Amplify shader/FX_Dissolve_Div_VertexOffset_02` | `0387.blob#248` / -8748877171772559018 | 9 | 11 | healer 8, common 1 | `0_common/buff/fx_hero_attack_start` |
| 7 | `MMN/CutScene/VFX/VFX_Cross_Glow` | `0387.blob#181` / -7034831206325999354 | 1 | 2 | warrior 1 | `class/1_warrior/fx_warrior_swordquake_flare_02` |
| 8 | `MMN/FX/Amplify shader/FX_IceSpike` | `0387.blob#262` / 3763367120001705207 | 1 | 1 | mage 1 | `class/4_mage/mage_ice/fx_icebarrier_start` |
| 9 | `MMN/FX/FX_Monster_GiantTree` | `0031.blob#92` / 4109130369033924942 | 1 | 3 | healer 1 | `class/5_healer/darkshaman/fx_darkshaman_bite_00` |

示例包路径省略了前缀 `1_effect/character/`。

工程里已有可参考的同族 shader（`Assets/MMN/Shaders/FX/`）：

- `FX_AlphaTest_01` ↔ `MMN_FX_Amplify_shader_FX_AlphaTest_02.shader`
- `FX_Dissolve_Div_VertexOffset_02` ↔ `MMN_FX_Amplify_shader_FX_Dissolve_Div_VertexOffset_01.shader`
- `FX_FlipBook_01` ↔ `MMN_FX_Amplify_shader_FX_Default_Sequence.shader`（需核对是否同为序列帧逻辑）
- `FX_Dissolve_Div_2C_FakeHeight` ↔ `MMN_FX_FX_Dissolve_Div_01.shader`、`..._Panning_2CVertexOffset*.shader`
- 通用片段函数：`Assets/MMN/Shaders/Include/MMN_FX_Common.hlsl`

## 3. 已知注意事项

- **`_shader_index_full.json` 已过期**（2026-08-12 生成）：游戏更新后 blob 重新分包，上表的 `src` 已失效，按索引运行 `dump_fx_env_shaders.py` 会得到 `ok=0 miss=9`。pathID 没变。2026-11-30 全量扫描后的实际位置：`Starter/0011.blob` #55 AlphaTest_01、#63 2C_FakeHeight、#78 FlipBook_01、#79 Ice_01；`Starter/0018.blob` #78 GiantTree；`0157.blob` #49 Cross_Glow、#53 Beam、#57 VertexOffset_02；`0364.blob` #415 IceSpike。契约 `source` 字段记录的就是这些位置。
- **`generate_fx_playable_shells.py --only <shader名...>`**：只处理指定的 shader，避免重写其他 shell。
- **不要通过 MCP `execute_code` 调用 `FXImporter.ImportPackages`**：导入耗时超过 MCP 超时后，命令仍留在 Unity 队列里，MCP 服务端还会重发，同一批导入会被执行多次。286 个包单次约 30 分钟，应直接在 Unity 菜单里执行。

- **Starter 与主包的 blob 同名**：`AssetPackages/Starter/0000–0047.blob` 和 `AssetPackages/0000–0047.blob` 的文件名相同。索引里的 `0031.blob#…` 没写是哪个目录。`dump_fx_env_shaders.py` 的 `resolve_blobs()` 会两个目录都试，`dump_one()` 再按 shader 名匹配，所以不会取错；但输出的 `source.blob` 字段要确认写的是实际命中的那个路径。
- **原始 HLSL 无法恢复**：GPU 程序只有 D3D11 DXBC。契约能拿到属性、Tags、Render State、Pass 结构和 keyword；片段数学只能近似，关键效果可以用 `dump_shader_bytecode.py` 反汇编核对。
- **`generate_fx_playable_shells.py` 的覆盖范围**：它会处理 `shader_contracts/` 下**所有**出现在 catalog 里的契约，文件头 400 字符内含 `NOT-IMPLEMENTED` 的已有 shader 也会被重写。按上位规范，正式化后的 shader 顶部同样会写 `// NOT-IMPLEMENTED:`，可能被误覆盖。运行前先 `git status` 确认工作区干净，运行后用 `git diff --stat Assets/MMN/Shaders` 核对，只应新增 9 个文件。必要时先给脚本加只处理指定名称的参数。
- **shell 只取第一个 SubShader 的第一个 Pass**，多 Pass 的原版（如带 Outline、Stencil 的）需要人工补齐。
- **重新导入会修正材质**：`FXImporter.CreateMaterial` 对已有 `.mat` 会重新设置 `mat.shader`，补齐 shader 后重跑对应职业的 `2. Import Class FX` 批次即可，不用先删材质。

## 4. 工作流程

### 阶段 A：提取原始数据（只读，产出契约）

```powershell
cd d:\MabinogiMobile_TW\appdata\_re_work
python dump_fx_env_shaders.py "MMN/FX/Amplify shader/FX_Ice_01" "MMN/FX/Amplify shader/FX_Dissolve_Div_2C_FakeHeight" "MMN/FX/Amplify shader/FX_AlphaTest_01" "MMN/FX/Amplify shader/FX_FlipBook_01" "MMN/FX/Amplify shader/FX_Beam" "MMN/FX/Amplify shader/FX_Dissolve_Div_VertexOffset_02" "MMN/CutScene/VFX/VFX_Cross_Glow" "MMN/FX/Amplify shader/FX_IceSpike" "MMN/FX/FX_Monster_GiantTree"
```

产出：`appdata/_re_work/shader_contracts/<stem>.contract.json` 和 `<stem>.shaderlab.txt`，stem 为 shader 名中非字母数字替换成 `_`。

验收：

- 输出 `done ok=9 miss=0`；
- 每份契约的 properties、subShaders、passes 非空；
- `.shaderlab.txt` 没有 `// export failed`。如果失败，按上位规范 4.1 改从 `m_ParsedForm` 生成，不能把失败文本当结果。

### 阶段 B：生成可玩 shell（先消除回退）

```powershell
python generate_fx_playable_shells.py
```

产出：

- 契约复制到 `Assets/MMN/Shaders/Contracts/Original/<stem>.contract.json`；
- shell 写到 `Assets/MMN/Shaders/FX/<stem>.shader`，保留原版 Shader 名、属性块和 Render State，片段是 FX_Default 近似；dissolve、distortion、vertex offset、stencil 标为 `NOT-IMPLEMENTED`。

验收：

- `git diff --stat` 只新增这 9 个 shader（加上 `.meta`）和 9 份契约；
- Unity 编译无 error；
- 重跑 `MMN/FX/2. Import Class FX/` 的 Warrior、Rogue、Archer、Mage、Healer、Common 批次后，`[FX] shaders missing` warning 不再出现。

### 阶段 C：按影响面逐个复原

顺序按包数从高到低：

1. `FX_Ice_01`（96 包）：冰法主体。重点是冰面折射、菲涅尔、高光等，需要用 DXBC 核对。
2. `FX_Dissolve_Div_2C_FakeHeight`（73 包）：战士主体。双色 dissolve 加 fake height（视差或高度偏移），参照已有 `FX_Dissolve_Div_*`。
3. `FX_AlphaTest_01`（64 包）：治疗主体。参照 `FX_AlphaTest_02`。
4. `FX_FlipBook_01`（29 包）：序列帧，核对行列数属性与 `FX_Default_Sequence` 是否一致。
5. `FX_Beam`（12 包）：光束，核对 UV 滚动和两端淡出。
6. `FX_Dissolve_Div_VertexOffset_02`（9 包）：参照 `_01`。
7. `VFX_Cross_Glow`、`FX_IceSpike`、`FX_Monster_GiantTree`（各 1 包）：最后处理，近似即可。

每个 shader 的步骤：

1. 读契约和 `.shaderlab.txt`：属性、keyword、Pass、Render State；
2. 读使用它的材质 JSON（`_import_pack/Effects/<id>/materials/*.json`），确认实际用到哪些属性和取值范围；
3. 关键数学不确定时，用 `dump_shader_bytecode.py` 反汇编对应 Pass；
4. 在 shell 上实现片段逻辑，保持属性块与契约一致，确有必要的扩展登记到 `Contracts/Extensions/`；
5. 未实现的特性在文件顶部写 `// NOT-IMPLEMENTED:`，删除已实现部分的标注；
6. 编译无 error，在预览场景（见 `fx-class-preview-tool.md`）里用示例包目检：无紫模、无全黑或全白、透明排序正常。

## 5. 不做的事

- 不改 `FXImporter.cs` 的回退逻辑（回退行为另议）。
- 不动已有的正式 shader 和 `MMN_FX_Common.hlsl`。如果必须改共享 include，单独列出差异并回归已用到它的环境特效。
- 不重新提取特效包；catalog 和 package 数据保持现状。

## 6. 待新会话与用户确认

1. 先只做阶段 A + B（消除回退、能看），阶段 C 另开？还是一次做到 C 的前 3 个？
2. 是否先给 `generate_fx_playable_shells.py` 加只处理指定 shader 名的参数，避免覆盖已有 shell？
3. 视觉对照来源：只有提取数据和目检，没有原版游戏截图。是否可以提供原版录屏或截图作为参考？

## 7. 参考文件

- `appdata/_re_work/PLAN_SHADER_FORMALIZATION.md`：契约模型、完成定义。
- `appdata/_re_work/dump_fx_env_shaders.py`：按名称从索引定位并导出契约。
- `appdata/_re_work/generate_fx_playable_shells.py`：契约 → URP shell。
- `appdata/_re_work/materialize_shader_contracts.py`：`property_line`、`find_shader`。
- `appdata/_re_work/dump_shader_bytecode.py`：DXBC 提取。
- `appdata/_re_work/_shader_index_full.json`、`_shader_props.json`：shader 位置与属性索引。
- `Assets/FX/Editor/FXImporter.cs`：`CreateMaterial` 的回退与 missing 报告。
