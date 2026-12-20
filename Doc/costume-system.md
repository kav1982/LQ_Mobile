# 瑪奇 Mobile（台服）时装系统：换装 / 传说时装合成 / 套装效果

配套文件：[时装与装备配置_中文导航版.xlsx](./时装与装备配置_中文导航版.xlsx)。从「阅读与导航」进入各表，点击各表 A1 返回目录。源表 `Index` 从 0 起，Excel 源表行号为 `Index + 2`；汇总表按源表和源行定位。

## 核验摘要

- **配置范围**：1,289 条时装、1,550 条普通装备、281 条工具记录，含测试和占位行。图鉴、奖池与套装引用这些物品，不重复计入总数。
- **传说配方**：史诗时装合成基础率为 20%，同款史诗晋阶基础率为 25%。箱子碎片与晋阶券碎片分开累计；从零起分别需 20 次、15 次同种足额发放才能兑换，不是第 20 次或第 15 次必成。见「传说配方」「失败与兑换」。
- **配置差异**：21 条史诗奖池记录对应菁英预设；铁匠套装的手套和下装字段对调；2 条性别互换引用不对称。Excel 保留源值并在对应表末列标注。另有 7 条限时品质预设，见 `CostumeRewardPreset`。
- **套装试算**：207 条系列套装生成 621 条试算，其中 207 条超出指定套装部位数。可在「叠加试算」按「件数核对」筛选；数值是按假设求和，不是实测属性。
- **核验范围**：工作簿共 34 张表，26,622 条源表记录的原始行 HEX、偏移和 66 个导航链接均已核对。配置值与客户端数据一致不代表服务器行为已确认；标有「AI译」的文本不作为关联依据。

## 数据来源

来源：台服客户端原始数据（Unity 2022.3.76f1 IL2CPP）。

- 配置表：`ResourcesPackage/Starter/0000.blob` 内的 `Sheetdata_Client/client.{sheetmeta,sheettext,sheetdata}`，分别对应条目 468、0、465，共 763 张表。三个条目与本地 `raw/0000_*.bin` 对应文件逐字节一致。
- 本次原包 SHA-256：`d5533652f665d52a9a13e5d3fc4641c3f55719e767cf2014eae2c33c4f03fdfe`。此前记录的版本串 `41aa9ef` 未在这三个数据块中核实。
- 代码结构：`_tools/il2cppdumper/out/dump.cs`。

标注约定：

- **［表 X.字段］**：配置表原值。
- **［dump］**：dump.cs 里的类型、枚举或常量。
- **［文本 offset］**：`sheettext` 里的台服文案，offset 即 `_tools/blob_sheet/texts_0000.txt` 的行首数字。
- **［转载］**：文末粉丝站转载的概率或攻略说法，本次未核对官方原页。
- **推测**：由以上来源推断，没有直接证据。
- **未知（服务器端）**：现有客户端证据不足以确认实际运行规则。

文中的 `_tools/`、`fashion_audit/` 和客户端资源路径属于仓库外的提取工作区。查阅本文和同目录的 Excel 不需要这些文件。

---

## 0. 数据与 ID 基础

- 本文涉及的配置 ID 为 32 位整数，不同表可复用同一数值。CSV 的 `@ref` 按字段指定的目标表查 `Id` 或 `GroupId`，只作辅助说明；未解析的引用不跨表猜测。
- 统计包括测试行、韩文行和占位行。正文优先分析有台服繁中文案的配方，文案语言不能证明是否开放。
- ［表 Attractiveness.Rarity］有一般、高級、稀有、菁英、史詩、傳說、獨特、神話 8 档。［dump］`Rarity` 完整枚举为 `Invalid=0, Common=1, Uncommon=2, Rare=3, Elite=4, Epic=5, Legendary=6, Unique=7, Legendary2=8, Legendary3=9, Mythic=100`。枚举值不代表晋阶路线。
- **稀有度是实例属性**。`Costume` 表无此字段，实例有 `CostumeReplicatedData.Rarity`［dump］。3,636 条 `CostumeRewardPreset` 覆盖 1,020 个模板，每个模板在预设中出现 1–4 种品质；另有 269 个模板未命中。不能据此认定任意模板都有一般至传说全部品质，也不能把预设品质直接等同于实际发放品质（见 2.1）。
- **限时品质**：`CostumeRewardPreset` 源行 12–18 的 7 件「魅惑夢魔」时装配置为 `Legendary`，`RarityExpiration.Type=DateTime`，到期时间 `2026-11-25 06:00:00 TST`，`AfterRarity=Epic`。这是预设的到期降级配置，与 1.4 的长袍临时属性不同；未验证实际结算。

