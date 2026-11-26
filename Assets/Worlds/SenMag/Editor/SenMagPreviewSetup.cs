using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.SceneManagement;

namespace SenMag.Editor
{
    public static class SenMagPreviewSetup
    {
        static readonly string[] CategoryOrder =
        {
            "Entrance", "Ruins", "Grave", "TrollCamp", "Barrens", "Facility", "Water", "Other"
        };

        [MenuItem("Tools/SenMag/2. Build Overview Grid")]
        public static void BuildScene()
        {
            var grouped = new Dictionary<string, List<GameObject>>(StringComparer.OrdinalIgnoreCase);
            AddPrefabs("Assets/Worlds/SenMag/Prefabs", grouped);

            int total = grouped.Sum(kv => kv.Value.Count);
            if (total == 0)
            {
                Debug.LogError("[SenMag] no object prefabs - run 'Tools/SenMag/1. Import Scene Assets' first");
                return;
            }
            foreach (var list in grouped.Values)
                list.Sort((a, b) => string.CompareOrdinal(a.name, b.name));

            EditorSceneManager.SaveOpenScenes();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var lightGo = new GameObject("Directional Light");
            SceneManager.MoveGameObjectToScene(lightGo, scene);
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.color = new Color(1.0f, 0.96f, 0.90f);
            light.intensity = 1.6f;
            light.shadows = LightShadows.Soft;
            lightGo.transform.rotation = Quaternion.Euler(45f, -35f, 0f);

            RenderSettings.fog = false;
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(0.76f, 0.80f, 0.86f);
            RenderSettings.ambientEquatorColor = new Color(0.58f, 0.56f, 0.52f);
            RenderSettings.ambientGroundColor = new Color(0.40f, 0.37f, 0.33f);

            var root = new GameObject("SenMag_Objects");
            SceneManager.MoveGameObjectToScene(root, scene);

            float z = 0f;
            float maxX = 0f;
            float mainMaxX = 0f;
            float mainMaxZ = 0f;
            int placed = 0;
            const float gap = 6f;
            const float maxRowWidth = 140f;

            foreach (var cat in CategoryOrder.Concat(grouped.Keys.Where(k =>
                         !CategoryOrder.Contains(k, StringComparer.OrdinalIgnoreCase))))
            {
                if (!grouped.TryGetValue(cat, out var list) || list.Count == 0) continue;

                var row = new GameObject(cat);
                row.transform.SetParent(root.transform, false);

                float x = 0f;
                float rowDepth = 0f;
                foreach (var p in list)
                {
                    var inst = (GameObject)PrefabUtility.InstantiatePrefab(p);
                    inst.transform.SetParent(row.transform, true);
                    HideLodAndBlockers(inst);
                    ClampParticles(inst);
                    var b = Encapsulate(inst);
                    float sx = Mathf.Max(3f, b.size.x) + gap;
                    float sz = Mathf.Max(3f, b.size.z) + gap;

                    if (x > 0f && x + sx > maxRowWidth)
                    {
                        maxX = Mathf.Max(maxX, x);
                        if (!string.Equals(cat, "Water", StringComparison.OrdinalIgnoreCase))
                            mainMaxX = Mathf.Max(mainMaxX, x);
                        z += rowDepth + gap;
                        x = 0f;
                        rowDepth = 0f;
                    }

                    inst.transform.position = new Vector3(
                        x + b.size.x * 0.5f - b.center.x,
                        -b.min.y,
                        z + b.size.z * 0.5f - b.center.z);
                    x += sx;
                    rowDepth = Mathf.Max(rowDepth, sz);
                    placed++;
                }

                maxX = Mathf.Max(maxX, x);
                z += rowDepth + gap * 1.5f;
                if (!string.Equals(cat, "Water", StringComparison.OrdinalIgnoreCase))
                {
                    mainMaxX = Mathf.Max(mainMaxX, x);
                    mainMaxZ = z;
                }
            }

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Ground";
            SceneManager.MoveGameObjectToScene(ground, scene);
            float span = Mathf.Max(maxX, z, 40f);
            ground.transform.position = new Vector3(maxX * 0.5f, -0.02f, z * 0.5f);
            ground.transform.localScale = new Vector3(Mathf.Max(8f, span / 8f), 1f, Mathf.Max(8f, span / 8f));
            var gmat = new Material(Shader.Find("Universal Render Pipeline/Lit") ?? Shader.Find("Standard"));
            gmat.color = new Color(0.68f, 0.64f, 0.56f);
            ground.GetComponent<MeshRenderer>().sharedMaterial = gmat;

            var camGo = new GameObject("Main Camera");
            SceneManager.MoveGameObjectToScene(camGo, scene);
            camGo.tag = "MainCamera";
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.58f, 0.66f, 0.76f);
            cam.allowHDR = true;
            cam.nearClipPlane = 0.3f;
            cam.farClipPlane = 3000f;
            cam.fieldOfView = 42f;
            camGo.AddComponent<AudioListener>();

