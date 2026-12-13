---
name: lq-fx
description: 检查 LQ_Mobile 职业技能和环境 FX 导入、粒子播放、材质动画与特效预览。
---

以含 ProjectSettings/ProjectVersion.txt 的 LQ_Mobile 为根目录。从外层工作区进入 LQMobile_Unity/LQ_Mobile，先读 AGENTS.md。需要连接编辑器时运行 `npx.cmd --yes uloop-cli@2.2.0 get-version --project-path "$PWD"` 核对目标。

查 Doc/fx-class-preview-tool.md 和 Assets/FX/Editor/FXClassPreviewerWindow.cs，使用 MMN/FX/Class FX Previewer 定位职业和技能。区分 Assets/FX/Scene 下现有场景与需要生成的场景。

从 FXImporter 追踪源数据到 Prefab，检查粒子生命周期、FXAutoReplay、材质曲线目标组件、m_IsActive 和 Animator 相对路径。对比首帧、峰值和结束帧。缺失 Shader 对照 Doc/fx-class-missing-shaders.md 与当前材质引用，记录具体资源路径及失败阶段。

注明实际验证范围，区分静态检查、编辑器观察和未验证项。