## 1. 时装换装

### 1.1 部位（槽位）

`CostumeType`［dump，表 Costume.CostumeType］，括号内为 1289 行 Costume 的分布：

| 部位 | 枚举 | 魅力档 | 数量 |
|---|---|---|---:|
| 帽子 | Hat | A | 223 |
| 上衣 | Top | A | 341 |
| 下装 | Bottom | A | 75 |
| 手套 | Gloves | A | 185 |
| 鞋子 | Shoes | A | 272 |
| 武器 | Weapon | A | 98 |
| 长袍 | Robe | B | 34 |
| 脸饰 | FaceDeco | B | 14 |
| 眼饰 | EyeDeco | B | 29 |
| 耳饰 | EarDeco | B | 18 |

UI 槽位枚举 `EquippedCostumeSlot` 有 10 个：Weapon/Head/Top/Bottom/Hand/Foot/Robe/Face/Eye/Ear［dump］。服务器同步的是 `Dictionary<CostumeType, CostumeReplicatedData>`，每个部位 1 件［dump `CostumeSlotsReplicatedData`、`EquippedCostumesReplicatedData`］。

### 1.2 装备条件

［dump］`CostumeEquippableChecker` 包含性别、年龄、职业检查及 `GenderIsNotMatched` / `AgeIsNotMatched` / `CombatJobIsNotMatched` 返回值。方法签名不能证明检查顺序。对应字段：

- `Costume.EquippableGender`：None / Male / Female，1289 行中分别为 782 / 254 / 253。
- `Costume.EquippableAgeType`：当前全为 None。
- `Costume.EquippableCombatJobs`：职业限定，空表示不限。

性别互换：

- `Costume.GenderChange` 有 472 条非零引用，470 条可反向指回原款。例外为源行 913、914（Excel 第 915、916 行）：`584810674 → 1185939245`、`1846836864 → 539336775`。两条均指向另一系列，不能假定互换可逆。
- 消耗按稀有度配置，见［表 CostumeGenderChange］，例如高級 2、稀有 3……神話 8 张性别变更券。另有 3 行按稀有度使用专用券。
- 换性别后稀有度不变［文本 2638480］。

### 1.3 时装预设（Preset）

- 默认 2 套，最小编号 1：`CostumePresetConstant.BASE_COUNT = 2`、`MIN_NUMBER = 1`［dump，`.cctor` 反汇编］。
- 可额外解锁 3 套：［表 UnlockCostumePreset］`AdditionalPresetIndex` 1–3，每套 `Price` 5000，货币 `CurrencyInfoSheetId = 2131013033`。合计最多 5 套，与 `CostumePresetSlot` Slot_1…Slot_5 吻合［dump］。
  - 货币名称在表里解析不到。文案写着"使用德卡可以額外購買預設欄位。擴展效果會依角色分別套用"［文本 2635473］，**推测**该货币是德卡，扩展按角色计算。
- 每件已穿戴的时装实例带有 `EquippedCostumeInfo{CostumePresetNumber, IsShowing}`［dump］，即这件衣服属于哪套预设，以及当前是否显示。
- 切换请求 `CG_CHANNEL_ChangeCostumePreset_REQ`。会失败的情况见 `ChangeCostumePresetError`［dump］：与当前编号相同、编号非法、任务限制无法卸下（`FailToUnequipByQuestTrait`）、战斗中、已死亡。
- **外观与属性分离**，以下为官方文案：
  - "善用時裝預設的話，可以不受配戴效果限制，自由地裝扮外觀。用好的時裝裝備獲得配戴效果，用想要的時裝裝備裝扮外觀"［文本 2881660］。
  - "配戴效果會套用預設中時裝裝備中最好的效果，因此切換預設時效果會維持"［文本 2932728］。
  - "套用配戴效果的時裝裝備會有特別標示"［文本 2970006］。
  - "如果各個預設都配戴了相同稀有度的時裝裝備，套裝效果會以 1 號為準套用"［文本 2982063］。
