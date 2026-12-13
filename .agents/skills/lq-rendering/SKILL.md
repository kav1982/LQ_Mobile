---
name: lq-rendering
description: 诊断 LQ_Mobile 的 MMN Shader、材质、URP 渲染和后处理显示异常。
---

以含 ProjectSettings/ProjectVersion.txt 的 LQ_Mobile 为根目录。从外层工作区进入 LQMobile_Unity/LQ_Mobile，先读 AGENTS.md。需要连接编辑器时运行 `npx.cmd --yes uloop-cli@2.2.0 get-version --project-path "$PWD"` 核对目标。

沿场景 Renderer → 材质 → Shader GUID 追踪，核对属性、关键字和 Pass。查询 Tools/MMN/Validate Shader Contracts 对应验证器，区分契约错误和编译错误。

核对 GraphicsSettings 与 QualitySettings 的有效管线、相机 Renderer、Renderer Features 和 Volume。后处理用 Assets/MMN/PostProcessing/Scenes/MMN_PostProcessing_Repro.unity 对照。记录同机位、同质量档截图及控制台信息，诊断时避免重新安装 Feature。

注明实际验证范围，区分静态检查、编辑器观察和未验证项。
