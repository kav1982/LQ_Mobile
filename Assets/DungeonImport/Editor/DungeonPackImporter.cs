using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Text;
using TirChonaill.Editor;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;

namespace DungeonImport.Editor
{
    /// <summary>
    /// Generic importer for dungeon packs produced by _re_work/dungeon_extract_lib.py.
    /// Each room ships a Transform hierarchy and is rebuilt as one prefab. Materials may live
    /// in a shared_materials package and are resolved by pathID across the whole dungeon.
    /// </summary>
    public static class DungeonPackImporter
    {
        public static void ImportAll(string dungeon)
        {
            string packRoot = $"Assets/Worlds/{dungeon}/_import_pack";
            string outRoot = $"Assets/Worlds/{dungeon}";
            string catalogPath = packRoot + "/catalog.json";
            if (!File.Exists(catalogPath))
            {
                Debug.LogError($"[{dungeon}] missing {catalogPath} - run extract_{dungeon.ToLowerInvariant()}.py first");
                return;
            }

            foreach (var sub in new[] { "Textures", "Materials", "Meshes", "Prefabs", "Scenes" })
                EnsureFolder(outRoot + "/" + sub);

            var catalog = MiniJson.Deserialize(File.ReadAllText(catalogPath, Encoding.UTF8)) as Dictionary<string, object>;
            var packages = Get<List<object>>(catalog, "packages") ?? new List<object>();

            int totalMesh = 0, totalMat = 0, totalTex = 0, totalNodes = 0;
            var missingShaders = new SortedSet<string>();

            // Rooms share materials across modules, so materials are imported for every package
            // first (shared_materials usually leads the catalog) and then resolved by pathID.
            var manifests = new List<(string id, string dir, Dictionary<string, object> man)>();
            foreach (var po in packages)
            {
                var pkg = po as Dictionary<string, object>;
                if (pkg == null) continue;
                string pkgDir = $"{packRoot}/{Get<string>(pkg, "path")}";
                string manPath = pkgDir + "/package.json";
                if (!File.Exists(manPath))
                {
                    Debug.LogError($"[{dungeon}] missing {manPath}");
                    continue;
                }
                manifests.Add((Get<string>(pkg, "id"), pkgDir,
                    MiniJson.Deserialize(File.ReadAllText(manPath, Encoding.UTF8)) as Dictionary<string, object>));
            }

            // Deliberately not wrapped in StartAssetEditing: copied textures must be loadable
            // within this same call so materials can bind them.
            try
            {
                var matByKey = new Dictionary<string, Material>();
                var matByPathId = new Dictionary<long, Material>();
                var globalTex = new Dictionary<string, Texture2D>(StringComparer.OrdinalIgnoreCase);
                foreach (var (_, dir, man) in manifests)
                {
                    var texMap = ImportTextures(dir, man, outRoot);
                    foreach (var kv in texMap) globalTex[kv.Key] = kv.Value;
                    totalTex += texMap.Count;
                    totalMat += ImportMaterials(dir, man, globalTex, missingShaders, matByKey, matByPathId, outRoot, dungeon);
                }

                foreach (var (id, dir, man) in manifests)
                {
                    // shared_materials is textures/mats only; skip empty hierarchies.
                    if (string.Equals(id, "shared_materials", StringComparison.OrdinalIgnoreCase))
                        continue;
                    var meshByKey = ImportMeshes(dir, man, outRoot, dungeon);
                    totalMesh += meshByKey.Count;
                    totalNodes += BuildRoomPrefab(id, man, meshByKey, matByKey, matByPathId, outRoot, dungeon);
                }
            }
            finally
            {
                AssetDatabase.SaveAssets();
                AssetDatabase.Refresh();
            }

            Debug.Log($"[{dungeon}] imported meshes={totalMesh} materials={totalMat} textures={totalTex} nodes={totalNodes}");
            if (missingShaders.Count > 0)
                Debug.LogWarning($"[{dungeon}] shaders not present in project (mapped to MMN/BG/SimpleLit): "
                                 + string.Join(", ", missingShaders));
            else
                Debug.Log($"[{dungeon}] every material resolved to a shader that exists in the project");
        }

        static Dictionary<string, Texture2D> ImportTextures(string pkgDir, Dictionary<string, object> man, string outRoot)
        {
            var map = new Dictionary<string, Texture2D>(StringComparer.OrdinalIgnoreCase);
            // Prefer the textures/ folder on disk over package.json's list — late-resolved
            // cutout maps (Vine_01, LotusLeaf, …) are often written after the catalog was frozen.
            var names = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
            string texDir = Path.Combine(pkgDir, "textures");
            if (Directory.Exists(texDir))
                foreach (var p in Directory.GetFiles(texDir, "*.png"))
                    names.Add(Path.GetFileName(p));
            foreach (var o in Get<List<object>>(man, "textures") ?? new List<object>())
                if (o is string fn && !string.IsNullOrEmpty(fn))
                    names.Add(fn);

            foreach (var fn in names)
            {
                string src = $"{pkgDir}/textures/{fn}";
                string dst = $"{outRoot}/Textures/{fn}";
                if (!File.Exists(src)) continue;
                if (!File.Exists(dst))
                    File.Copy(src, dst.Replace('/', Path.DirectorySeparatorChar), overwrite: false);
                else
                {
                    // Refresh when the pack PNG is newer (texture resolve after first import).
                    var srcInfo = new FileInfo(src);
                    var dstInfo = new FileInfo(dst.Replace('/', Path.DirectorySeparatorChar));
                    if (srcInfo.LastWriteTimeUtc > dstInfo.LastWriteTimeUtc)
                        File.Copy(src, dstInfo.FullName, overwrite: true);
                }
                AssetDatabase.ImportAsset(dst);

                var ti = AssetImporter.GetAtPath(dst) as TextureImporter;
                if (ti != null)
                {
                    ti.textureType = TextureImporterType.Default;
                    ti.sRGBTexture = true;
                    ti.alphaSource = TextureImporterAlphaSource.FromInput;
                    ti.alphaIsTransparency = true;
                    ti.mipmapEnabled = true;
                    ti.wrapMode = TextureWrapMode.Repeat;
                    ti.filterMode = FilterMode.Bilinear;
                    ti.SaveAndReimport();
                }

                var tex = AssetDatabase.LoadAssetAtPath<Texture2D>(dst);
                if (tex != null) map[Path.GetFileNameWithoutExtension(fn)] = tex;
            }
            return map;
        }