- **推测**：配戴效果按部位，在所有预设里选稀有度最高的那件；同稀有度时取编号最小的预设。选择算法在服务器端（客户端只收到同步结果），属于未知（服务器端）。

### 1.4 配戴效果（按稀有度）

［表 CostumeRarity］只列出一般至传说 6 档。Percentage 字段原值为小数：

| 稀有度 | `EnforceEquipmentArmor` | `ReduceEquipmentDurabilityDecrease` | `Weight` | 武器时装附加效果（`WeaponMagicEffectList`） |
|---|---|---|---|---|
| 一般 | 0 | 0 | 0.1 | — |
| 高級 | 0.5% | 0 | 0.2 | — |
| 稀有 | 1% | 10% | 0.3 | — |
| 菁英 | 5% | 20% | 0.4 | 可用 +2 级武器；职业主属性 +45；角色经验 +1% |
| 史詩 | 8% | 30% | 0.5 | 可用 +3 级武器；主属性 +70；经验 +2% |
| 傳說 | 10% | 40% | 0.6 | 可用 +5 级武器；主属性 +90；经验 +3% |

- 武器效果来自［表 MagicEffect_Costume］，Action 类型为 `DecreaseWeaponLevelRequirementByCombatJob`、`IncreaseMainParameterByCombatJob`、`ModifyParameter CharacterExpAmplification`。
- **推测**：`EnforceEquipmentArmor` 是对同部位装备防御的加成比例，`ReduceEquipmentDurabilityDecrease` 是减少同部位装备耐久消耗；文案"已配戴裝備的耐久度消耗減少 10%"［文本 3089502］与之呼应。`Weight` 的用途未知，**推测**用于排序或"最好效果"的比较。
- 傳說长袍还有限时效果，配置在 Legendary 行：
  - `RobeTemporaryEffectEnableDurationDays` = 60。
  - `RobeTemporaryEffectEnforceAllEquipmentArmor` = 1%。
  - `RobeTemporaryEffectEnforceAllCostumeAttractiveness` = 10%。
  - 实例上的到期时间为 `TemporaryEffectExpireTime`［dump］。
- `Costume.MagicEffectIds` 在当前 1289 行里全为空，`CostumeMagicEffectApplyPolicy` 全为 Default（另有枚举值 AlwaysActivate［dump］）。单件时装目前没有独立的魔法效果。

### 1.5 魅力值

- ［表 Attractiveness］给出每件时装的魅力分（`SourceType` = Costume / Ridable / Pet，`Score`）：
  - A 档部位（帽、衣、下装、手套、鞋、武器）：一般 100、高級 200、稀有 500、菁英 1000、史詩 2000、傳說 4000、獨特 8000、神話 15000。
  - B 档部位（长袍、脸饰、眼饰、耳饰）以及坐骑、宠物：上述数值 ×1.5（150 … 22500）。
- ［表 AttractivenessRarity］魅力等级门槛 `RequiredAttractivenessScore`：Common 100、Uncommon 1000、Rare 3000、Elite 8000、Epic 15000、Legendary 37000。
- ［表 GrowUpAttractivenessScoreGuide / …Data］成长引导分为称号、Stellagram、宠物、坐骑、各时装部位；推荐分 10000–60000，对应奖励组 `GrowUpScoreReward`。
- 魅力按"拥有"还是"穿戴"累计、是否去重：客户端表没有体现，属于未知（服务器端）。

### 1.6 染色

- 每件时装最多 6 个颜色槽：`Costume.DyeColor0..5` 是默认色，实例上是 `CostumeReplicatedData.HasColor0..5 / Color0..5`［dump］。`DyePolicy` 当前全为 Default。
- 发放时的颜色由［表 CostumeRewardPreset］`Dye_UseDefaultColor`、`Dye_UseRandomColorWithOriginalMaterial`、`Dye_Materials M0..5`（Cloth/Leather/Metal/Wood/None）、`Dye_Colors C0..5` 决定。掉落侧对应 `DropRewardTable.Reward.CostumeRewardDyeType`（Fix / Random）。
- ［表 DyeMiniGameConstants］`PaletteSizeMin` 0.5、`PaletteSizeMax` 3、`NormalColorPartsMaxPerGroup` 3、`FixedColorPartsMaxPerGroup` 1，即一个染色群组最多 3 个普通色或 1 个固定色。
- 文案：
  - 染色剂"可用於菁英級別以上的時裝道具"，"一次染色由 1~3 個顏色組成的染色群組之一"或"以指定的顏色染色 1 個染色群組"［文本 3073493 / 3075435］。
  - 有"恢复预设颜色"的道具［文本 3075270］。
  - 部分时装"無論稀有度為何，皆無法染色及鍊金"［文本 2551699 等］。
