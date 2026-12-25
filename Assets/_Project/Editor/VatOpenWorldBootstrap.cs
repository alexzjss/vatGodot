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
            var tree = data.Regions["arvore-de-luz"].Center;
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
            explorationCamera.farClipPlane = 3700;
            explorationCamera.clearFlags = CameraClearFlags.Skybox;
            var heading = Mathf.Atan2(tree.X - spawn.X, tree.Z - spawn.Z) * Mathf.Rad2Deg;
            explorationCamera.transform.rotation = Quaternion.Euler(0, heading, 0);
            var follow = explorationCamera.gameObject.AddComponent<WorldFollowCamera>();
            follow.Configure(player.transform);
            follow.SetHeading(heading);
            player.SetCamera(explorationCamera.transform);
            var mapCamera = new GameObject("Câmera tática", typeof(Camera)).GetComponent<Camera>();
            mapCamera.enabled = false;

            var environment = new GameObject("Mundo contínuo");
            var manager = environment.AddComponent<WorldStreamingManager>();
            manager.Configure(player, regions, dungeons, pois, climates);
            var ground = GroundMaterial();
            manager.SetTerrainMaterial(ground);
            var grass = SceneMaterial("World Grass", "VAT/WorldGrass");
            if (grass && !grass.GetTexture("_BaseMap"))
            {
                grass.SetTexture("_BaseMap", Load<Texture2D>("Art/Textures/Ground037_1K-JPG_Color.jpg"));
                EditorUtility.SetDirty(grass);
            }
            manager.SetGrassMaterial(grass);
            environment.AddComponent<OpenWorldHudController>().Configure(player);
            environment.AddComponent<WorldExplorationFeatures>().Configure(manager, player, ground);
            environment.AddComponent<TacticalMap3DController>().Configure(player, mapCamera, explorationCamera, Shader.Find("VAT/TacticalMapRelief"));
            var sun = new GameObject("Sol").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.shadows = LightShadows.Soft;
            var atmosphere = environment.AddComponent<WorldAtmosphereController>();
            atmosphere.Configure(manager, sun);
            atmosphere.SetSkyMaterial(SceneMaterial("World Vista Sky", "VAT/WorldVistaSky"));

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
            AddDraftLandmarks(manager.transform, data);

            var path = AssetDatabase.GenerateUniqueAssetPath(SceneFolder + "/MundoAberto.unity");
            if (EditorSceneManager.SaveScene(scene, path))
                Selection.activeGameObject = environment;
        }

        private static void AddDraftLandmarks(Transform parent, WorldDatabase data)
        {
            var pairs = new[] { ("natureza", "Region_NacaoDaNatureza"), ("arvore-de-luz", "Region_ArvoreDeLuz"), ("akademia", "Region_Akademia") };
            foreach (var (id, filename) in pairs)
            {
                var asset = Load<GameObject>("Art/Models/World/" + filename + ".fbx");
                var center = data.Regions[id].Center;
                var origin = new Vector3(center.X, center.Y, center.Z);
                if (asset)
                {
                    var visual = (GameObject)PrefabUtility.InstantiatePrefab(asset, parent);
                    visual.transform.position = origin;
                    foreach (var filter in visual.GetComponentsInChildren<MeshFilter>())
                    {
                        if (filter.name == "Terreno") filter.gameObject.SetActive(false);
                        else if (filter.name.StartsWith("Penhasco", System.StringComparison.Ordinal))
                            filter.gameObject.AddComponent<MeshCollider>().sharedMesh = filter.sharedMesh;
                    }
                    continue;
                }
                if (id == "natureza") continue;

                var root = new GameObject(data.Regions[id].Name).transform;
                root.SetParent(parent, false);
                root.position = origin;
                if (id == "arvore-de-luz")
                {
                    var bark = VistaMaterial("World Bark", new Color(.38f, .23f, .13f));
                    var canopy = VistaMaterial("World Canopy", new Color(.81f, .64f, .28f));
                    VistaShape(root, PrimitiveType.Cylinder, Vector3.up * 37, new Vector3(15, 37, 15), Quaternion.identity, bark);
                    for (var i = 0; i < 9; i++)
                    {
                        var arm = Quaternion.Euler(0, i * 137.5f, 0);
                        var reach = 12 + (i % 3) * 7;
                        var height = 62 + (i % 4) * 7;
                        VistaShape(root, PrimitiveType.Cylinder, arm * new Vector3(0, height - 11, reach * .5f),
                            new Vector3(4, 16, 4), arm * Quaternion.Euler(48, 0, 0), bark);
                        VistaShape(root, PrimitiveType.Sphere, arm * new Vector3(0, height, reach),
                            new Vector3(34, 24, 35), arm, canopy);
                    }
                }
                else
                {
                    var stone = VistaMaterial("World Masonry", new Color(.77f, .7f, .58f));
                    var roof = VistaMaterial("World Slate", new Color(.25f, .4f, .49f));
                    VistaShape(root, PrimitiveType.Cube, new Vector3(0, 5, -13), new Vector3(54, 10, 22), Quaternion.identity, stone);
                    for (var i = -1; i <= 1; i++)
                    {
                        var x = i * 23;
                        var h = i == 0 ? 60 : 45;
                        VistaShape(root, PrimitiveType.Cylinder, new Vector3(x, h / 2, -13),
                            new Vector3(12, h / 2, 12), Quaternion.identity, stone);
                        VistaShape(root, PrimitiveType.Sphere, new Vector3(x, h, -13),
                            new Vector3(14, 18, 14), Quaternion.identity, roof);
                    }
                }
            }
        }

        private static void VistaShape(Transform parent, PrimitiveType type, Vector3 position, Vector3 scale,
            Quaternion rotation, Material material)
        {
            var obj = GameObject.CreatePrimitive(type);
            obj.transform.SetParent(parent, false);
            obj.transform.SetLocalPositionAndRotation(position, rotation);
            obj.transform.localScale = scale;
            obj.GetComponent<Renderer>().sharedMaterial = material;
            Object.DestroyImmediate(obj.GetComponent<Collider>());
        }

        private static Material VistaMaterial(string name, Color tint)
        {
            var material = SceneMaterial(name, "Universal Render Pipeline/Lit");
            if (material && !material.GetTexture("_BaseMap"))
            {
                material.color = tint;
                material.SetTexture("_BaseMap", Load<Texture2D>("Art/Textures/aerial_rocks_02_diff_1k.jpg"));
                EditorUtility.SetDirty(material);
            }
            return material;
        }

        private static Material SceneMaterial(string name, string shaderName)
        {
            var path = SceneFolder + "/" + name + ".mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material) return material;
            var shader = Shader.Find(shaderName);
            if (!shader) return null;
            material = new Material(shader);
            AssetDatabase.CreateAsset(material, path);
            return material;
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
