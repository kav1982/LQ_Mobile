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
    /// Browse imported class FX by class / talent and preview one at a time in
    /// Assets/FX/Scene/FX_Previewer.unity. Particles and Animators are driven in Edit mode;
    /// the Scene view and the scene camera are framed from the FX's simulated bounds.
    /// </summary>
    public sealed class FXClassPreviewerWindow : EditorWindow
    {
        const string CharRoot = "Assets/FX/1_effect/character";
        const string ScenePath = "Assets/FX/Scene/FX_Previewer.unity";
        const string InstancePrefix = "[FXPreview] ";
        const string SharedLabel = "系通用";
        const string UIListPath = "Assets/FX/Editor/FXPreviewUIList.txt";
        const string UIGroupLabel = "UI 动效";
        const float HeadHeight = 2.2f;
        const float LoopCycle = 5f;
        const float MaxCycle = 10f;
        const float SampleStep = 0.1f;

        static readonly (string label, string root)[] GroupDefs =
        {
            ("0 Common", CharRoot + "/0_common"),
            ("1 Warrior", CharRoot + "/class/1_warrior"),
            ("2 Rogue", CharRoot + "/class/2_rogue"),
            ("3 Archer", CharRoot + "/class/3_archer"),
            ("4 Mage", CharRoot + "/class/4_mage"),
            ("5 Healer", CharRoot + "/class/5_healer"),
            ("6 Bard", CharRoot + "/class/6_bard"),
        };

        sealed class Node
        {
            public string Label;
            public List<string> Paths = new List<string>();
        }

        sealed class Group
        {
            public string Label;
            public bool Expanded;
            public List<Node> Nodes = new List<Node>();
            public int Count => Nodes.Sum(n => n.Paths.Count);
        }

        List<Group> _groups;
        HashSet<string> _uiPaths = new HashSet<string>();
        Node _node;
        int _index = -1;
        Vector2 _treeScroll, _listScroll;

        GameObject _instance;
        string _currentPath;
        ParticleSystem[] _roots = Array.Empty<ParticleSystem>();
        Animator[] _animators = Array.Empty<Animator>();
        float _cycle;
        double _start, _last;
        Bounds _bounds;
        bool _groundVisible;

        [MenuItem("MMN/FX/Class FX Previewer")]
        static void Open() => GetWindow<FXClassPreviewerWindow>("Class FX Previewer");

        void OnEnable()
        {
            Scan();
            EditorApplication.update += Tick;
        }

        void OnDisable()
        {
            EditorApplication.update -= Tick;
            ClearInstance();
        }

        // ---------- data ----------

        void Scan()
        {
            var expanded = new HashSet<string>(_groups?.Where(g => g.Expanded).Select(g => g.Label) ?? Enumerable.Empty<string>());
            string selectedKey = _groups?.SelectMany(g => g.Nodes.Select(n => (g, n))).Where(x => x.n == _node)
                .Select(x => x.g.Label + "/" + x.n.Label).FirstOrDefault();
            _uiPaths = LoadUIList();
            var uiPaths = new List<string>();

            _groups = new List<Group>();
            foreach (var (label, root) in GroupDefs)
            {
                var group = new Group { Label = label, Expanded = expanded.Contains(label) };
                _groups.Add(group);
                if (!AssetDatabase.IsValidFolder(root))
                    continue;

                var paths = AssetDatabase.FindAssets("t:Prefab", new[] { root })
                    .Select(AssetDatabase.GUIDToAssetPath)
                    .Where(p => p.EndsWith(".prefab", StringComparison.OrdinalIgnoreCase))
                    .Where(p =>
                    {
                        string n = Path.GetFileNameWithoutExtension(p);
                        return !n.EndsWith("_lod1", StringComparison.Ordinal) && !n.EndsWith("_lod2", StringComparison.Ordinal);
                    })
                    .Distinct()
                    .ToList();
                uiPaths.AddRange(paths.Where(_uiPaths.Contains));

                var byFolder = paths
                    .Where(p => !_uiPaths.Contains(p))
                    .GroupBy(p =>
                    {
                        string rel = p.Substring(root.Length + 1);
                        int slash = rel.IndexOf('/');
                        return slash < 0 ? "" : rel.Substring(0, slash);
                    })
                    .ToDictionary(g => g.Key, g => g.OrderBy(Path.GetFileNameWithoutExtension, StringComparer.Ordinal).ToList());

                bool isCommon = root.EndsWith("/0_common", StringComparison.Ordinal);
                if (!isCommon || byFolder.ContainsKey(""))
                    group.Nodes.Add(new Node { Label = SharedLabel, Paths = Get(byFolder, "") });
                var folders = AssetDatabase.GetSubFolders(root).Select(Path.GetFileName);
                if (isCommon)
                    folders = folders.OrderBy(f => f == "hit" ? 0 : f == "buff" ? 1 : 2).ThenBy(f => f, StringComparer.Ordinal);
                else
                    folders = folders.OrderBy(f => f, StringComparer.Ordinal);
                foreach (var folder in folders)
                    group.Nodes.Add(new Node { Label = folder, Paths = Get(byFolder, folder) });
            }

            var ui = new Group { Label = UIGroupLabel, Expanded = expanded.Contains(UIGroupLabel) };
            foreach (var g in uiPaths
                         .GroupBy(p => Path.GetDirectoryName(p).Replace('\\', '/').Substring(CharRoot.Length + 1).Replace("class/", ""))
                         .OrderBy(g => g.Key, StringComparer.Ordinal))
                ui.Nodes.Add(new Node { Label = g.Key, Paths = g.OrderBy(Path.GetFileNameWithoutExtension, StringComparer.Ordinal).ToList() });
            _groups.Add(ui);

            _node = _groups.SelectMany(g => g.Nodes.Select(n => (g, n)))
                .Where(x => x.g.Label + "/" + x.n.Label == selectedKey)
                .Select(x => x.n).FirstOrDefault();
            _index = _node != null && _currentPath != null ? _node.Paths.IndexOf(_currentPath) : -1;
        }

        static List<string> Get(Dictionary<string, List<string>> map, string key) =>
            map.TryGetValue(key, out var list) ? list : new List<string>();

        static HashSet<string> LoadUIList()
        {
            if (!File.Exists(UIListPath))
                return new HashSet<string>();
            return new HashSet<string>(File.ReadAllLines(UIListPath)
                .Select(l => l.Trim())
                .Where(l => l.Length > 0 && !l.StartsWith("#", StringComparison.Ordinal)));
        }

        void ToggleUIMark()
        {
            var list = LoadUIList();
            bool nowUI = list.Add(_currentPath);
            if (!nowUI)
                list.Remove(_currentPath);
            File.WriteAllLines(UIListPath, list.OrderBy(p => p, StringComparer.Ordinal));
            AssetDatabase.ImportAsset(UIListPath);
            Scan();

            if (_instance != null)
            {
                float y = nowUI ? HeadHeight : 0f;
                float delta = y - _instance.transform.position.y;
                _instance.transform.position = new Vector3(0f, y, 0f);
                _bounds.center += Vector3.up * delta;
                Frame();
            }
        }

        // ---------- UI ----------

        void OnGUI()
        {
            HandleKeys();

            using (new EditorGUILayout.HorizontalScope(EditorStyles.toolbar))
            {
                if (GUILayout.Button("刷新列表", EditorStyles.toolbarButton, GUILayout.Width(70)))
                    Scan();
                GUILayout.FlexibleSpace();
            }

            using (new EditorGUILayout.HorizontalScope(GUILayout.ExpandHeight(true)))
            {
                DrawTree();
                DrawList();
            }

            DrawFooter();
        }

        void DrawTree()
        {
            using (var scroll = new EditorGUILayout.ScrollViewScope(_treeScroll, EditorStyles.helpBox, GUILayout.Width(220)))
            {
                _treeScroll = scroll.scrollPosition;
                foreach (var group in _groups)
                {
                    group.Expanded = EditorGUILayout.Foldout(group.Expanded, $"{group.Label} ({group.Count})", true);
                    if (!group.Expanded)
                        continue;
                    foreach (var node in group.Nodes)
                    {
                        using (new EditorGUI.DisabledScope(node.Paths.Count == 0))
                        using (new EditorGUILayout.HorizontalScope())
                        {
                            GUILayout.Space(16);
                            bool selected = node == _node;
                            if (GUILayout.Toggle(selected, $"{node.Label} ({node.Paths.Count})", "Button") && !selected)
                            {
                                _node = node;
                                _index = -1;
                                _listScroll = Vector2.zero;
                            }
                        }
                    }
                }
            }
        }

        void DrawList()
        {
            using (var scroll = new EditorGUILayout.ScrollViewScope(_listScroll, EditorStyles.helpBox))
            {
                _listScroll = scroll.scrollPosition;
                if (_node == null)
                {
                    EditorGUILayout.LabelField("在左侧选择职业 / 天赋");
                    return;
                }
                for (int i = 0; i < _node.Paths.Count; i++)
                {
                    string name = Path.GetFileNameWithoutExtension(_node.Paths[i]);
                    bool selected = i == _index;
                    if (GUILayout.Toggle(selected, name, EditorStyles.miniButton) && !selected)
                        Select(i);
                }
            }
        }

        void DrawFooter()
        {
            using (new EditorGUILayout.VerticalScope(EditorStyles.helpBox))
            {
                using (new EditorGUILayout.HorizontalScope())
                {
                    string current = _instance != null ? _instance.name.Substring(InstancePrefix.Length) : "（未选择）";
                    EditorGUILayout.LabelField(current, EditorStyles.boldLabel);
                    if (_instance != null)
                        EditorGUILayout.LabelField($"{(EditorApplication.timeSinceStartup - _start):F1} / {_cycle:F1}s", GUILayout.Width(80));
                }
                using (new EditorGUILayout.HorizontalScope())
                using (new EditorGUI.DisabledScope(_instance == null))
                {
                    if (GUILayout.Button("重播", GUILayout.Width(60)))
                        Restart();
                    if (GUILayout.Button("重新对准相机", GUILayout.Width(100)))
                        Frame();
                    if (GUILayout.Button("在 Project 中定位", GUILayout.Width(110)))
                        EditorGUIUtility.PingObject(AssetDatabase.LoadAssetAtPath<GameObject>(_currentPath));
                    bool isUI = _currentPath != null && _uiPaths.Contains(_currentPath);
                    if (GUILayout.Button(isUI ? "取消 UI 标记" : "标为 UI 动效", GUILayout.Width(100)))
                        ToggleUIMark();
                    bool ground = GUILayout.Toggle(_groundVisible, "显示地板", GUILayout.Width(80));
                    if (ground != _groundVisible)
                        SetGround(ground);
                    GUILayout.FlexibleSpace();
                }
            }
        }

        void HandleKeys()
        {
            var e = Event.current;
            if (e.type != EventType.KeyDown || _node == null || _node.Paths.Count == 0)
                return;
            int step = e.keyCode == KeyCode.DownArrow ? 1 : e.keyCode == KeyCode.UpArrow ? -1 : 0;
            if (step == 0)
                return;
            Select(Mathf.Clamp(_index + step, 0, _node.Paths.Count - 1));
            e.Use();
        }

        // ---------- preview ----------

        void Select(int index)
        {
            if (!EnsureScene())
                return;
            var prefab = AssetDatabase.LoadAssetAtPath<GameObject>(_node.Paths[index]);
            if (prefab == null)
            {
                Debug.LogWarning("[FX] previewer missing " + _node.Paths[index]);
                return;
            }
            _index = index;
            _currentPath = _node.Paths[index];
            ClearInstance();

            _instance = (GameObject)PrefabUtility.InstantiatePrefab(prefab);
            _instance.name = InstancePrefix + prefab.name;
            float y = _uiPaths.Contains(_currentPath) ? HeadHeight : 0f;
            _instance.transform.SetPositionAndRotation(new Vector3(0f, y, 0f), Quaternion.identity);
            foreach (var t in _instance.GetComponentsInChildren<Transform>(true))
                t.gameObject.hideFlags = HideFlags.DontSave;
            SetGround(_instance.GetComponentsInChildren<Renderer>(true).Any(IsDecal));

            // Only topmost systems: Simulate(withChildren) covers the rest, and driving a
            // sub-emitter directly would make it emit on its own.
            var all = _instance.GetComponentsInChildren<ParticleSystem>(true);
            _roots = all.Where(ps => ps.transform == _instance.transform
                                     || ps.transform.parent.GetComponentInParent<ParticleSystem>(true) == null)
                .ToArray();
            _animators = _instance.GetComponentsInChildren<Animator>(true);
            _cycle = CycleLength(all);

            _bounds = SampleBounds();
            Restart();
            Frame();
            Repaint();
        }

        static float CycleLength(ParticleSystem[] systems)
        {
            if (systems.Length == 0)
                return LoopCycle;
            float cycle = 0f;
            foreach (var ps in systems)
            {
                var main = ps.main;
                if (main.loop)
                    return LoopCycle;
                cycle = Mathf.Max(cycle, main.startDelay.constantMax + main.duration + main.startLifetime.constantMax);
            }
            return Mathf.Clamp(cycle, 1f, MaxCycle);
        }

        Bounds SampleBounds()
        {
            bool has = false;
            var bounds = new Bounds(Vector3.zero, Vector3.zero);
            void Add(Bounds b)
            {
                if (has) bounds.Encapsulate(b);
                else { bounds = b; has = true; }
            }

            // ParticleSystemRenderer.bounds is a loose culling box, so particles are measured one by one.
            var systems = _instance.GetComponentsInChildren<ParticleSystem>(true);
            var others = _instance.GetComponentsInChildren<Renderer>(true).Where(r => !(r is ParticleSystemRenderer)).ToArray();
            var buffer = new ParticleSystem.Particle[256];

            ResetPlayback();
            for (float t = 0f; t <= _cycle; t += SampleStep)
            {
                Advance(SampleStep);
                foreach (var ps in systems)
                {
                    var r = ps.GetComponent<ParticleSystemRenderer>();
                    if (r == null || !r.enabled || !ps.gameObject.activeInHierarchy || ps.particleCount == 0)
                        continue;
                    if (buffer.Length < ps.particleCount)
                        buffer = new ParticleSystem.Particle[ps.particleCount];
                    int count = ps.GetParticles(buffer);
                    var main = ps.main;
                    var space = main.simulationSpace == ParticleSystemSimulationSpace.World ? null
                        : main.simulationSpace == ParticleSystemSimulationSpace.Custom && main.customSimulationSpace != null ? main.customSimulationSpace
                        : ps.transform;
                    bool decal = IsDecal(r);
                    for (int i = 0; i < count; i++)
                    {
                        var pos = space != null ? space.TransformPoint(buffer[i].position) : buffer[i].position;
                        var size = buffer[i].GetCurrentSize3D(ps);
                        float s = Mathf.Max(size.x, size.y, size.z) * MaxScale(ps.transform);
                        Add(new Bounds(pos, new Vector3(s, decal ? 0f : s, s)));
                    }
                }
                foreach (var r in others)
                {
                    if (!r.enabled || !r.gameObject.activeInHierarchy || r.bounds.size == Vector3.zero)
                        continue;
                    var b = r.bounds;
                    Add(IsDecal(r) ? new Bounds(b.center, new Vector3(b.size.x, 0f, b.size.z)) : b);
                }
            }
            return has ? bounds : new Bounds(Vector3.up, Vector3.one * 2f);
        }

        // Decal projection boxes are tall, but what shows is a flat footprint on the ground.
        static bool IsDecal(Renderer r) =>
            r.sharedMaterials.Any(m => m != null && m.shader != null
                                       && m.shader.name.IndexOf("Decal", StringComparison.OrdinalIgnoreCase) >= 0);

        static float MaxScale(Transform t)
        {
            var s = t.lossyScale;
            return Mathf.Max(Mathf.Abs(s.x), Mathf.Abs(s.y), Mathf.Abs(s.z));
        }

        void ResetPlayback()
        {
            foreach (var ps in _roots)
                ps.Simulate(0f, true, true, false);
            foreach (var a in _animators)
            {
                a.Rebind();
                a.Update(0f);
            }
        }

        void Advance(float dt)
        {
            foreach (var ps in _roots)
                ps.Simulate(dt, true, false, false);
            foreach (var a in _animators)
                a.Update(dt);
        }

        void Restart()
        {
            ResetPlayback();
            _start = _last = EditorApplication.timeSinceStartup;
        }

        void Tick()
        {
            if (_instance == null)
                return;
            double now = EditorApplication.timeSinceStartup;
            if (now - _start >= _cycle)
            {
                Restart();
            }
            else
            {
                Advance((float)(now - _last));
                _last = now;
            }
            SceneView.RepaintAll();
            EditorApplication.QueuePlayerLoopUpdate();
            Repaint();
        }

        void Frame()
        {
            var size = _bounds.size;
            float horizontal = Mathf.Max(size.x, size.z, 0.01f);
            float ratio = size.y / horizontal;
            float pitch = ratio < 0.3f ? 60f : ratio > 1.5f ? 15f : 30f;
            var rotation = Quaternion.Euler(pitch, 225f, 0f);
            float radius = Mathf.Max(_bounds.extents.magnitude, 0.5f);

            var sv = SceneView.lastActiveSceneView;
            if (sv != null)
            {
                sv.in2DMode = false;
                sv.LookAt(_bounds.center, rotation, radius, false, true);
            }

            var cam = FindPreviewCamera();
            if (cam != null)
            {
                float distance = radius / Mathf.Sin(cam.fieldOfView * 0.5f * Mathf.Deg2Rad) * 1.05f;
                cam.transform.SetPositionAndRotation(_bounds.center - rotation * Vector3.forward * distance, rotation);
            }
        }

        static Camera FindPreviewCamera()
        {
            var scene = EditorSceneManager.GetActiveScene();
            foreach (var go in scene.GetRootGameObjects())
                if (go.TryGetComponent<Camera>(out var cam))
                    return cam;
            return null;
        }

        // Toggles the renderer instead of the GameObject so the saved scene is not dirtied.
        void SetGround(bool visible)
        {
            _groundVisible = visible;
            foreach (var go in EditorSceneManager.GetActiveScene().GetRootGameObjects())
                if (go.name == "Ground" && go.TryGetComponent<MeshRenderer>(out var mr))
                    mr.enabled = visible;
            SceneView.RepaintAll();
        }

        void ClearInstance()
        {
            if (_instance != null)
                DestroyImmediate(_instance);
            _instance = null;
            _roots = Array.Empty<ParticleSystem>();
            _animators = Array.Empty<Animator>();

            // Leftovers from before a domain reload.
            var scene = EditorSceneManager.GetActiveScene();
            if (!scene.IsValid())
                return;
            foreach (var go in scene.GetRootGameObjects())
                if (go.name.StartsWith(InstancePrefix, StringComparison.Ordinal))
                    DestroyImmediate(go);
        }

        // ---------- scene ----------

        static bool EnsureScene()
        {
            var active = EditorSceneManager.GetActiveScene();
            if (active.path == ScenePath && EditorSceneManager.sceneCount == 1)
                return true;
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo())
                return false;
            if (File.Exists(ScenePath))
            {
                EditorSceneManager.OpenScene(ScenePath, OpenSceneMode.Single);
                return true;
            }
            return CreateScene();
        }

        static bool CreateScene()
        {
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var camGo = new GameObject("PreviewCamera");
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.04f, 0.05f, 0.07f, 1f);
            cam.fieldOfView = 55f;
            cam.nearClipPlane = 0.05f;
            cam.farClipPlane = 2000f;
            camGo.AddComponent<AudioListener>();

            var lightGo = new GameObject("PreviewLight");
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.6f;
            lightGo.transform.rotation = Quaternion.Euler(50f, 145f, 0f);

            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(0.28f, 0.30f, 0.34f);

            var ground = GameObject.CreatePrimitive(PrimitiveType.Plane);
            ground.name = "Ground";
            ground.transform.localScale = new Vector3(4f, 1f, 4f);
            DestroyImmediate(ground.GetComponent<Collider>());
            var shader = Shader.Find("Universal Render Pipeline/Unlit");
            if (shader != null)
            {
                var mat = new Material(shader) { name = "PreviewGround" };
                mat.SetColor("_BaseColor", new Color(0.09f, 0.10f, 0.12f, 1f));
                ground.GetComponent<MeshRenderer>().sharedMaterial = mat;
            }
            ground.GetComponent<MeshRenderer>().shadowCastingMode = ShadowCastingMode.Off;

            if (!EditorSceneManager.SaveScene(scene, ScenePath))
            {
                Debug.LogError("[FX] failed to save " + ScenePath);
                return false;
            }
            return true;
        }
    }
}