- 分解［表 CostumeDisassemble］得到染色剂基底：一般 1、高級 3、稀有 9、菁英 27、史詩 54、傳說 108。傳說长袍改为 1 个"傳說時裝碎片幸運箱"。
  - `Costume.IsAbleDisassemble = false` 的有 291 件，`IsAbleAlchemy = false` 的有 669 件。

### 1.7 外观组装与隐藏

- 模型：`Costume.{Male,Female,Boy,Girl}ModelName` 是 ModelPartId 数组，按成人男、成人女、幼童男、幼童女分开。
- `Costume.ExceptionModelName` 指向［表 CostumeModelVariant］，有 31 件时装使用。变体按头部部件 `PartType=Head`、`PartData`（如 `Head_03`、`Head_04_F`）替换模型，用于适配不同头型（例如耳环、贴纸类）。
- 部位隐藏：`Costume.HidingParts`（CostumeType 数组）：
  - 1008 件为空。
  - 262 件隐藏 Bottom，即连身上衣。
  - 12 件隐藏 Top+Bottom。
  - 少量隐藏手套、鞋，有 1 件隐藏全部 5 个部位。
  - 长袍还有一套隐藏规则：dump 里有 `GetHidingPartNamesByRobe(CostumeType[] hidingPartsByRobe)`。
- 显示开关：`IsHoodOn`（兜帽）、`IsCapClosed`、`isWeaponHidden`［dump `SimpleStageObjectCostumeOptionComponentParam` 等］。
- 共鸣［表 Resonance］只有 1 行（深渊 Buff Timeline），207 条 `CostumeSetEffect.ResonanceSheetId` 都为 0，未发现这些套装引用共鸣。

## 2. 传说（橙色）时装合成与晋阶

台服"橘色"即傳說（Legendary）。客户端共有两条路线，都属于炼金术（Alchemy）。

### 2.1 时装合成（`AlchemySynthesis`，Epic×2 → Legendary）

源行 2（`Id 1474204935`）描述为"時裝裝備合成"。另 2 行是韩文描述，基础率分别为 0 和 1，**推测**为测试或旧配置。

| 项 | 值 | 来源 |
|---|---|---|
| 主材料 | 史詩时装 ×2（`Ingredient_Rarity=Epic`, `Amount=2`） | ［表 AlchemySynthesis］ |
| 匹配规则 | 检查稀有度和部位，限 Hat/Top/Gloves/Shoes/Bottom；不要求同款 | ［表 AlchemyIngredientMatchingRule `1474204935`］ |
| 必需道具 | 傳說裁縫剪刀 ×1 | ［表 AlchemyExtraIngredient.RequiredIngredient］ |
| 可选道具 | 神秘織物（史詩，ID `1930701403`）×1 | ［表 AlchemyExtraIngredient.OptionalIngredient］ |
| 基础成功率 | **20%**（`SuccessRateInfo_BaseSuccessRate=0.2`） | ［表 AlchemySynthesis］ |
| 大成功率 | 0 | ［表］ |
| 货币金额 | 0 | ［表 `CurrencyAmount`］ |
| 成功结果 | Legendary | ［表 `Result_Success_Rarity`］ |
| 失败奖励 1 | DropRewardTable `1421471816`：AlchemyWaste ×1 | ［表 DropRewardTable_Alchemy］ |
| 失败奖励 2 | AlchemyCostumeFailureReward `699662212`：同部位"傳說時裝○○箱碎片" ×5 | ［表 AlchemyCostumeFailureReward］ |

