---
name: lq-characters
description: 检查 LQ_Mobile 的 Infant 角色重建、服装、怪物模型及动画预览。
---

以含 ProjectSettings/ProjectVersion.txt 的 LQ_Mobile 为根目录。从外层工作区进入 LQMobile_Unity/LQ_Mobile，先读 AGENTS.md。需要连接编辑器时运行 `npx.cmd --yes uloop-cli@2.2.0 get-version --project-path "$PWD"` 核对目标。

在 Assets/Characters/Infant 区分 Generated 总览与 Reconstructed 男女场景，沿 InfantCharacterCatalog、预览控制器和构建器核对部件。怪物按 Monsters/<种类>/Scenes 找预览，并核对 MonsterPreviewBuilder 的对应菜单。

检查骨骼根节点、蒙皮网格、材质槽、Animator Controller 和动画曲线路径。对照同一动作的静止与播放帧，区分模型缺失和动画隐藏。单个预览检查避免触发全量重建或截图。

注明实际验证范围，区分静态检查、编辑器观察和未验证项。
