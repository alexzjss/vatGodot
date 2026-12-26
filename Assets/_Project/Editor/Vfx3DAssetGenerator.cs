using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using UnityEngine.SceneManagement;
using VAT.Core.Vfx;
using VAT.Runtime.Vfx;

namespace VAT.Editor
{
    public static class Vfx3DAssetGenerator
    {
        private const string Folder = "Assets/_Project/Prefabs/Vfx3D";
        private const string VolumeName = "VAT VFX 3D Bloom";

        [MenuItem("VAT/VFX 3D/Generate Materials & Prefabs")]
        private static void Generate()
        {
            var kinds = new[] { "Ribbon", "Volume", "Lightning", "Particle" };
            var shaders = kinds.Select(kind => Shader.Find($"VAT/Anime VFX {kind} 3D")).ToArray();
            if (shaders.Any(shader => shader == null))
            {
                Debug.LogError("VAT VFX 3D: importe os quatro shaders URP antes de gerar os materiais.");
                return;
            }

            EnsureFolder();
            var materials = kinds.Select((kind, index) => MaterialAsset(kind, shaders[index])).ToArray();
            SavePrefab("VFX Manager 3D", obj => obj.AddComponent<VfxManager3D>()
                .Configure(materials[0], materials[1], materials[2], materials[3]));
            SaveTemplate("Ribbon Base", VfxId.BasicSlash, materials);
            SaveTemplate("Volume Base", VfxId.Tsukuyomi, materials);
            SaveTemplate("Lightning Base", VfxId.Raijin, materials);
            SaveTemplate("Particle Base", VfxId.HitSparks, materials);
            BloomProfile();
            AssetDatabase.SaveAssets();
            Debug.Log($"VAT VFX 3D: materiais, prefabs e perfil Bloom disponíveis em {Folder}.");
        }

        [MenuItem("VAT/VFX 3D/Enable Depth Texture & Bloom in Scene")]
        private static void EnableDepthAndBloom()
        {
            var pipeline = GraphicsSettings.currentRenderPipeline as UniversalRenderPipelineAsset;
            var scene = SceneManager.GetActiveScene();
            if (pipeline == null || !scene.IsValid() || !scene.isLoaded || EditorApplication.isPlayingOrWillChangePlaymode)
            {
                Debug.LogError("VAT VFX 3D: abra uma cena editável com URP ativo.");
                return;
            }

            EnsureFolder();
            var roots = scene.GetRootGameObjects();
            var volume = roots.Select(root => root.GetComponent<Volume>())
                .FirstOrDefault(component => component != null && component.gameObject.name == VolumeName);
            if (volume == null)
            {
                var obj = new GameObject(VolumeName);
                Undo.RegisterCreatedObjectUndo(obj, "Create VAT VFX Bloom Volume");
                volume = Undo.AddComponent<Volume>(obj);
            }

            Undo.RecordObject(pipeline, "Enable VAT VFX URP depth and HDR");
            pipeline.supportsCameraDepthTexture = true;
            pipeline.supportsHDR = true;
            EditorUtility.SetDirty(pipeline);

            Undo.RecordObject(volume, "Configure VAT VFX Bloom Volume");
            volume.isGlobal = true;
            volume.weight = 1f;
            volume.sharedProfile = BloomProfile();

            var cameras = roots.SelectMany(root => root.GetComponentsInChildren<Camera>(true)).ToArray();
            foreach (var camera in cameras)
            {
                var cameraData = camera.GetComponent<UniversalAdditionalCameraData>();
                if (cameraData == null) cameraData = Undo.AddComponent<UniversalAdditionalCameraData>(camera.gameObject);
                Undo.RecordObjects(new Object[] { camera, cameraData }, "Enable VAT VFX post-processing");
                camera.allowHDR = true;
                cameraData.requiresDepthTexture = true;
                cameraData.renderPostProcessing = true;
                cameraData.volumeLayerMask |= 1 << volume.gameObject.layer;
                PrefabUtility.RecordPrefabInstancePropertyModifications(camera);
                PrefabUtility.RecordPrefabInstancePropertyModifications(cameraData);
            }
            EditorSceneManager.MarkSceneDirty(scene);
            AssetDatabase.SaveAssets();
            Debug.Log($"VAT VFX 3D: profundidade e HDR ativos; Bloom configurado para {cameras.Length} câmera(s).");
        }

        private static void EnsureFolder()
        {
            if (!AssetDatabase.IsValidFolder(Folder))
                AssetDatabase.CreateFolder("Assets/_Project/Prefabs", "Vfx3D");
        }

        private static Material MaterialAsset(string kind, Shader shader)
        {
            var path = $"{Folder}/VAT {kind} 3D.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material != null) return material;
            material = new Material(shader);
            AssetDatabase.CreateAsset(material, path);
            return material;
        }

        private static VolumeProfile BloomProfile()
        {
            var path = $"{Folder}/VAT Bloom.asset";
            var profile = AssetDatabase.LoadAssetAtPath<VolumeProfile>(path);
            if (profile == null)
            {
                profile = ScriptableObject.CreateInstance<VolumeProfile>();
                AssetDatabase.CreateAsset(profile, path);
            }
            if (!profile.TryGet<Bloom>(out _))
            {
                var bloom = profile.Add<Bloom>();
                bloom.threshold.Override(1.05f);
                bloom.intensity.Override(.58f);
                bloom.scatter.Override(.68f);
                AssetDatabase.AddObjectToAsset(bloom, profile);
                EditorUtility.SetDirty(profile);
            }
            return profile;
        }

        private static void SaveTemplate(string name, VfxId id, Material[] materials)
            => SavePrefab(name, obj => obj.AddComponent<VfxInstance3D>()
                .ConfigureTemplate(id, materials[0], materials[1], materials[2], materials[3]));

        private static void SavePrefab(string name, System.Action<GameObject> configure)
        {
            var assetPath = $"{Folder}/{name}.prefab";
            if (AssetDatabase.LoadAssetAtPath<GameObject>(assetPath) != null) return;

            var obj = new GameObject(name);
            try
            {
                configure(obj);
                PrefabUtility.SaveAsPrefabAsset(obj, assetPath);
            }
            finally
            {
                Object.DestroyImmediate(obj);
            }
        }
    }
}