- **候选结果池**［表 AlchemyCostumePool］按 Rarity × CostumeType 列出，同一 `CostumeRewardPresetSheetGroupId` 的男女款算一款：
  - 傳說：当前为"神聖光輝"系列，每个部位 1 款，即帽 / 衣 / 手套 / 鞋各 1 款。
  - 史詩：帽 4 款、上衣 4 款、手套 3 款、鞋 4 款，来自高地流蘇、花之慶典、西部荒野、海豚式等系列。
  - **品质冲突**：按预设组 ID 和时装 ID 联查，21 条 Epic 奖池记录对应的 `CostumeRewardPreset.Rarity` 均为 Elite，7 条 Legendary 均一致。例如「高地流蘇帽」`1048104907`、组 `733065636`，见奖池源行 0 和预设源行 703。［文本 3024038］写明产出史诗至传说，不能单凭预设认定发放菁英，也不能从款数推导失败后必返同部位史诗或各款等概率。
  - **下装**：匹配规则包含 Bottom，但奖池和失败组 `699662212` 均无 Bottom。是否受理下装合成、如何结算，尚未确认。
- ［转载］称首件决定结果部位、两件材料均消耗，未由配置验证。［文本 2983437］只明确史诗神秘織物可作辅助材料，不足以证明具体替代和扣除规则。
- **箱子碎片兑换**：帽、衣、手、鞋 4 种碎片均为 `AssembleItem`，道具说明写明同种满 100 个自动转换［表 Consumable_Costume；文本 3265767 等］。从零起每次足额获得同种 5 个，需 **20 次发放**。这不是连续失败计数，也不代表第 20 次合成必成。固定掉落与碎片是否同时到账未验证。
  - 箱子的规则："以使用時間點為準，可獲得史詩時裝合成成功時能取得的傳說時裝○○ 1 種"［文本 3313368 等］。也就是说，箱子按开箱时的现行池发放。
- 合成活动：文本里有"[加倍活動時間] 時裝裝備合成機率上升 / 消耗金幣減少"［文本 2321057 / 2321075］，加成量未知（服务器端）。

### 2.2 时装晋阶（`AlchemyRarityUp`，`AlchemyRarityUpType=Costume`，3 件 → 高一级）

以下为有台服描述的源行 38–48。材料「神秘織物」有同名不同品质的两件道具：菁英 `511666922`、史詩 `1930701403`［表 Consumable_Costume；文本 2983598 / 2983437］。

| 行（Id） | 描述 | 材料 | 匹配规则 | 成功率 | 必需 / 可选道具 | 失败额外奖励 |
|---|---|---|---|---|---|---|
| 1500181555 | 高級時裝晉階 | 一般 ×3 | 稀有度 | **50%** | — | — |
| 643505962 | 稀有時裝晉階 | 高級 ×3 | 稀有度（不限部位） | **40%** | — | — |
| 22355067 | 菁英時裝晉階 | 稀有 ×3 | 稀有度 + 部位 | **30%** | — | — |
| 983826948 | 史詩時裝晉階 | 菁英 ×3 | 稀有度 + 部位 | **25%** | 魔法絲線 ×1 / 菁英神秘織物 ×1 | — |
| 1078771550 | 傳說時裝晉階 | 史詩 ×3 | 稀有度 + **同款**（`IsCheckSheetId`） | **25%** | 魔法絲線 ×1 / 史詩神秘織物 ×1 | `308072573`：同部位"傳說時裝○○晉階券碎片" ×7 |
| 299848003 | 獨特時裝晉階 | 傳說 ×3 | 稀有度 + 同款 | 25% | 冰、食用油（**推测**为占位材料，开放状态未知） | — |
| 1116142923 等 5 行 | 史詩時裝確定晉階（帽/上衣/下著/手套/鞋） | 史詩 ×1 | 稀有度 + 部位 + 同款 | 100%（`IsGuaranteeOnly`） | 消耗对应部位"傳說時裝○○晉階券" ×1（`GuaranteeRarityUpTicket`） | — |