        static int ImportMaterials(string pkgDir, Dictionary<string, object> man,
            Dictionary<string, Texture2D> texMap, SortedSet<string> missingShaders,
            Dictionary<string, Material> byKey, Dictionary<long, Material> byPathId, string outRoot,
            string dungeon = null)
        {
            int count = 0;
            var list = Get<List<object>>(man, "materials") ?? new List<object>();
            foreach (var o in list)
            {
                var entry = o as Dictionary<string, object>;
                if (entry == null) continue;
                string key = Get<string>(entry, "key");
                string file = Get<string>(entry, "file");
                string jsonPath = $"{pkgDir}/materials/{file}";
                if (!File.Exists(jsonPath)) continue;

                var mat = CreateMaterial(jsonPath, texMap, missingShaders, outRoot, dungeon);
                if (mat == null) continue;
                byKey[key] = mat;
                long pid = ToL(entry.TryGetValue("pathID", out var p) ? p : null);
                if (pid != 0) byPathId[pid] = mat;
                count++;
            }
            return count;
        }

        static Shader FindMmnShader(string wanted)
        {
            if (string.IsNullOrEmpty(wanted)) return null;
            foreach (var guid in AssetDatabase.FindAssets("t:Shader", new[] { "Assets/MMN" }))
            {
                string p = AssetDatabase.GUIDToAssetPath(guid);
                var s = AssetDatabase.LoadAssetAtPath<Shader>(p);
                if (s != null && s.name == wanted) return s;
            }
            return Shader.Find(wanted);
        }

        static Material CreateMaterial(string jsonPath, Dictionary<string, Texture2D> texMap,
            SortedSet<string> missingShaders, string outRoot, string dungeon = null)
        {
            var d = MiniJson.Deserialize(File.ReadAllText(jsonPath, Encoding.UTF8)) as Dictionary<string, object>;
            if (d == null) return null;

            string name = Get<string>(d, "name") ?? "material";
            string key = Get<string>(d, "key") ?? name;
            string wanted = Get<string>(d, "shader");

            Shader shader = FindMmnShader(wanted);
            if (shader == null)
            {
                if (!string.IsNullOrEmpty(wanted)) missingShaders.Add(wanted);
                shader = FindMmnShader("MMN/BG/SimpleLit");
            }
            if (shader == null)
            {
                Debug.LogError($"[DungeonImport] no usable shader for {name}");
                return null;
            }

            string path = $"{outRoot}/Materials/{Sanitize(key)}.mat";
            var mat = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (mat == null)
            {
                mat = new Material(shader) { name = name };
                AssetDatabase.CreateAsset(mat, path);
            }
            else
            {
                // A previous import stuffed 2D PNGs into unity_Lightmaps / ShadowMasks
                // (Texture2DArray). Setting the shader then throws and aborts the rest.
                ClearNon2DTextureSlots(mat);
                mat.shader = shader;
            }

            // The dumped property blocks carry leftovers from other shaders, so each value is only
            // applied when this shader declares that name with a compatible type.
            var types = PropertyTypes(shader);
            var texDims = TextureDimensions(shader);

            if (Get<Dictionary<string, object>>(d, "floats") is Dictionary<string, object> floats)
            {
                foreach (var kv in floats)
                    if (types.TryGetValue(kv.Key, out var pt)
                        && (pt == ShaderPropertyType.Float || pt == ShaderPropertyType.Range || pt == ShaderPropertyType.Int))
                        mat.SetFloat(kv.Key, ToF(kv.Value));
                // Original cutout shaders expose `_AlphaClip`; SimpleLit uses `_ALPHATEST`.
                if (ToF(floats.TryGetValue("_AlphaClip", out var ac) ? ac : 0) > 0.5f
                    && mat.HasProperty("_ALPHATEST") && !types.ContainsKey("_AlphaClip"))
                    mat.SetFloat("_ALPHATEST", 1f);
            }

            if (Get<Dictionary<string, object>>(d, "colors") is Dictionary<string, object> colors)
                foreach (var kv in colors)
                {
                    if (!types.TryGetValue(kv.Key, out var pt)) continue;
                    if (pt != ShaderPropertyType.Color && pt != ShaderPropertyType.Vector) continue;
                    var c = ToColor(kv.Value);
                    if (c.HasValue) mat.SetColor(kv.Key, c.Value);
                }

            if (Get<Dictionary<string, object>>(d, "texenvs") is Dictionary<string, object> texenvs)
                foreach (var kv in texenvs)
                {
                    string prop = kv.Key;
                    var te = kv.Value as Dictionary<string, object>;
                    if (te == null) continue;
                    // Dumped leftovers include unity_Lightmaps / ShadowMasks. Those slots are
                    // Texture2DArray on URP; assigning a 2D PNG throws and aborts the rest.
                    if (prop.StartsWith("unity_", StringComparison.Ordinal)) continue;
                    if (!types.TryGetValue(prop, out var pt) || pt != ShaderPropertyType.Texture) continue;
                    if (texDims.TryGetValue(prop, out var dim)
                        && dim != TextureDimension.Tex2D && dim != TextureDimension.Any)
                        continue;

                    var tex = ResolveTexture(te, texMap, name, prop);
                    if (tex != null)
                        mat.SetTexture(prop, tex);
                    else if (IsEmptyTexEnv(te))
                        mat.SetTexture(prop, null);

                    var scale = ToVector2(Get<List<object>>(te, "scale"));
                    var offset = ToVector2(Get<List<object>>(te, "offset"));
                    if (scale.HasValue && scale.Value != Vector2.zero) mat.SetTextureScale(prop, scale.Value);
                    if (offset.HasValue) mat.SetTextureOffset(prop, offset.Value);
                }

            if (mat.HasProperty("_BaseMap") && mat.GetTexture("_BaseMap") == null
                && mat.HasProperty("_MainTex") && mat.GetTexture("_MainTex") != null)
                mat.SetTexture("_BaseMap", mat.GetTexture("_MainTex"));

            ClearNon2DTextureSlots(mat);

            // GreyMaze plaster albedos are nearly flat; the shipped bake is vertex AO, not
            // lightmaps (renderer lightmapIndex is always 65535). A little lambert wrap makes
            // those walls read as volume under the preview sun.
            if (IsPaleGreyMazePreview(dungeon, name))
            {
                if (mat.HasProperty("_ShadowDim") && mat.GetFloat("_ShadowDim") < 0.05f)
                    mat.SetFloat("_ShadowDim", 0.28f);
                if (mat.HasProperty("_halfLambertWeight") && mat.GetFloat("_halfLambertWeight") < 0.05f)
                    mat.SetFloat("_halfLambertWeight", 0.22f);
            }

            // TreeLeaves uses `_AlphaTest`; SimpleLit / Grass use `_ALPHATEST`. Either float means
            // cutout. TreeLeaves also clips unconditionally in HLSL, but SimpleLit needs the
            // keyword or vine / lotus cards stay solid green when only Base Tint is set.
            bool alphaTest =
                (mat.HasProperty("_ALPHATEST") && mat.GetFloat("_ALPHATEST") > 0.5f)
                || (mat.HasProperty("_AlphaTest") && mat.GetFloat("_AlphaTest") > 0.5f)
                || (mat.HasProperty("_AlphaClip") && mat.GetFloat("_AlphaClip") > 0.5f);
            if (alphaTest)
            {
                mat.EnableKeyword("_ALPHATEST_ON");
                mat.SetOverrideTag("RenderType", "TransparentCutout");
                mat.renderQueue = (int)RenderQueue.AlphaTest;
                if (mat.HasProperty("_Cutoff") && mat.GetFloat("_Cutoff") <= 0f)
                    mat.SetFloat("_Cutoff", 0.5f);
            }
            else
            {
                mat.DisableKeyword("_ALPHATEST_ON");
            }

            mat.doubleSidedGI = mat.HasProperty("_Cull") && mat.GetFloat("_Cull") < 0.5f;
            EditorUtility.SetDirty(mat);
            return mat;
        }

