using System;
using System.IO;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using VAT.Runtime.Combat;

namespace VAT.Editor
{
    public static partial class VatProjectBootstrap
    {
        private const string TrainingScene = SceneFolder + "/VAT_TrainingSandbox.unity";
        private static readonly string[] TrainingHeroes = { "Mikhail", "Shinkai", "Thomas" };

        [MenuItem("VAT/Abrir Arena de Testes (Sandbox)")]
        private static void OpenTrainingSandbox() => BuildTrainingSandbox(false);

        [MenuItem("VAT/Regenerar Arena de Testes (Sandbox)")]
        private static void RebuildTrainingSandbox() => BuildTrainingSandbox(true);

        private static void BuildTrainingSandbox(bool rebuild)
        {
            if (EditorApplication.isPlayingOrWillChangePlaymode)
            {
                Debug.LogWarning("VAT: saia do Play Mode antes de abrir a arena de testes.");
                return;
            }
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            bool exists = AssetDatabase.LoadAssetAtPath<SceneAsset>(TrainingScene) != null;
            if (exists && !rebuild)
            {
                EditorSceneManager.OpenScene(TrainingScene);
                return;
            }
            if (exists && !EditorUtility.DisplayDialog("Regenerar arena de testes?",
                "Isso substitui a cena gerada e quaisquer alterações manuais nela.", "Regenerar", "Cancelar"))
                return;

            var shader = Shader.Find(ShaderName);
            var lit = Shader.Find(LitShaderName);
            var profile = Load<VolumeProfile>("Settings/VAT_AnimeVolumeProfile.asset");
            var clips = Load<TextAsset>("Art/Animations/MikhailMotion.txt");
            var trioModels = TrainingHeroes.Select(name => Load<GameObject>(
                $"{WebModels}/{name.ToLowerInvariant()}/model.fbx")).ToArray();
            var floorMaps = LoadSurface("Ground037_1K-JPG_Color.jpg", "Ground037_1K-JPG_NormalGL.jpg",
                "Ground037_1K-JPG_AmbientOcclusion.jpg");
            if (shader == null || lit == null || profile == null || clips == null ||
                !floorMaps.IsValid || trioModels.Any(model => model == null))
            {
                Debug.LogError("VAT: faltam shaders, perfil URP, trilhas, texturas ou modelos para gerar a arena.");
                return;
            }
            var catalog = AssetDatabase.FindAssets("t:Model", new[] { Root + "/" + WebModels })
                .Select(AssetDatabase.GUIDToAssetPath)
                .Where(path => path.EndsWith("/model.fbx", StringComparison.Ordinal))
                .Select(path => new TrainingSandboxUI.ImportedCharacter
                {
                    Id = Path.GetFileName(Path.GetDirectoryName(path)),
                    Model = AssetDatabase.LoadAssetAtPath<GameObject>(path)
                })
                .Where(entry => !TrainingHeroes.Contains(entry.Id, StringComparer.OrdinalIgnoreCase))
                .OrderBy(entry => entry.Id, StringComparer.OrdinalIgnoreCase)
                .ToArray();

            if (!AssetDatabase.IsValidFolder(SceneFolder)) AssetDatabase.CreateFolder(Root, "Scenes");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            CreateLighting();
            var volume = new GameObject("Pós-processamento anime").AddComponent<Volume>();
            volume.isGlobal = true;
            volume.sharedProfile = profile;

            var arena = new GameObject("Arena de testes");
            var floor = CreateEnvironmentMaterial(lit, "Treino Piso PBR", new Color(.68f, .70f, .74f), floorMaps, new Vector2(10, 10));
            var border = CreateMaterial(lit, "Treino Limites", new Color(.21f, .24f, .29f));
            Primitive("Piso", PrimitiveType.Plane, arena.transform, Vector3.zero, new Vector3(3, 1, 3), floor);
            for (int side = -1; side <= 1; side += 2)
            {
                Primitive("Limite lateral", PrimitiveType.Cube, arena.transform, new Vector3(side * 14.8f, .4f, 0),
                    new Vector3(.4f, .8f, 30), border);
                Primitive("Limite frontal", PrimitiveType.Cube, arena.transform, new Vector3(0, .4f, side * 14.8f),
                    new Vector3(29.6f, .8f, .4f), border);
            }

            var dummySpawn = Anchor("Posição do dummy", arena.transform, new Vector3(0, .02f, 1.15f));
            var dummy = CreateFighter("Dummy", arena.transform, dummySpawn.position, out var dummyVisual);
            var dummyMaterial = CreateMaterial(shader, "Treino Dummy", new Color(.45f, .26f, .18f));
            Primitive("Alvo", PrimitiveType.Capsule, dummyVisual, new Vector3(0, .89f, 0),
                new Vector3(.55f, .88f, .55f), dummyMaterial, false);

            var view = new GameObject("Câmera de treino");
            view.tag = "MainCamera";
            var camera = view.AddComponent<Camera>();
            camera.allowHDR = true;
            camera.GetUniversalAdditionalCameraData().renderPostProcessing = true;
            view.AddComponent<AudioListener>();
            var rig = view.AddComponent<ArenaCameraRig>();
            var catalogFighter = CreateFighter("Modelo importado", arena.transform, new Vector3(0, .02f, -1.15f), out var catalogVisual);
            catalogFighter.Configure(dummy, view.transform, false);
            catalogFighter.gameObject.SetActive(false);
            var fighters = new FighterController[TrainingHeroes.Length];
            for (int i = 0; i < fighters.Length; i++)
            {
                var fighter = CreateHero(TrainingHeroes[i], trioModels[i], arena.transform, new Vector3(0, .02f, -1.15f), clips).Fighter;
                fighter.Configure(dummy, view.transform, false);
                fighter.gameObject.SetActive(i == 0);
                fighters[i] = fighter;
            }

            var panel = arena.AddComponent<TrainingSandboxUI>();
            panel.Configure(fighters, catalog, dummy, rig, dummySpawn, catalogFighter: catalogFighter, catalogVisual: catalogVisual);
            if (!EditorSceneManager.SaveScene(scene, TrainingScene))
            {
                Debug.LogError("VAT: não foi possível salvar a arena de testes.");
                return;
            }
            AssetDatabase.SaveAssets();
            Selection.activeGameObject = arena;
            Debug.Log("VAT: arena de testes pronta. Pressione Play.");
        }
    }
}
