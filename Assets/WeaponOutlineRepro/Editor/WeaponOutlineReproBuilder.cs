using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;

namespace WeaponOutlineRepro.Editor
{
    public static class WeaponOutlineReproBuilder
    {
        const string Root = "Assets/WeaponOutlineRepro";
        const string SourceDir = Root + "/Source";
        const string MeshPath = SourceDir + "/Mesh_GreatSword_Tier3.obj";
        const string DyeMapPath = SourceDir + "/Tool_GreatSword_Tier3_DyeMap.png";
        const string EmissionPath = SourceDir + "/Tool_GreatSword_Tier3_Emission.png";
        const string NoisePath = SourceDir + "/GlobalWeaponTexture.png";
        const string ShaderPath = Root + "/Shaders/WeaponOutlineRepro.shader";
        const string MaterialDir = Root + "/Materials";
        const string ScenePath = Root + "/Scenes/WeaponOutlineRepro.unity";
        const string RendererPath = "Assets/Settings/URP-HighFidelity-Renderer.asset";

        // WeaponGradeOutlineColorSettings from the original client.
        static readonly Color Legendary = new Color(0.894f, 0.412f, 0.153f, 1f);
        static readonly Color Legendary2Sub = new Color(0.149f, 0.890f, 0.2f, 1f);

        [MenuItem("Tools/Weapon Outline Repro/Build All")]
        public static void BuildAll()
        {
            ConfigureTextures();
            Material grade6 = CreateMaterial("Tool_GreatSword_Tier3_Grade6", Legendary, 6f, Legendary);
            Material grade8 = CreateMaterial("Tool_GreatSword_Tier3_Grade8", Legendary, 8f, Legendary2Sub);
            InstallRendererFeature();
            AssetDatabase.SaveAssets();
            BuildScene(grade6, grade8);
            Debug.Log("[WeaponOutlineRepro] Build finished.");
        }

        static void ConfigureTextures()
        {
            ConfigureTexture(DyeMapPath, true, FilterMode.Bilinear);
            ConfigureTexture(EmissionPath, true, FilterMode.Bilinear);
            ConfigureTexture(NoisePath, false, FilterMode.Bilinear);
        }

        static void ConfigureTexture(string path, bool sRGB, FilterMode filter)
        {
            var importer = (TextureImporter)AssetImporter.GetAtPath(path);
            importer.textureType = TextureImporterType.Default;
            importer.sRGBTexture = sRGB;
            importer.alphaSource = TextureImporterAlphaSource.None;
            importer.wrapMode = TextureWrapMode.Repeat;
            importer.filterMode = filter;
            importer.mipmapEnabled = true;
            importer.textureCompression = TextureImporterCompression.Uncompressed;
            importer.SaveAndReimport();
        }

        static Material CreateMaterial(string name, Color grade1, float grade, Color grade2)
        {
            string path = $"{MaterialDir}/{name}.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material == null)
            {
                EnsureFolder(MaterialDir);
                material = new Material(AssetDatabase.LoadAssetAtPath<Shader>(ShaderPath));
                AssetDatabase.CreateAsset(material, path);
            }

            material.SetTexture("_BaseMap", AssetDatabase.LoadAssetAtPath<Texture2D>(DyeMapPath));
            material.SetTexture("_EmissionMap", AssetDatabase.LoadAssetAtPath<Texture2D>(EmissionPath));
            material.SetFloat("_IsDyable", 1f);
            material.SetColor("_DyeColor1", new Color(0.7803922f, 0.7803922f, 0.7803922f, 1f));
            material.SetColor("_DyeColor2", new Color(0.3529412f, 0.3529412f, 0.3450980f, 1f));
            material.SetColor("_DyeColor3", new Color(0.4629571f, 0.4716981f, 0.3493236f, 1f));
            material.SetColor("_EmissionColor", Color.black);
            material.SetColor("_WeaponGradeColor", new Color(grade1.r, grade1.g, grade1.b, grade));
            material.SetColor("_WeaponGradeColor2", new Color(grade2.r, grade2.g, grade2.b, 0f));
            material.SetFloat("_OutlineColorBlendMin", 0f);
            material.SetFloat("_OutlineColorBlendMax", 1f);
            EditorUtility.SetDirty(material);
            return material;
        }