        static Dictionary<string, ShaderPropertyType> PropertyTypes(Shader shader)
        {
            var map = new Dictionary<string, ShaderPropertyType>();
            int n = shader.GetPropertyCount();
            for (int i = 0; i < n; i++)
                map[shader.GetPropertyName(i)] = shader.GetPropertyType(i);
            return map;
        }

        static Dictionary<string, TextureDimension> TextureDimensions(Shader shader)
        {
            var map = new Dictionary<string, TextureDimension>();
            int n = shader.GetPropertyCount();
            for (int i = 0; i < n; i++)
            {
                if (shader.GetPropertyType(i) != ShaderPropertyType.Texture) continue;
                map[shader.GetPropertyName(i)] = shader.GetPropertyTextureDimension(i);
            }
            return map;
        }

        static bool IsEmptyTexEnv(Dictionary<string, object> te)
        {
            if (!string.IsNullOrEmpty(Get<string>(te, "png"))) return false;
            if (!string.IsNullOrEmpty(Get<string>(te, "texture"))) return false;
            return ToL(te.TryGetValue("pathID", out var p) ? p : null) == 0;
        }

        static void ClearNon2DTextureSlots(Material mat)
        {
            if (mat == null || mat.shader == null) return;
            var shader = mat.shader;
            int n = shader.GetPropertyCount();
            for (int i = 0; i < n; i++)
            {
                if (shader.GetPropertyType(i) != ShaderPropertyType.Texture) continue;
                var dim = shader.GetPropertyTextureDimension(i);
                if (dim == TextureDimension.Tex2D || dim == TextureDimension.Any) continue;
                string prop = shader.GetPropertyName(i);
                if (mat.HasProperty(prop))
                    mat.SetTexture(prop, null);
            }
        }

        static Texture2D ResolveTexture(Dictionary<string, object> te, Dictionary<string, Texture2D> texMap,
            string materialName = null, string prop = null)
        {
            string png = Get<string>(te, "png");
            if (!string.IsNullOrEmpty(png))
            {
                string stem = Path.GetFileNameWithoutExtension(png);
                if (texMap.TryGetValue(stem, out var t)) return t;
            }
            string tname = Get<string>(te, "texture");
            if (!string.IsNullOrEmpty(tname) && texMap.TryGetValue(tname, out var t2)) return t2;
            // Vine / grass mats often keep a texture pathID whose PNG was resolved late.
            // Only fill albedo slots — stuffing the same PNG into unity_Lightmaps /
            // _EmissionMap throws (Texture2DArray) or paints every surface white.
            bool albedo = prop == "_BaseMap" || prop == "_MainTex";
            if (albedo && !string.IsNullOrEmpty(materialName) && texMap.TryGetValue(materialName, out var t3))
                return t3;
            return null;
        }

        static Dictionary<string, Mesh> ImportMeshes(string pkgDir, Dictionary<string, object> man, string outRoot,
            string dungeon = null)
        {
            var map = new Dictionary<string, Mesh>();
            var list = Get<List<object>>(man, "meshes") ?? new List<object>();
            bool boostAo = IsGreyMaze(dungeon);
            foreach (var o in list)
            {
                var entry = o as Dictionary<string, object>;
                if (entry == null) continue;
                string key = Get<string>(entry, "key");
                string file = Get<string>(entry, "file");
                string src = $"{pkgDir}/meshes/{file}";
                if (!File.Exists(src)) continue;

                string dst = $"{outRoot}/Meshes/{Sanitize(key)}.asset";
                var existing = AssetDatabase.LoadAssetAtPath<Mesh>(dst);
                if (existing != null)
                {
                    map[key] = existing;
                    continue;
                }
                try
                {
                    var mesh = ImportMMesh(src, dst);
                    if (boostAo)
                        BoostVertexAo(mesh);
                    map[key] = mesh;
                }
                catch (Exception e)
                {
                    Debug.LogError($"[DungeonImport] mesh {file}: {e.Message}");
                }
            }
            return map;
        }

        static bool IsGreyMaze(string dungeon)
        {
            return string.Equals(dungeon, "GreyMaze", StringComparison.OrdinalIgnoreCase);
        }

        static bool IsPearon(string dungeon)
        {
            return string.Equals(dungeon, "Pearon", StringComparison.OrdinalIgnoreCase);
        }

