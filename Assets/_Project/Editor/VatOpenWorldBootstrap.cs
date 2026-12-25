using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using VAT.Core.World;
using VAT.Runtime.Story;
using VAT.Runtime.World;

namespace VAT.Editor
{
    public static class VatOpenWorldBootstrap
    {
        private const string Root = "Assets/_Project/";
        private const string SceneFolder = Root + "Scenes";
        private static readonly string[] Heroes = { "Shinkai", "Thomas", "Mikhail" };

        [MenuItem("VAT/Criar cena de mundo aberto")]
        private static void BuildScene()
        {
            var regions = Load<TextAsset>("Data/World/world_regions.json");
            var dungeons = Load<TextAsset>("Data/World/world_dungeons.json");
            var pois = Load<TextAsset>("Data/World/world_pois.json");
            var climates = Load<TextAsset>("Data/World/world_climate.json");
            if (!regions || !dungeons || !pois || !climates || !EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            var data = WorldDataLoader.LoadJson(regions.text, dungeons.text, pois.text, climates.text);
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            if (!AssetDatabase.IsValidFolder(SceneFolder)) AssetDatabase.CreateFolder(Root.TrimEnd('/'), "Scenes");

            var spawn = data.PointsOfInterest["camp-tree"].Point;
            var player = new GameObject("Trio").AddComponent<OpenWorldPlayerController>();
            player.gameObject.layer = 2;
            player.transform.position = new Vector3(spawn.X, data.Elevation(spawn.X, spawn.Z) + .4f, spawn.Z + 3);
            var capsule = player.GetComponent<CharacterController>();
            capsule.height = 1.8f;
            capsule.radius = .34f;
            capsule.center = Vector3.up * .92f;

            var models = new Transform[Heroes.Length];
            var templates = new DialogueStageDirector.ActorTemplate[Heroes.Length];
            for (var i = 0; i < Heroes.Length; i++)
            {
                var asset = Load<GameObject>("Art/Models/" + Heroes[i] + ".fbx");
                if (!asset) continue;
                var visual = (GameObject)PrefabUtility.InstantiatePrefab(asset, player.transform);
                models[i] = visual.transform;
                templates[i] = new DialogueStageDirector.ActorTemplate { Id = Heroes[i].ToLowerInvariant(), Visual = asset };
            }
            player.gameObject.AddComponent<WorldPartyPresentation>().Configure(player, models);
            var explorationCamera = new GameObject("Câmera de exploração", typeof(Camera), typeof(AudioListener)).GetComponent<Camera>();
            explorationCamera.tag = "MainCamera";
            explorationCamera.farClipPlane = 1600;
            explorationCamera.transform.rotation = Quaternion.Euler(20, 0, 0);
            explorationCamera.gameObject.AddComponent<WorldFollowCamera>().Configure(player.transform);
            player.SetCamera(explorationCamera.transform);
            var mapCamera = new GameObject("Câmera tática", typeof(Camera)).GetComponent<Camera>();
            mapCamera.enabled = false;

            var environment = new GameObject("Mundo contínuo");
            var manager = environment.AddComponent<WorldStreamingManager>();
            manager.Configure(player, regions, dungeons, pois, climates);
            var ground = GroundMaterial();
            manager.SetTerrainMaterial(ground);
            environment.AddComponent<WorldExplorationFeatures>().Configure(manager, player, ground);
            environment.AddComponent<TacticalMap3DController>().Configure(player, mapCamera, explorationCamera, Shader.Find("VAT/TacticalMapRelief"));
            var sun = new GameObject("Sol").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.shadows = LightShadows.Soft;
            environment.AddComponent<WorldAtmosphereController>().Configure(manager, sun);

            var origin = new GameObject("Cena no local").transform;
            var left = new GameObject("Esquerda").transform;
            var right = new GameObject("Direita").transform;
            left.SetParent(origin, false);
            right.SetParent(origin, false);
            left.localPosition = Vector3.left * 1.5f;
            right.localPosition = Vector3.right * 1.5f;
            var director = origin.gameObject.AddComponent<DialogueStageDirector>();
            director.ConfigureStage(left, right, templates.Where(t => t != null).ToArray(),
                System.Array.Empty<DialogueStageDirector.StageLocation>(), null);
            environment.AddComponent<WorldStoryInteraction>().Configure(player, director,
                Load<TextAsset>("Data/Seed/campaign_full.json"), origin);
            AddDraftLandmarks(manager, data);

            var path = AssetDatabase.GenerateUniqueAssetPath(SceneFolder + "/MundoAberto.unity");
            if (EditorSceneManager.SaveScene(scene, path))
                Selection.activeGameObject = environment;
        }

        private static void AddDraftLandmarks(WorldStreamingManager manager, WorldDatabase data)
        {
            var pairs = new[] { ("natureza", "Region_NacaoDaNatureza"), ("arvore-de-luz", "Region_ArvoreDeLuz"), ("akademia", "Region_Akademia") };
            foreach (var (id, filename) in pairs)
            {
                var asset = Load<GameObject>("Art/Models/World/" + filename + ".fbx");
                if (!asset) continue;
                var visual = (GameObject)PrefabUtility.InstantiatePrefab(asset, manager.transform);
                var center = data.Regions[id].Center;
                visual.transform.position = new Vector3(center.X, center.Y, center.Z);
                foreach (var filter in visual.GetComponentsInChildren<MeshFilter>())
                    if (filter.name == "Terreno") filter.gameObject.SetActive(false);
                manager.RegisterRegionRoot(id, visual);
            }
        }

        private static Material GroundMaterial()
        {
            var path = SceneFolder + "/World Ground.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material) return material;
            material = new Material(Shader.Find("Universal Render Pipeline/Lit"));
            material.SetTexture("_BaseMap", Load<Texture2D>("Art/Textures/Ground037_1K-JPG_Color.jpg"));
            var normal = Load<Texture2D>("Art/Textures/Ground037_1K-JPG_NormalGL.jpg");
            if (normal && AssetImporter.GetAtPath(AssetDatabase.GetAssetPath(normal)) is TextureImporter importer &&
                importer.textureType == TextureImporterType.NormalMap)
            {
                material.SetTexture("_BumpMap", normal);
                material.EnableKeyword("_NORMALMAP");
            }
            material.SetFloat("_Smoothness", .22f);
            AssetDatabase.CreateAsset(material, path);
            return material;
        }

        private static T Load<T>(string path) where T : Object => AssetDatabase.LoadAssetAtPath<T>(Root + path);
    }
}
