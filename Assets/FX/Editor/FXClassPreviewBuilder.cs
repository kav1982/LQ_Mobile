using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;

namespace FX.Editor
{
    /// <summary>
    /// Builds one grid preview scene per folder of imported class FX prefabs
    /// (class root and each talent folder; hit / buff for 0_common) under
    /// Assets/FX/Scene/FX_Preview/&lt;class&gt;/. LOD variants are skipped.
    /// FXAutoReplay on the scene root replays the one-shot FX in Play mode.
    /// </summary>
    public static class FXClassPreviewBuilder
    {
        const string CharRoot = "Assets/FX/1_effect/character";
        const string SceneRoot = "Assets/FX/Scene/FX_Preview";
        const string Menu = "MMN/FX/2d. Build Class Preview Scene/";
        const int Columns = 12;
        const float Spacing = 6f;
        const float LabelHeight = 2.5f;

        [MenuItem(Menu + "0 Common")] static void BuildCommon() => Build("0 Common", "0_common", CharRoot + "/0_common");
        [MenuItem(Menu + "1 Warrior")] static void BuildWarrior() => BuildClass("1 Warrior", "1_warrior");
        [MenuItem(Menu + "2 Rogue")] static void BuildRogue() => BuildClass("2 Rogue", "2_rogue");
        [MenuItem(Menu + "3 Archer")] static void BuildArcher() => BuildClass("3 Archer", "3_archer");
        [MenuItem(Menu + "4 Mage")] static void BuildMage() => BuildClass("4 Mage", "4_mage");
        [MenuItem(Menu + "5 Healer")] static void BuildHealer() => BuildClass("5 Healer", "5_healer");
        [MenuItem(Menu + "6 Bard")] static void BuildBard() => BuildClass("6 Bard", "6_bard");

        static void BuildClass(string label, string key) => Build(label, key, CharRoot + "/class/" + key);

        static void Build(string label, string key, string root)
        {
            var groups = Scan(root);
            if (groups.Count == 0)
            {
                Debug.LogWarning($"[FX] no prefabs under {root}; run MMN/FX/2. Import Class FX/{label} first");
                return;
            }

            EditorSceneManager.SaveOpenScenes();
            string outDir = SceneRoot + "/" + key;
            Directory.CreateDirectory(outDir);

            var report = new List<string>();
            int total = 0;
            foreach (var group in groups)
            {
                string name = group.Key.Length == 0 ? "_root" : group.Key.Replace('/', '_');
                string band = group.Key.Length == 0 ? key : group.Key;
                string scenePath = $"{outDir}/{name}.unity";
                if (!BuildScene(scenePath, band, group.Value))
                    return;
                report.Add($"{name}={group.Value.Count}");
                total += group.Value.Count;
            }
            Debug.Log($"[FX] class preview {key}: scenes={groups.Count} fx={total} ({string.Join(", ", report)}) -> {outDir}");
        }

        /// <summary>Non-LOD prefabs grouped by parent folder relative to root; root folder first.</summary>
        static List<KeyValuePair<string, List<string>>> Scan(string root)
        {
            var result = new List<KeyValuePair<string, List<string>>>();
            if (!AssetDatabase.IsValidFolder(root))
                return result;

            var paths = AssetDatabase.FindAssets("t:Prefab", new[] { root })
                .Select(AssetDatabase.GUIDToAssetPath)
                .Where(p => p.EndsWith(".prefab", StringComparison.OrdinalIgnoreCase))
                .Where(p =>
                {
                    string n = Path.GetFileNameWithoutExtension(p);
                    return !n.EndsWith("_lod1", StringComparison.Ordinal) && !n.EndsWith("_lod2", StringComparison.Ordinal);
                })
                .Distinct();

            return paths
                .GroupBy(p =>
                {
                    string dir = Path.GetDirectoryName(p).Replace('\\', '/');
                    return dir.Length > root.Length ? dir.Substring(root.Length + 1) : "";
                })
                .OrderBy(g => g.Key, StringComparer.Ordinal)
                .Select(g => new KeyValuePair<string, List<string>>(
                    g.Key,
                    g.OrderBy(p => Path.GetFileNameWithoutExtension(p), StringComparer.Ordinal).ToList()))
                .ToList();
        }

        static bool BuildScene(string scenePath, string band, List<string> paths)
        {
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var camGo = new GameObject("PreviewCamera");
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.04f, 0.05f, 0.07f, 1f);
            cam.fieldOfView = 55f;
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 2000f;
            camGo.AddComponent<AudioListener>();

            var lightGo = new GameObject("PreviewLight");
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.6f;
            lightGo.transform.rotation = Quaternion.Euler(50f, 145f, 0f);

            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.28f, 0.30f, 0.34f);

            var root = new GameObject($"{band} ({paths.Count})");
            root.AddComponent<FXAutoReplay>();
            var labels = new GameObject("Labels").transform;

            int cols = Mathf.Min(Columns, paths.Count);
            int rows = (paths.Count + Columns - 1) / Columns;
            var textMeshes = new List<Transform>();

            for (int i = 0; i < paths.Count; i++)
            {
                var pos = new Vector3((i % Columns) * Spacing, 0f, (i / Columns) * Spacing);
                var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(paths[i]);
                if (prefab == null)
                {
                    Debug.LogWarning("[FX] preview missing " + paths[i]);
                    continue;
                }
                var go = (GameObject)PrefabUtility.InstantiatePrefab(prefab, root.transform);
                go.transform.localPosition = pos;
                textMeshes.Add(AddLabel(labels, prefab.name, pos + Vector3.up * LabelHeight, 32, 0.06f));
            }

            float width = (cols - 1) * Spacing;
            float depth = (rows - 1) * Spacing;
            textMeshes.Add(AddLabel(labels, band, new Vector3(width * 0.5f, LabelHeight, -Spacing), 64, 0.25f));

            var center = new Vector3(width * 0.5f, 0f, depth * 0.5f);
            float span = Mathf.Max(width, depth, Spacing);
            camGo.transform.position = center + new Vector3(0f, span * 0.85f, -span * 0.95f);
            camGo.transform.rotation = Quaternion.LookRotation(center - camGo.transform.position, Vector3.up);
            foreach (var t in textMeshes)
                t.rotation = camGo.transform.rotation;

            EditorSceneManager.MarkSceneDirty(scene);
            if (!EditorSceneManager.SaveScene(scene, scenePath))
            {
                Debug.LogError("[FX] failed to save " + scenePath);
                return false;
            }
            return true;
        }

        static Transform AddLabel(Transform parent, string text, Vector3 position, int fontSize, float characterSize)
        {
            var go = new GameObject(text);
            go.transform.SetParent(parent, false);
            go.transform.localPosition = position;
            var tm = go.AddComponent<TextMesh>();
            var font = Resources.GetBuiltinResource<Font>("LegacyRuntime.ttf");
            if (font != null)
            {
                tm.font = font;
                go.GetComponent<MeshRenderer>().sharedMaterial = font.material;
            }
            tm.text = text;
            tm.fontSize = fontSize;
            tm.characterSize = characterSize;
            tm.anchor = TextAnchor.LowerCenter;
            tm.alignment = TextAlignment.Center;
            tm.color = new Color(0.92f, 0.92f, 0.92f, 1f);
            var mr = go.GetComponent<MeshRenderer>();
            mr.shadowCastingMode = ShadowCastingMode.Off;
            mr.receiveShadows = false;
            return go.transform;
        }
    }
}