        static bool IsPaleGreyMazePreview(string dungeon, string materialName)
        {
            if (!IsGreyMaze(dungeon) || string.IsNullOrEmpty(materialName)) return false;
            if (materialName.IndexOf("Wall_04", StringComparison.OrdinalIgnoreCase) >= 0
                || materialName.IndexOf("Wall_06", StringComparison.OrdinalIgnoreCase) >= 0
                || materialName.IndexOf("Pattern_", StringComparison.OrdinalIgnoreCase) >= 0)
                return false;
            return materialName.IndexOf("Wall_", StringComparison.OrdinalIgnoreCase) >= 0
                || materialName.IndexOf("Floor_", StringComparison.OrdinalIgnoreCase) >= 0
                || materialName.IndexOf("Ceiling_", StringComparison.OrdinalIgnoreCase) >= 0;
        }

        /// <summary>
        /// GreyMaze ships AO in vertex colours (no lightmaps). Expanding midtones makes that
        /// bake readable on the near-flat plaster albedos.
        /// </summary>
        static void BoostVertexAo(Mesh mesh)
        {
            if (mesh == null || mesh.name.EndsWith(" ao", StringComparison.Ordinal)) return;
            var cols = mesh.colors;
            if (cols == null || cols.Length == 0) return;
            const float gamma = 1.55f;
            for (int i = 0; i < cols.Length; i++)
            {
                var c = cols[i];
                c.r = Mathf.Pow(Mathf.Clamp01(c.r), gamma);
                c.g = Mathf.Pow(Mathf.Clamp01(c.g), gamma);
                c.b = Mathf.Pow(Mathf.Clamp01(c.b), gamma);
                cols[i] = c;
            }
            mesh.SetColors(cols);
            mesh.name += " ao";
            EditorUtility.SetDirty(mesh);
        }

        static Mesh ImportMMesh(string path, string assetPath)
        {
            using (var fs = File.OpenRead(path))
            using (var br = new BinaryReader(fs))
            {
                var magic = br.ReadBytes(4);
                if (magic[0] != 'M' || magic[1] != 'M' || magic[2] != 'S' || magic[3] != 'H')
                    throw new Exception("bad mmesh magic");
                uint ver = br.ReadUInt32();
                if (ver != 1) throw new Exception("unsupported mmesh version " + ver);
                int nameLen = br.ReadInt32();
                string name = Encoding.UTF8.GetString(br.ReadBytes(nameLen));
                int vc = br.ReadInt32();
                int sc = br.ReadInt32();
                int flags = br.ReadInt32();

                var vertices = new Vector3[vc];
                for (int i = 0; i < vc; i++)
                    vertices[i] = new Vector3(br.ReadSingle(), br.ReadSingle(), br.ReadSingle());

                Vector3[] normals = null;
                if ((flags & 1) != 0)
                {
                    normals = new Vector3[vc];
                    for (int i = 0; i < vc; i++)
                        normals[i] = new Vector3(br.ReadSingle(), br.ReadSingle(), br.ReadSingle());
                }

                Color[] colors = null;
                if ((flags & 2) != 0)
                {
                    colors = new Color[vc];
                    for (int i = 0; i < vc; i++)
                        colors[i] = new Color(br.ReadSingle(), br.ReadSingle(), br.ReadSingle(), br.ReadSingle());
                }

                Vector2[] uv0 = null;
                if ((flags & 4) != 0)
                {
                    uv0 = new Vector2[vc];
                    for (int i = 0; i < vc; i++)
                        uv0[i] = new Vector2(br.ReadSingle(), br.ReadSingle());
                }

                Vector2[] uv1 = null;
                if ((flags & 8) != 0)
                {
                    uv1 = new Vector2[vc];
                    for (int i = 0; i < vc; i++)
                        uv1[i] = new Vector2(br.ReadSingle(), br.ReadSingle());
                }

                Vector4[] tangents = null;
                if ((flags & 16) != 0)
                {
                    tangents = new Vector4[vc];
                    for (int i = 0; i < vc; i++)
                        tangents[i] = new Vector4(br.ReadSingle(), br.ReadSingle(), br.ReadSingle(), br.ReadSingle());
                }

                var subIndices = new List<int[]>();
                for (int s = 0; s < sc; s++)
                {
                    int ic = br.ReadInt32();
                    var idx = new int[ic];
                    for (int i = 0; i < ic; i++) idx[i] = br.ReadInt32();
                    subIndices.Add(idx);
                }

                var mesh = new Mesh { name = name };
                mesh.indexFormat = vc > 65535 ? IndexFormat.UInt32 : IndexFormat.UInt16;
                mesh.SetVertices(vertices);
                if (normals != null) mesh.SetNormals(normals);
                if (colors != null) mesh.SetColors(colors);
                if (uv0 != null) mesh.SetUVs(0, uv0);
                if (uv1 != null) mesh.SetUVs(1, uv1);
                if (tangents != null) mesh.SetTangents(tangents);
                mesh.subMeshCount = subIndices.Count;
                for (int s = 0; s < subIndices.Count; s++)
                    mesh.SetTriangles(subIndices[s], s, true);
                if (normals == null) mesh.RecalculateNormals();
                if (tangents == null) mesh.RecalculateTangents();
                mesh.RecalculateBounds();

                AssetDatabase.CreateAsset(mesh, assetPath);
                return AssetDatabase.LoadAssetAtPath<Mesh>(assetPath);
            }
        }

