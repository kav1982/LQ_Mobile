---
name: lq-worlds
description: 检查 LQ_Mobile 地图、地下城导入结果和预览场景，定位地形、植被或水面异常。
---

以含 ProjectSettings/ProjectVersion.txt 的 LQ_Mobile 为根目录。从外层工作区进入 LQMobile_Unity/LQ_Mobile，先读 AGENTS.md。需要连接编辑器时运行 `npx.cmd --yes uloop-cli@2.2.0 get-version --project-path "$PWD"` 核对目标。

从 Assets/Worlds 下按地图查找 .unity、Importer 和 PreviewSetup。区分 CloudWilderness_World 与 Preview，核对实际场景路径和相机。地下城另查 Assets/DungeonImport/Editor/DungeonPackImporter.cs。

核对导入器输入、生成目录、实例数量和丢失引用。草地查 CloudWildernessGpuGrass，海面查 PlanarReflections 与相机层。先用已有场景复现，只有请求重建时才执行对应地图菜单，报告受影响的生成文件。

注明实际验证范围，区分静态检查、编辑器观察和未验证项。