- 成功率取自 `SuccessRateInfo_BaseSuccessRate`。源行 38–48 均引用失败掉落组 `1421471816`（AlchemyWaste ×1），引用不代表必然发放。失败保留主件、消耗另外两件是［转载］说法，配置不能验证。
- **晋阶券碎片兑换**：失败组 `308072573` 按部位配置 7 个，同种满 100 个自动转换为对应晋阶券［文本 3265749 等］。从零起需 **15 次同种足额发放**（105 个，算术余量 5 个），不是第 15 次晋阶必成。使用晋阶券走独立的确定晋阶配方［文本 2843587］，其中下装配方 ID 为 `1412763712`。
- Epic→Legendary 要求 `IsCheckSheetId=true`（同款）、`IsCheckType=false`。匹配条件不代表额外的概率加成。
- 催化剂：各行都配了 `SuccessRateInfo_CatalystId`（高級、稀有、菁英、史詩、傳說各一种"鍊金術再燃燒催化劑"），但时装行的 `RequiredCatalystAmount = 0`，`CriticalSuccessRate = 0`。**推测**时装晋阶不消耗催化剂，也没有大成功。对照：符文、装备行的 `CriticalSuccessRate = 0.1`。
- 源行 7–11 的 `CurrencyAmount=10`，其中 10（`449380568`）为韩文描述，其余为 `-`。源行 19（`1904524940`）描述为 `-`、金额为 0。是否废弃未确认。

### 2.3 基础率与实际概率

表值不包含对当前活动、可选材料或服务器修正的实测验证。实际概率需另查相同区服、版本和活动周期的官方公示；其他区服的统计不能直接验证台服结果。

## 3. 套装效果

### 3.1 系列套装（`CostumeSetEffect`）

共 207 行：Epic 102 行、Legendary 105 行。每个系列一般有史詩、傳說两行，例如"束襟制服套裝 (史詩)"和"(傳說)"。

- 套装成员：`MaleSet_{Hat,Top,Bottom,Gloves,Shoes}` / `FemaleSet_*`，每格是 CostumeSheetId 数组。部位数按每种性别的非空槽位数统计，不按数组中的款数统计。
- **部位异常**：「鐵匠套裝」史诗、传说两行（源行 115、116）男女款的 `Bottom` 均指向鐵匠手套 `258726223`，`Gloves` 均指向鐵匠褲 `1931741475`。共 8 个字段与 `CostumeType` 不符；保留配置原值，实际判定未知。
- 效果：`MagicEffectIds_{1..5}Parts`，客户端取用方式为 `GetMagicEffectsByPartsCount(sheet, count)`［dump］。
- 按非空槽位分为 3 类（数值来自［表 MagicEffect_Costume］）：

| 类型 | 行数（史/传） | 3 件 | 4 件 | 5 件 |
|---|---|---|---|---|
| 4 部位套 | 70 / 73 | 史：全能力 +45；传：全能力 +220 | 史：攻击 +90、防御 +90；传：攻击 +450、防御 +450（特例见下） | — |
| 5 部位套（含下装） | 16 / 16 | 同上 | — | 同上表 4 件那一列 |
| 3 部位套 | 16 / 16 | 同上 | — | — |

- 传说四部位套共 73 条：72 条常规配置，加上「蜃影龍淵套裝 (傳說)」1 条。后者在 4 件档额外配置"最終傷害量 +3%"（`MultiplicativeDamageAmplification 0.03`）。
- 套装稀有度：套装行的 `Rarity` 与成员实例的稀有度对应。文案为"史詩稀有度以上的時裝裝備擁有套裝效果"［文本 2858327］。**推测**判定时要求穿着件的实例稀有度达到该行的 `Rarity`。
- 叠加方式：**推测**同一行的低档和高档叠加生效（4 件时同时有 3 件档）。依据是档位分开配置，且 4 件档里没有重复全能力；未在代码中确认，属于未知（服务器端）。
- 激活特效：`{Male,Female,Boy,Girl}SetActivationEffectFX`，例如 `CostumeGimmick_EpicFashion_JUJU_01`。
- 套装按"正在套用配戴效果的时装"计算，而不是按外观［文本 2970458］。混穿时需分别核对各系列的成员和件数，不能仅凭混穿断言所有系列效果失效。

### 3.2 稀有度通用套装（`CostumeRaritySetEffect`）

表中仅按稀有度和件数列出效果，没有系列成员字段：

| 稀有度 | 3 件 | 5 件 |
|---|---|---|
| 史詩 | 全能力 +20 | 攻击 +35、防御 +35 |
| 傳說 | 全能力 +90 | 攻击 +175、防御 +175 |

两张表分开配置，不能证明同时生效。Excel「叠加试算」按两类套装同时激活、各档累加的假设计算全能力、攻击和防御，不计最终伤害倍率。621 行中有 207 行假设件数超过指定套装的部位数（143 套四部位 × 1 档，32 套三部位 × 2 档），已标注「超出指定套部位数」。同品质散件能否补足品质套需另行验证，不能计为指定系列成员。