        static int BuildRoomPrefab(string id, Dictionary<string, object> man,
            Dictionary<string, Mesh> meshByKey, Dictionary<string, Material> matByKey,
            Dictionary<long, Material> matByPathId, string outRoot, string dungeon)
        {
            var nodes = Get<List<object>>(man, "hierarchy") ?? new List<object>();
            if (nodes.Count == 0) return 0;

            var dicts = nodes.OfType<Dictionary<string, object>>().ToList();
            var goByPid = new Dictionary<long, GameObject>();

            foreach (var n in dicts)
            {
                long pid = ToL(n.TryGetValue("pathID", out var p) ? p : null);
                var go = new GameObject(Get<string>(n, "name") ?? "node");
                goByPid[pid] = go;
            }

            foreach (var n in dicts)
            {
                long pid = ToL(n.TryGetValue("pathID", out var p) ? p : null);
                if (!goByPid.TryGetValue(pid, out var go)) continue;

                object parentRaw = n.TryGetValue("parent", out var pr) ? pr : null;
                if (parentRaw != null && goByPid.TryGetValue(ToL(parentRaw), out var parentGo))
                    go.transform.SetParent(parentGo.transform, false);

                var pos = ToVector3(Get<List<object>>(n, "localPosition")) ?? Vector3.zero;
                var scl = ToVector3(Get<List<object>>(n, "localScale")) ?? Vector3.one;
                var rot = ToQuaternion(Get<List<object>>(n, "localRotation")) ?? Quaternion.identity;
                go.transform.localPosition = pos;
                go.transform.localRotation = rot;
                go.transform.localScale = scl;

                string meshKey = Get<string>(n, "meshKey");
                if (string.IsNullOrEmpty(meshKey) || !meshByKey.TryGetValue(meshKey, out var mesh))
                    continue;

                go.AddComponent<MeshFilter>().sharedMesh = mesh;
                var mr = go.AddComponent<MeshRenderer>();

                // pathIDs are the authoritative link, since a room may reference another room's
                // materials and therefore carry no key of its own for them.
                var mats = new List<Material>();
                var pids = Get<List<object>>(n, "materialPathIDs");
                if (pids != null && pids.Count > 0)
                {
                    foreach (var o in pids)
                        if (matByPathId.TryGetValue(ToL(o), out var m))
                            mats.Add(m);
                }
                if (mats.Count == 0)
                {
                    foreach (var k in Get<List<object>>(n, "materialKeys") ?? new List<object>())
                        if (k is string ks && matByKey.TryGetValue(ks, out var m))
                            mats.Add(m);
                }
                // A submesh without its own material still needs a slot, or Unity renders it pink.
                while (mats.Count < mesh.subMeshCount && mats.Count > 0)
                    mats.Add(mats[mats.Count - 1]);
                if (mats.Count > 0) mr.sharedMaterials = mats.ToArray();

                if (n.TryGetValue("enabled", out var en) && en is bool eb)
                    mr.enabled = eb;
            }

            var roots = dicts
                .Where(n => !(n.TryGetValue("parent", out var pr) && pr != null && goByPid.ContainsKey(ToL(pr))))
                .Select(n => goByPid[ToL(n["pathID"])])
                .ToList();

            GameObject root;
            bool wrapped = false;
            if (roots.Count == 1)
            {
                root = roots[0];
            }
            else
            {
                root = new GameObject(id);
                wrapped = true;
                foreach (var r in roots) r.transform.SetParent(root.transform, true);
            }

            // The brazier VFX subtrees are not reproduced, but their anchor nodes are kept so the
            // scene builder can light the room from the right spots.
            foreach (var o in Get<List<object>>(man, "campfireAnchors") ?? new List<object>())
            {
                var a = o as Dictionary<string, object>;
                if (a == null) continue;
                var pos = ToVector3(Get<List<object>>(a, "position"));
                if (!pos.HasValue) continue;
                var marker = new GameObject(Get<string>(a, "name") ?? "FX_Fire_Small_01");
                marker.transform.SetParent(root.transform, false);
                marker.transform.localPosition = pos.Value;
            }

            string prefabPath = $"{outRoot}/Prefabs/{Sanitize(root.name)}.prefab";
            PrefabUtility.SaveAsPrefabAsset(root, prefabPath);
            UnityEngine.Object.DestroyImmediate(root);
            if (!wrapped)
                foreach (var r in roots.Skip(1))
                    if (r != null) UnityEngine.Object.DestroyImmediate(r);

            Debug.Log($"[{dungeon}] prefab {prefabPath} ({dicts.Count} nodes)");
            return dicts.Count;
        }

        public static void BuildScene(string dungeon)
        {
            string outRoot = $"Assets/Worlds/{dungeon}";
            var prefabs = AssetDatabase.FindAssets("t:Prefab", new[] { outRoot + "/Prefabs" })
                .Select(AssetDatabase.GUIDToAssetPath)
                .Select(AssetDatabase.LoadAssetAtPath<GameObject>)
                .Where(p => p != null)
                .ToList();
            if (prefabs.Count == 0)
            {
                Debug.LogError($"[{dungeon}] no prefabs - run 'Import Room Assets' first");
                return;
            }

            string scenePath = $"{outRoot}/Scenes/{dungeon}_Preview.unity";

            // Single mode rather than additive: an untitled scene in the setup makes additive
            // NewScene throw, and a previously opened preview cannot be saved over itself.
            // Auto-save instead of SaveCurrentModifiedScenesIfUserWantsTo — the latter pops a
            // modal that silently cancels (or hangs MCP/menu automation) when another preview
            // like Gothic is open and dirty.
            EditorSceneManager.SaveOpenScenes();
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            // Modules are all authored around the origin, so they get spread along X to sit side
            // by side. Prefer an In_Room_00 / Room_00 for the camera frame.
            var authoredById = LoadAuthoredLightManifests(dungeon);

            var ordered = prefabs
                .OrderByDescending(p => PreviewRoomRank(p.name))
                .ThenBy(p => p.name, StringComparer.OrdinalIgnoreCase)
                .ToList();

            var first = new Bounds();
            bool haveFirst = false;
            float firstFloorTop = float.NaN;
            float x = 0f;
            int lights = 0;

            foreach (var p in ordered)
            {
                var inst = (GameObject)PrefabUtility.InstantiatePrefab(p);
                inst.transform.position = new Vector3(x, 0f, 0f);

                var b = new Bounds();
                bool have = false;
                float floorTop = float.NaN;
                foreach (var r in inst.GetComponentsInChildren<Renderer>())
                {
                    if (!have) { b = r.bounds; have = true; }
                    else b.Encapsulate(r.bounds);

                    // Underwall dips well below the walkable surface, so min.y is not the floor.
                    // Matching on "loor" rather than "Floor" because Passage_01 ships its floors
                    // misspelled as Flloor_00/Flloor_01, and missing them silently falls back to
                    // the foundation 3.5 units lower.
                    if (r.name.IndexOf("loor", StringComparison.OrdinalIgnoreCase) >= 0
                        && r.name.IndexOf("Underwall", StringComparison.OrdinalIgnoreCase) < 0)
                        floorTop = float.IsNaN(floorTop) ? r.bounds.max.y : Mathf.Max(floorTop, r.bounds.max.y);
                }
                if (float.IsNaN(floorTop) && have) floorTop = b.min.y;

                int authored = AddAuthoredLights(inst, authoredById, dungeon);
                lights += authored;
                if (authored == 0)
                    lights += AddBrazierLights(inst, floorTop, dungeon);

                if (!haveFirst && have)
                {
                    first = b;
                    firstFloorTop = floorTop;
                    haveFirst = true;
                }
                x += 120f;
            }
            if (float.IsNaN(firstFloorTop)) firstFloorTop = first.min.y;

            ApplyInteriorEnvironment(scene, first, haveFirst, firstFloorTop, dungeon);

            if (!EditorSceneManager.SaveScene(scene, scenePath))
            {
                Debug.LogError($"[{dungeon}] failed to save scene to {scenePath}");
                return;
            }
            Debug.Log($"[{dungeon}] scene saved to {scenePath}; {prefabs.Count} room(s), {lights} light(s)");
        }