        static void InstallRendererFeature()
        {
            var rendererData = AssetDatabase.LoadAssetAtPath<UniversalRendererData>(RendererPath);
            WeaponTwoPassOutlineFeature feature = null;
            foreach (var existing in rendererData.rendererFeatures)
            {
                if (existing is WeaponTwoPassOutlineFeature f)
                {
                    feature = f;
                    break;
                }
            }

            if (feature == null)
            {
                feature = ScriptableObject.CreateInstance<WeaponTwoPassOutlineFeature>();
                feature.name = "Weapon TwoPass Outline";
                AssetDatabase.AddObjectToAsset(feature, rendererData);
                rendererData.rendererFeatures.Add(feature);
            }

            feature.globalWeaponTexture = AssetDatabase.LoadAssetAtPath<Texture2D>(NoisePath);
            feature.SetActive(true);
            EditorUtility.SetDirty(feature);
            rendererData.SetDirty();
            EditorUtility.SetDirty(rendererData);
        }

        static void BuildScene(Material grade6, Material grade8)
        {
            EnsureFolder(Root + "/Scenes");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);

            var cameraGo = new GameObject("Main Camera") { tag = "MainCamera" };
            var camera = cameraGo.AddComponent<Camera>();
            camera.clearFlags = CameraClearFlags.SolidColor;
            camera.backgroundColor = new Color(0.12f, 0.15f, 0.18f, 1f);
            camera.fieldOfView = 30f;
            camera.nearClipPlane = 0.05f;
            camera.allowHDR = true;
            cameraGo.transform.SetPositionAndRotation(new Vector3(0f, 0f, -5.6f), Quaternion.identity);
            cameraGo.AddComponent<UniversalAdditionalCameraData>().renderPostProcessing = true;

            var lightGo = new GameObject("Directional Light");
            var light = lightGo.AddComponent<Light>();
            light.type = LightType.Directional;
            light.intensity = 1.1f;
            lightGo.transform.rotation = Quaternion.Euler(40f, -30f, 0f);

            var volumeGo = new GameObject("Global Volume");
            var volume = volumeGo.AddComponent<Volume>();
            volume.isGlobal = true;
            volume.sharedProfile = CreateVolumeProfile();

            var mesh = AssetDatabase.LoadAllAssetsAtPath(MeshPath);
            Mesh swordMesh = null;
            foreach (var asset in mesh)
            {
                if (asset is Mesh m)
                {
                    swordMesh = m;
                    break;
                }
            }

            CreateSword("Sword_Grade6", swordMesh, grade6, new Vector3(0f, 0.3f, 0f));
            CreateSword("Sword_Grade8", swordMesh, grade8, new Vector3(0f, -0.3f, 0f));

            EditorSceneManager.SaveScene(scene, ScenePath);
        }

        static VolumeProfile CreateVolumeProfile()
        {
            string path = Root + "/Scenes/WeaponOutlineRepro_Volume.asset";
            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(path);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, path);
            }

            if (!profile.TryGet(out Bloom bloom))
                bloom = profile.Add<Bloom>(true);
            bloom.active = true;
            bloom.threshold.Override(1f);
            bloom.intensity.Override(1f);
            bloom.scatter.Override(0.7f);
            EditorUtility.SetDirty(profile);
            AssetDatabase.SaveAssets();
            return profile;
        }

        static void CreateSword(string name, Mesh mesh, Material material, Vector3 position)
        {
            var go = new GameObject(name);
            // The blade's flat side faces mesh +Y; turn it toward the camera and tilt it.
            Quaternion rotation = Quaternion.Euler(0f, 0f, 20f) * Quaternion.Euler(-90f, 0f, 0f);
            go.transform.SetPositionAndRotation(position - rotation * mesh.bounds.center, rotation);
            go.AddComponent<MeshFilter>().sharedMesh = mesh;
            go.AddComponent<MeshRenderer>().sharedMaterial = material;
        }

        static void EnsureFolder(string path)
        {
            if (AssetDatabase.IsValidFolder(path))
                return;
            int slash = path.LastIndexOf('/');
            EnsureFolder(path.Substring(0, slash));
            AssetDatabase.CreateFolder(path.Substring(0, slash), path.Substring(slash + 1));
        }
    }
}