            float focusX = mainMaxX > 1f ? mainMaxX : maxX;
            float focusZ = mainMaxZ > 1f ? mainMaxZ : z;
            var center = new Vector3(focusX * 0.5f, 1.5f, focusZ * 0.48f);
            float dist = Mathf.Max(focusX, focusZ) * 0.68f;
            camGo.transform.position = center + new Vector3(0f, dist * 0.68f, -dist * 0.78f);
            camGo.transform.LookAt(center);

            if (!AssetDatabase.IsValidFolder("Assets/Worlds/SenMag/Scenes"))
                AssetDatabase.CreateFolder("Assets/Worlds/SenMag", "Scenes");

            string scenePath = "Assets/Worlds/SenMag/Scenes/SenMag_Preview.unity";
            if (!EditorSceneManager.SaveScene(scene, scenePath))
            {
                Debug.LogError("[SenMag] failed to save " + scenePath);
                return;
            }
            Debug.Log($"[SenMag] overview grid {placed} objects -> {scenePath}");
        }

        static void AddPrefabs(string folder, Dictionary<string, List<GameObject>> grouped)
        {
            if (!AssetDatabase.IsValidFolder(folder)) return;
            foreach (var guid in AssetDatabase.FindAssets("t:Prefab", new[] { folder }))
            {
                var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(AssetDatabase.GUIDToAssetPath(guid));
                if (prefab == null) continue;
                if (prefab.GetComponentsInChildren<Renderer>(true).Length == 0) continue;
                string cat = CategoryOf(prefab.name);
                if (!grouped.TryGetValue(cat, out var list))
                {
                    list = new List<GameObject>();
                    grouped[cat] = list;
                }
                if (list.Any(p => p.name == prefab.name)) continue;
                list.Add(prefab);
            }
        }

        static void HideLodAndBlockers(GameObject inst)
        {
            foreach (var t in inst.GetComponentsInChildren<Transform>(true))
            {
                string n = t.name;
                if (n.IndexOf("LOD1", StringComparison.OrdinalIgnoreCase) >= 0
                    || n.IndexOf("LOD2", StringComparison.OrdinalIgnoreCase) >= 0
                    || n.IndexOf("CameraBlocking", StringComparison.OrdinalIgnoreCase) >= 0
                    || n.IndexOf("DecalLight", StringComparison.OrdinalIgnoreCase) >= 0
                    || n.IndexOf("LightProp", StringComparison.OrdinalIgnoreCase) >= 0)
                    t.gameObject.SetActive(false);
            }
        }

        static void ClampParticles(GameObject inst)
        {
            foreach (var ps in inst.GetComponentsInChildren<ParticleSystem>(true))
            {
                var pr = ps.GetComponent<ParticleSystemRenderer>();
                if (pr != null && pr.maxParticleSize > 0.5f)
                    pr.maxParticleSize = 0.5f;
            }
        }

        static string CategoryOf(string name)
        {
            string n = name.ToLowerInvariant();
            if (n.Contains("water"))
                return "Water";
            if (n.Contains("entrance"))
                return "Entrance";
            if (n.Contains("ruins") || n.Contains("stonetower") || n.Contains("stonestair") || n.Contains("stonepile"))
                return "Ruins";
            if (n.Contains("grave") || n.Contains("tombstone"))
                return "Grave";
            if (n.Contains("troll") || n.Contains("tent"))
                return "TrollCamp";
            if (n.Contains("barrens"))
                return "Barrens";
            if (n.Contains("elevator") || n.Contains("fence") || n.Contains("signboard") || n.Contains("condor") || n.Contains("godlay"))
                return "Facility";
            return "Other";
        }

        static Bounds Encapsulate(GameObject go)
        {
            var rs = go.GetComponentsInChildren<MeshRenderer>(true)
                .Where(r => r.gameObject.activeInHierarchy && r.GetComponent<ParticleSystem>() == null)
                .ToList();
            if (rs.Count == 0)
            {
                rs = go.GetComponentsInChildren<MeshRenderer>(true)
                    .Where(r => r.GetComponent<ParticleSystem>() == null)
                    .ToList();
            }
            if (rs.Count == 0) return new Bounds(go.transform.position, Vector3.one * 4f);

            var centers = rs.Select(r => r.bounds.center).OrderBy(c => c.x + c.z).ToList();
            var mid = centers[centers.Count / 2];
            Bounds? b = null;
            foreach (var r in rs)
            {
                if ((r.bounds.center - mid).sqrMagnitude > 50f * 50f) continue;
                if (Mathf.Max(r.bounds.size.x, r.bounds.size.z) > 180f) continue;
                if (b == null) b = r.bounds;
                else
                {
                    var t = b.Value;
                    t.Encapsulate(r.bounds);
                    b = t;
                }
            }
            return b ?? rs[0].bounds;
        }
    }
}