        /// <summary>
        /// Bounds only stand in for solid stone on compact meshes. An arch's box is 1.8 thick but
        /// 15 by 16 tall and deep, nearly all of it the opening, so a light in mid-air counts as
        /// inside it and would be shoved around forever. Pillars, sconces and props are the pieces
        /// a brazier actually mounts to, and their boxes are tight.
        /// </summary>
        static bool IsSolidProxy(Renderer r)
        {
            var s = r.bounds.size;
            return Mathf.Max(s.x, Mathf.Max(s.y, s.z)) <= 8f;
        }

        /// <summary>
        /// Nudges a brazier light out of any mesh it starts inside. The standing braziers in the
        /// halls anchor at the top of a tall stand, so a light just above them sits in open air,
        /// but the passage sconces anchor against the stone they are mounted on and a light left
        /// buried there burns a saturated patch straight through the pillar. The push is
        /// horizontal so the flame stays at its authored height.
        /// </summary>
        static Vector3 PushOutOfGeometry(Vector3 p, Renderer[] renderers)
        {
            const float margin = 0.35f;
            // Clearing one mesh can drop the light into a neighbouring one, so repeat a few times.
            for (int pass = 0; pass < 4; pass++)
            {
                Bounds? hit = null;
                foreach (var r in renderers)
                {
                    if (IsSolidProxy(r) && r.bounds.Contains(p)) { hit = r.bounds; break; }
                }
                if (hit == null) return p;

                var b = hit.Value;
                var dir = new Vector3(p.x - b.center.x, 0f, p.z - b.center.z);
                if (dir.sqrMagnitude < 1e-4f) dir = Vector3.forward;
                dir.Normalize();

                // Slab exit distance along dir for a point already inside the box.
                float exit = float.MaxValue;
                var offset = p - b.center;
                for (int axis = 0; axis < 3; axis += 2)
                {
                    float d = dir[axis];
                    if (Mathf.Abs(d) < 1e-5f) continue;
                    float t = ((d > 0f ? b.extents[axis] : -b.extents[axis]) - offset[axis]) / d;
                    if (t > 0f) exit = Mathf.Min(exit, t);
                }
                if (exit == float.MaxValue) return p;
                p += dir * (exit + margin);
            }
            return p;
        }

        /// <summary>
        /// Stands in for the fire / candle particle systems at the anchors kept during
        /// extraction: a warm point light per FX_Fire or FX_CandleLight node, which is what
        /// actually reads as light in a preview scene.
        /// Intensity is derived from how high the flame sits rather than fixed, because these
        /// anchors range from bowls atop 6 unit stands in the halls down to sconces a few units
        /// off the floor in the passages. A constant that pools nicely under a hall brazier blows
        /// out a passage tile, and inverse-square falloff means holding the lit floor at a steady
        /// brightness takes intensity proportional to the square of that height.
        /// </summary>
        static bool IsLightAnchor(string name)
        {
            if (string.IsNullOrEmpty(name)) return false;
            // Mesh children (e.g. FX_CandleLight_Mesh) share the parent flame; light the parent only.
            if (name.IndexOf("Mesh", StringComparison.OrdinalIgnoreCase) >= 0) return false;
            return name.IndexOf("FX_Fire", StringComparison.OrdinalIgnoreCase) >= 0
                || name.IndexOf("FX_CandleLight", StringComparison.OrdinalIgnoreCase) >= 0;
        }

        /// <summary>
        /// Prefer a regular Room_00 for the preview camera. "BossRoom_00" contains the
        /// substring Room_00 and used to steal the frame, parking the camera in a 60-unit cave.
        /// </summary>
        static int PreviewRoomRank(string name)
        {
            if (string.IsNullOrEmpty(name)) return 0;
            if (name.IndexOf("CampFire", StringComparison.OrdinalIgnoreCase) >= 0) return 0;
            if (name.IndexOf("Out_", StringComparison.OrdinalIgnoreCase) >= 0) return 0;
            if (name.IndexOf("BossRoom", StringComparison.OrdinalIgnoreCase) >= 0) return 0;
            bool room00 = name.IndexOf("In_Room_00", StringComparison.OrdinalIgnoreCase) >= 0
                || name.IndexOf("_Room_00", StringComparison.OrdinalIgnoreCase) >= 0
                || name.EndsWith("Room_00", StringComparison.OrdinalIgnoreCase);
            if (!room00) return 0;
            return name.IndexOf("Abyss", StringComparison.OrdinalIgnoreCase) >= 0 ? 1 : 2;
        }

        static string PrefabToPackageId(string prefabName)
        {
            string n = prefabName ?? "";
            if (n.StartsWith("Mesh_", StringComparison.OrdinalIgnoreCase)) n = n.Substring(5);
            if (n.StartsWith("Dungeon_", StringComparison.OrdinalIgnoreCase)) n = n.Substring(8);
            if (n.StartsWith("AbyssGreyMaze_", StringComparison.OrdinalIgnoreCase))
                return "greymaze_abyss_" + n.Substring("AbyssGreyMaze_".Length).ToLowerInvariant();
            if (n.StartsWith("GreyMaze_", StringComparison.OrdinalIgnoreCase))
                return "greymaze_" + n.Substring("GreyMaze_".Length).ToLowerInvariant();
            return n.ToLowerInvariant();
        }

        static Dictionary<string, Dictionary<string, object>> LoadAuthoredLightManifests(string dungeon)
        {
            var map = new Dictionary<string, Dictionary<string, object>>(StringComparer.OrdinalIgnoreCase);
            string roomsDir = $"Assets/Worlds/{dungeon}/_import_pack/Rooms";
            if (!Directory.Exists(roomsDir)) return map;
            foreach (var manPath in Directory.GetFiles(roomsDir, "package.json", SearchOption.AllDirectories))
            {
                var man = MiniJson.Deserialize(File.ReadAllText(manPath, Encoding.UTF8)) as Dictionary<string, object>;
                string id = Get<string>(man, "id");
                if (string.IsNullOrEmpty(id)) continue;
                if (Get<List<object>>(man, "authoredLights") == null) continue;
                map[id] = man;
            }
            return map;
        }