### 3.3 套装目录

［表 CostumeSetInfo］有 152 个系列名，通过 `Costume.CostumeSetInfoId` 关联。客户端 `CostumeSheetDataHolder` 按系列建了可交易候选索引［dump］。

## 4. 表关系

```mermaid
erDiagram
  Costume["Costume 时装"]
  CostumeModelVariant["CostumeModelVariant 时装模型变体"]
  CostumeSetInfo["CostumeSetInfo 时装系列"]
  CostumeRewardPreset["CostumeRewardPreset 时装奖励预设"]
  CostumeRarity["CostumeRarity 时装稀有度"]
  Attractiveness["Attractiveness 魅力值"]
  CostumeSetEffect["CostumeSetEffect 套装效果"]
  CostumeRaritySetEffect["CostumeRaritySetEffect 稀有度套装效果"]
  MagicEffect["MagicEffect 魔法效果"]
  AlchemySynthesis["AlchemySynthesis 时装合成"]
  AlchemyRarityUp["AlchemyRarityUp 稀有度晋阶"]
  AlchemyIngredientMatchingRule["AlchemyIngredientMatchingRule 材料匹配规则"]
  AlchemyExtraIngredient["AlchemyExtraIngredient 额外材料"]
  AlchemyCostumeFailureReward["AlchemyCostumeFailureReward 失败碎片奖励"]
  DropRewardTable["DropRewardTable 固定掉落表"]
  AlchemyCostumePool["AlchemyCostumePool 合成结果池"]
  Consumable["Consumable 消耗品"]
  CostumeDisassemble["CostumeDisassemble 时装分解"]
  UnlockCostumePreset["UnlockCostumePreset 预设解锁"]
  CurrencyInfo["CurrencyInfo 货币"]
  Costume ||--o{ CostumeModelVariant : "ExceptionModelName 例外模型名"
  Costume }o--|| CostumeSetInfo : "CostumeSetInfoId 系列ID"
  Costume ||--o| Costume : "GenderChange 性别转换"
  CostumeRewardPreset }o--|| Costume : "CostumeSheetId 时装ID"
  CostumeRewardPreset }o--|| CostumeRarity : "Rarity 稀有度"
  CostumeRarity ||--o{ MagicEffect : "WeaponMagicEffectList 武器魔法效果"
  Attractiveness }o--|| CostumeRarity : "Rarity x CostumeType 稀有度×部位"
  CostumeSetEffect }o--o{ Costume : "MaleSet_/FemaleSet_* 男/女套装成员"
  CostumeSetEffect ||--o{ MagicEffect : "MagicEffectIds_nParts n件效果"
  CostumeRaritySetEffect ||--o{ MagicEffect : "MagicEffectIds_nParts n件效果"
  AlchemyRarityUp ||--|| AlchemyIngredientMatchingRule : "Ingredient_MatchingRule 材料匹配规则"
  AlchemyRarityUp ||--o| AlchemyExtraIngredient : "Ingredient_ExtraIngredient 额外材料"
  AlchemyRarityUp ||--o| AlchemyCostumeFailureReward : "Result_Failed_CostumeSelectiveReward 失败选择奖励"
  AlchemyRarityUp ||--|| DropRewardTable : "Result_Failed_DropRewardTable 失败固定掉落"
  AlchemyRarityUp }o--o| Consumable : "CatalystId / GuaranteeRarityUpTicket_Id 催化剂/保证券"
  AlchemySynthesis ||--|| AlchemyIngredientMatchingRule : "Ingredient_MatchingRule 材料匹配规则"
  AlchemySynthesis ||--o| AlchemyExtraIngredient : "Ingredient_ExtraIngredient 额外材料"
  AlchemySynthesis ||--o| AlchemyCostumeFailureReward : "Result_Failed_SelectiveReward 失败选择奖励"
  AlchemySynthesis ||--|| DropRewardTable : "Result_Failed_DropRewardTable 失败固定掉落"
  AlchemySynthesis ||..o{ AlchemyCostumePool : "结果池(按 Rarity x CostumeType)"
  AlchemyCostumePool }o--|| Costume : "CostumeSheetId 时装ID"
  AlchemyCostumePool }o--|| CostumeRewardPreset : "CostumeRewardPresetSheetGroupId 奖励预设组"
  AlchemyExtraIngredient }o--o{ Consumable : "Required/OptionalIngredient 必需/可选材料"
  AlchemyCostumeFailureReward }o--|| Consumable : "Reward_ConsumableSheetId 奖励消耗品ID"
  CostumeDisassemble }o--|| Consumable : "ConsumableSheetId 消耗品ID"
  UnlockCostumePreset }o--|| CurrencyInfo : "CurrencyInfoSheetId 货币ID"
```