        static int AddAuthoredLights(GameObject instance, Dictionary<string, Dictionary<string, object>> authoredById,
            string dungeon = null)
        {
            if (authoredById == null) return 0;
            if (!authoredById.TryGetValue(PrefabToPackageId(instance.name), out var man)) return 0;
            int n = 0;
            foreach (var o in Get<List<object>>(man, "authoredLights") ?? new List<object>())
            {
                var a = o as Dictionary<string, object>;
                if (a == null) continue;
                var pos = ToVector3(Get<List<object>>(a, "position"));
                if (!pos.HasValue) continue;

                var go = new GameObject(Get<string>(a, "name") ?? "Authored Light");
                go.transform.SetParent(instance.transform, false);
                go.transform.localPosition = pos.Value;
                var rot = ToQuaternion(Get<List<object>>(a, "rotation"));
                if (rot.HasValue) go.transform.localRotation = rot.Value;

                var l = go.AddComponent<Light>();
                int type = Mathf.RoundToInt(ToF(a.TryGetValue("type", out var tv) ? tv : 2));
                l.type = type == 0 ? LightType.Spot : type == 1 ? LightType.Directional : LightType.Point;
                l.color = ToColor(Get<List<object>>(a, "color")) ?? Color.white;
                l.intensity = ToF(a.TryGetValue("intensity", out var iv) ? iv : 1);
                l.range = ToF(a.TryGetValue("range", out var rv) ? rv : 8);
                // Client GreyMaze lamps are 3–5 unit pools. Mid-room preview cameras
                // sit outside that, so the dungeon reads as ambient-only. Stretch
                // the falloff for GreyMaze only; other dungeons keep authored range.
                if (l.type == LightType.Point && IsGreyMaze(dungeon))
                    l.range = Mathf.Max(l.range * 3.5f, 14f);
                l.spotAngle = ToF(a.TryGetValue("spotAngle", out var sv) ? sv : 30);
                l.innerSpotAngle = ToF(a.TryGetValue("innerSpotAngle", out var isv) ? isv : 0);
                l.shadows = LightShadows.None;
                n++;
            }
            return n;
        }

        static int AddBrazierLights(GameObject instance, float floorTop, string dungeon = null)
        {
            float floorBrightness = 0.5f;
            int n = 0;
            var renderers = instance.GetComponentsInChildren<Renderer>();
            foreach (var t in instance.GetComponentsInChildren<Transform>())
            {
                if (!IsLightAnchor(t.name)) continue;

                var go = new GameObject("Light_" + t.name);
                go.transform.SetParent(t, false);
                // Candles sit lower than standing braziers; a smaller local lift keeps the
                // warm pool on the stick instead of floating a unit above the flame mesh.
                float lift = t.name.IndexOf("Candle", StringComparison.OrdinalIgnoreCase) >= 0
                    ? 0.25f : 0.8f;
                go.transform.localPosition = new Vector3(0f, lift, 0f);
                go.transform.position = PushOutOfGeometry(go.transform.position, renderers);

                float height = float.IsNaN(floorTop) ? 5f : go.transform.position.y - floorTop;
                // The lower bound matters for the door frame, where bowls hang on chains less than
                // a unit above a raised plinth but well out in front of it, so the raw height
                // under-drives them into invisibility. No brazier should read dimmer than a
                // passage sconce.
                height = Mathf.Clamp(height, 3.5f, 10f);

                var l = go.AddComponent<Light>();
                l.type = LightType.Point;
                l.color = new Color(1f, 0.62f, 0.28f);
                l.intensity = floorBrightness * height * height;
                l.range = Mathf.Max(8f, height * 2.5f);
                // MMN/BG/SimpleLit now samples additional light shadows, but 18 braziers casting
                // them costs a shadowmap each; turn them on per light when a shot needs it.
                l.shadows = LightShadows.None;
                n++;
            }
            return n;
        }