`AlchemySynthesis` 到 `AlchemyCostumePool` 没有 ID 字段相连。虚线表示按稀有度和部位匹配的**推测**，不是已验证的抽取路径。奖池到奖励预设需同时核对预设组和时装 ID。

## 5. 未解决 / 未知清单

- 预设"最好配戴效果"的具体比较规则（稀有度、`Weight` 还是其他）：未知（服务器端）。
- 魅力值按拥有还是穿戴累计、是否去重：未知（服务器端）。
- 晋阶"同款、同部位更容易"的加成量：未知（服务器端），客户端无字段。
- 同种碎片满 100 自动转换有道具文案依据；`Consumable.ParameterData` 未解码，服务器发放、余量处理与实际兑换逻辑未验证。
- Epic 奖池与 Elite 预设的品质冲突、下装合成、铁匠套装错位及非双向性别互换，均需额外证据确认实际行为。
- 合成和晋阶请求的服务器校验与抽取：未知（服务器端）。
- `AlchemyRarityUp.CurrencyInfo` 读为 VarUInt 值 15，货币含义未核实。17 条时装配方中，源行 7–11 金额为 10，源行 19、38–48 金额为 0。
- `ResourcesPackage/Starter/0000.blob` 里还有另一套 meta（467）和 data（466），共 727 张表，对应的文本表**推测**在 `0016.blob`，本次没有使用。

## 6. 工具与复现

以下步骤用于在原提取工作区重建表格，不能仅凭 Unity 仓库执行。需要已有的原始表块、类型定义、翻译词典和 Python 环境。脚本在 `_tools/blob_sheet/`：

- `respack.py`：解开 ResourcesPackage 条目（混淆加 deflate）。
- `sheetlib.py`：读取 meta 与 TextMap。
- `sheetdecode.py`：按类型解码行数据。
- `schemas.py`：手写的扁平列定义，适用于 MagicEffect、AlchemyRarityUp、AlchemySynthesis、MatchingRule、FailureReward、CostumeRewardPreset、DropRewardTable、CostumeModelVariant。每张都校验过每行恰好读到行尾。
- `export_costume.py`：导出 `_tools/costume_tables/`。
- `expand.py`：生成增强版 Excel，核对材料品质、奖池预设、套装部位和性别关联。`fashion_audit/localize.py` 使用现有翻译词典生成中文导航版；译名不作为关联键。
- `text_dump.py`：导出全部文本到 `texts_0000.txt`。
- `peek.py`：查看表内容。
- `il2dis.py` / `rva_index.py` / `types_index.py`：反汇编和索引，用于追踪 `*SheetLoader.LoadRow` 的读取顺序。

从提取工作区根目录运行：

```powershell
cd _tools/blob_sheet
python export_costume.py
python expand.py
cd ../../fashion_audit
python localize.py
```

CSV/JSON 输出到 `_tools/costume_tables/`。本次按目标表修正了两张配方 CSV 中的 50 个 `@ref`（时装 37 个、其他配方 13 个），原始 ID 和数值未变。重建后需核对 `fashion_audit/时装与装备配置_中文导航版.xlsx`，再更新仓库 `Doc/` 中的同名副本。

概率与机制参考（粉丝站转载和攻略，非官方原页）：

- <https://mabinogimobile.nipponhashi.com/odds/>
- <https://mabinogimobile.nipponhashi.com/guides/fashion-synthesis-traps/>
- <https://mabinogimobile.nipponhashi.com/guides/fashion-ascension-odds/>
- <https://mabinogimobile.nipponhashi.com/ko/oddsdb/>

这些站点不是官方站，数值请以游戏内"機率"按钮或 NEXON NOW 原页为准。