        /// <summary>
        /// Fog comes verbatim from the shipped PlayScene RenderSettings. Ambient does not:
        /// Room_00 ships AmbientMode.Flat with pure white, and MMN/BG/SimpleLit adds SampleSH(n)
        /// straight on top of the main light, so that value alone would flatten the room. These
        /// colours keep the shipped hue ratios (cool sky/equator, warm ground) but are scaled down
        /// far enough that the brazier point lights, which carry the mood in the shipped dungeon,
        /// actually read against the pale stone instead of being swamped by fill.
        /// </summary>
        static void ApplyInteriorEnvironment(Scene scene, Bounds bounds, bool haveBounds, float floorTop,
            string dungeon = null)
        {
            bool grey = IsGreyMaze(dungeon);
            bool pearon = IsPearon(dungeon);

            if (pearon)
            {
                // Fog matches shipped catacomb_1_1.unity; no sun. The in-game ambient also depends
                // on runtime globals that were not extracted, so this flat colour is tuned by eye
                // against in-game captures.
                RenderSettings.fog = true;
                RenderSettings.fogMode = FogMode.Linear;
                RenderSettings.fogStartDistance = 10f;
                RenderSettings.fogEndDistance = 45f;
                RenderSettings.fogColor = new Color(0.188f, 0.107f, 0.043f, 1f);

                RenderSettings.ambientMode = AmbientMode.Flat;
                RenderSettings.ambientLight = new Color(0.40f, 0.50f, 0.68f);
                RenderSettings.ambientIntensity = 1f;
                RenderSettings.subtractiveShadowColor = new Color(0.420f, 0.478f, 0.627f);
                RenderSettings.skybox = null;
                RenderSettings.sun = null;
            }
            else
            {
                RenderSettings.fog = true;
                RenderSettings.fogMode = FogMode.ExponentialSquared;
                RenderSettings.fogColor = new Color(0.660f, 0.726f, 0.774f, 1f);
                RenderSettings.fogDensity = 0.01f;

                RenderSettings.ambientMode = AmbientMode.Trilight;
                // GreyMaze plaster is paler than Gothic stone; keep the same hue
                // ratios but a bit lower so the authored cool lamps can read.
                RenderSettings.ambientSkyColor = grey
                    ? new Color(0.140f, 0.150f, 0.172f) : new Color(0.204f, 0.218f, 0.248f);
                RenderSettings.ambientEquatorColor = grey
                    ? new Color(0.075f, 0.082f, 0.090f) : new Color(0.110f, 0.120f, 0.128f);
                RenderSettings.ambientGroundColor = grey
                    ? new Color(0.032f, 0.030f, 0.026f) : new Color(0.045f, 0.041f, 0.034f);
                RenderSettings.ambientIntensity = 1f;
                RenderSettings.subtractiveShadowColor = new Color(0.420f, 0.478f, 0.627f);
                RenderSettings.skybox = null;

                var lightGo = new GameObject("Directional Light");
                SceneManager.MoveGameObjectToScene(lightGo, scene);
                var light = lightGo.AddComponent<Light>();
                light.type = LightType.Directional;
                light.color = new Color(0.82f, 0.87f, 1f);
                light.intensity = 0.28f;
                // GreyMaze rooms are closed shells. Soft shadows from a sun outside put every
                // interior face in the umbra, so N·L never shows and the dir light looks dead.
                light.shadows = grey ? LightShadows.None : LightShadows.Soft;
                light.shadowStrength = 0.8f;
                light.bounceIntensity = 0f;
                lightGo.transform.rotation = Quaternion.Euler(52f, 205f, 0f);
                RenderSettings.sun = light;
            }

            var camGo = new GameObject("Main Camera");
            SceneManager.MoveGameObjectToScene(camGo, scene);
            camGo.tag = "MainCamera";
            var cam = camGo.AddComponent<Camera>();
            cam.clearFlags = CameraClearFlags.SolidColor;
            cam.backgroundColor = new Color(0.02f, 0.03f, 0.05f);
            cam.allowHDR = true;
            cam.nearClipPlane = 0.1f;
            cam.farClipPlane = 800f;
            var camData = camGo.AddComponent<UniversalAdditionalCameraData>();
            camData.renderPostProcessing = true;
            camGo.AddComponent<AudioListener>();

            if (!string.IsNullOrEmpty(dungeon))
                BuildPostFXVolume(scene, dungeon);

            if (haveBounds)
            {
                // Stay inside the shell at eye height. A high "Floor" mesh (or a 60-unit
                // boss room) used to park the camera near the ceiling / outside wall.
                float eyeY = float.IsNaN(floorTop) ? bounds.center.y : floorTop + 2.2f;
                eyeY = Mathf.Clamp(eyeY, bounds.min.y + 1.5f, bounds.center.y + 2.2f);
                camGo.transform.position = new Vector3(
                    bounds.center.x,
                    eyeY,
                    bounds.center.z + bounds.extents.z * 0.28f);
                camGo.transform.LookAt(new Vector3(
                    bounds.center.x,
                    eyeY,
                    bounds.center.z - bounds.extents.z * 0.18f));
            }
        }

        static void BuildPostFXVolume(Scene scene, string dungeon)
        {
            string settingsDir = $"Assets/Worlds/{dungeon}/Settings";
            EnsureFolder(settingsDir);
            string profilePath = $"{settingsDir}/{dungeon}_VolumeProfile.asset";

            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(profilePath);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, profilePath);
            }
            for (int i = profile.components.Count - 1; i >= 0; i--)
            {
                if (profile.components[i] != null)
                    UnityEngine.Object.DestroyImmediate(profile.components[i], true);
            }
            profile.components.Clear();

            var tone = profile.Add<Tonemapping>(true);
            tone.mode.overrideState = true;
            tone.mode.value = TonemappingMode.Neutral;
            AssetDatabase.AddObjectToAsset(tone, profile);

            var bloom = profile.Add<Bloom>(true);
            bloom.threshold.overrideState = true;
            bloom.threshold.value = 1.0f;
            bloom.intensity.overrideState = true;
            bloom.intensity.value = 0.25f;
            AssetDatabase.AddObjectToAsset(bloom, profile);

            EditorUtility.SetDirty(profile);
            AssetDatabase.SaveAssets();

            var volGo = new GameObject("Global Volume");
            SceneManager.MoveGameObjectToScene(volGo, scene);
            var vol = volGo.AddComponent<Volume>();
            vol.isGlobal = true;
            vol.priority = 0f;
            vol.weight = 1f;
            vol.sharedProfile = profile;
        }

        static void EnsureFolder(string path)
        {
            if (AssetDatabase.IsValidFolder(path)) return;
            string parent = Path.GetDirectoryName(path).Replace("\\", "/");
            string leaf = Path.GetFileName(path);
            if (!AssetDatabase.IsValidFolder(parent)) EnsureFolder(parent);
            AssetDatabase.CreateFolder(parent, leaf);
        }

        static string Sanitize(string s)
        {
            if (string.IsNullOrEmpty(s)) return "unnamed";
            foreach (char c in Path.GetInvalidFileNameChars()) s = s.Replace(c, '_');
            return s;
        }

        static T Get<T>(Dictionary<string, object> d, string key) where T : class
        {
            if (d == null || !d.TryGetValue(key, out var v)) return null;
            return v as T;
        }

        static float ToF(object o)
        {
            switch (o)
            {
                case double d: return (float)d;
                case long l: return l;
                case int i: return i;
                case bool b: return b ? 1f : 0f;
                case string s when float.TryParse(s, NumberStyles.Float, CultureInfo.InvariantCulture, out var f): return f;
                default: return 0f;
            }
        }

        static long ToL(object o)
        {
            switch (o)
            {
                case long l: return l;
                case double d: return (long)d;
                case int i: return i;
                default: return 0L;
            }
        }

        static Vector2? ToVector2(List<object> l)
        {
            if (l == null || l.Count < 2) return null;
            return new Vector2(ToF(l[0]), ToF(l[1]));
        }

        static Vector3? ToVector3(List<object> l)
        {
            if (l == null || l.Count < 3) return null;
            return new Vector3(ToF(l[0]), ToF(l[1]), ToF(l[2]));
        }

        static Quaternion? ToQuaternion(List<object> l)
        {
            if (l == null || l.Count < 4) return null;
            var q = new Quaternion(ToF(l[0]), ToF(l[1]), ToF(l[2]), ToF(l[3]));
            return q.normalized;
        }

        static Color? ToColor(object o)
        {
            if (!(o is List<object> l) || l.Count < 3) return null;
            return new Color(ToF(l[0]), ToF(l[1]), ToF(l[2]), l.Count > 3 ? ToF(l[3]) : 1f);
        }
    }
}
