using System;
using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.Rigging;
using VAT.Core.Story;
using VAT.Runtime.Characters;
using VAT.Runtime.Combat;
using VAT.Runtime.Rigging;
using VAT.Runtime.Story;
using VAT.Runtime.VerticalSlice;

namespace VAT.Editor
{
    public static class VatProjectBootstrap
    {
        private const string Root = "Assets/_Project";
        private const string SceneFolder = Root + "/Scenes";
        private const string ShaderName = "VAT/AnimeCelLit";
        private static readonly string[] HeroNames = { "Shinkai", "Thomas", "Mikhail" };

        [MenuItem("VAT/Bootstrap Vertical Slice Scene")]
        private static void Bootstrap()
        {
            var shader = Shader.Find(ShaderName);
            var models = HeroNames.Select(name => Load<GameObject>($"Art/Models/{name}.fbx")).ToArray();
            var campaignSeed = Load<TextAsset>("Data/Seed/campaign_full.json");
            var trioSeed = Load<TextAsset>("Data/Seed/trio_kit.json");
            var battlesSeed = Load<TextAsset>("Data/Seed/battles_full.json");
            var ground = Load<Texture2D>("Art/Textures/Ground037_1K-JPG_Color.jpg");
            var rock = Load<Texture2D>("Art/Textures/aerial_rocks_02_diff_1k.jpg");
            if (shader == null || models.Any(model => model == null) || campaignSeed == null || trioSeed == null ||
                battlesSeed == null || ground == null || rock == null)
            {
                Debug.LogError("VAT: não foi possível carregar o shader, um FBX, um seed ou uma textura CC0.");
                return;
            }

            var mannequin = Load<GameObject>("Art/Rigging/VAT_HumanoidMasterRig_Preview.fbx");
            var controller = VatAnimatorBuilder.Build();
            if (mannequin == null || controller == null)
            {
                Debug.LogError("VAT: falta o manequim do esqueleto mestre ou o Animator Controller.");
                return;
            }

            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            if (!AssetDatabase.IsValidFolder(SceneFolder)) AssetDatabase.CreateFolder(Root, "Scenes");
            var prologues = LoreSeedLoader.LoadCampaignJson(campaignSeed.text).Acts.Single(act => act.Id == "prologos");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            CreateLighting();

            var arena = new GameObject("Ataque ao bunker");
            var groundMaterial = CreateMaterial(shader, "Arena Ground", new Color(.74f, .76f, .79f), ground, new Vector2(8, 8));
            var rockMaterial = CreateMaterial(shader, "Arena Rock", new Color(.50f, .58f, .66f), rock, new Vector2(3, 2));
            var enemyMaterial = CreateMaterial(shader, "Omega Armor Proxy", new Color(.15f, .20f, .30f));
            var flameMaterial = CreateMaterial(shader, "Omega Flame Proxy", new Color(.13f, .54f, .94f));
            var cloth = CreateMaterial(shader, "Stage Cast Proxy", new Color(.29f, .28f, .33f));
            Primitive("Chão", PrimitiveType.Plane, arena.transform, Vector3.zero, new Vector3(3, 1, 3), groundMaterial);
            Primitive("Muro do bunker", PrimitiveType.Cube, arena.transform, new Vector3(0, 1.5f, 8),
                new Vector3(20, 3, 1), rockMaterial);
            Primitive("Limite da arena", PrimitiveType.Cube, arena.transform, new Vector3(0, .45f, -10),
                new Vector3(20, .9f, 1), rockMaterial);
            for (int side = -1; side <= 1; side += 2)
            {
                Primitive("Parede lateral", PrimitiveType.Cube, arena.transform, new Vector3(side * 8, 1.5f, -1),
                    new Vector3(1, 3, 18), rockMaterial);
                Primitive("Pilar da entrada", PrimitiveType.Cube, arena.transform, new Vector3(side * 4, 2, 6.8f),
                    new Vector3(1.1f, 4, 1.2f), rockMaterial);
            }
            var heroSpawn = Anchor("Entrada do trio", arena.transform, new Vector3(0, .02f, -3.4f));
            var enemySpawn = Anchor("Entrada de Ômega", arena.transform, new Vector3(0, .02f, 3.4f));
            var heroes = new PrologueVerticalSliceController.HeroActor[models.Length];
            for (int i = 0; i < models.Length; i++)
                heroes[i] = CreateHero(HeroNames[i], models[i], shader, controller, arena.transform, heroSpawn.position);
            var enemy = CreateFighter("Ômega", arena.transform, enemySpawn.position, out var enemyVisual);
            CreateBossVisual(enemy, enemyVisual, mannequin, controller, enemyMaterial, flameMaterial);

            var stage = new GameObject("Palco dos prólogos");
            stage.transform.position = new Vector3(0, 0, -48);
            var left = Anchor("Heróis", stage.transform, new Vector3(-.63f, .03f, 0));
            var right = Anchor("Outros personagens", stage.transform, new Vector3(.63f, .03f, .04f));
            var stageView = Anchor("Enquadramento do prólogo", stage.transform, new Vector3(0, 1.38f, -4.45f));
            stageView.localRotation = Quaternion.Euler(5, 0, 0);
            var director = stage.AddComponent<DialogueStageDirector>();

            var proxy = Anchor("Modelo temporário de NPC", stage.transform, Vector3.zero);
            CreateMannequin(mannequin, proxy, controller, cloth);
            proxy.gameObject.SetActive(false);
            // Cópias inativas: os atores do palco despertam em pose de bind, não no meio de um golpe.
            var templates = heroes.Select(hero =>
            {
                var template = UnityEngine.Object.Instantiate(hero.Visual.gameObject, stage.transform);
                template.name = $"Ator {hero.Id}";
                template.SetActive(false);
                return new DialogueStageDirector.ActorTemplate { Id = hero.Id, Visual = template };
            }).ToArray();
            var locations = prologues.Chapters.SelectMany((chapter, index) =>
            {
                var backdrop = CreateStageBackdrop(stage.transform, shader, ground, rock, index);
                return chapter.Dialogue.Select(line => line.LocationId).Distinct().Select(id =>
                    new DialogueStageDirector.StageLocation { Id = id, Backdrop = backdrop });
            }).ToArray();
            director.ConfigureStage(left, right, templates, locations, proxy.gameObject);

            var view = new GameObject("Câmera do prólogo e da arena");
            view.tag = "MainCamera";
            view.transform.SetPositionAndRotation(stageView.position, stageView.rotation);
            var lens = view.AddComponent<Camera>();
            lens.fieldOfView = 54;
            lens.farClipPlane = 38;
            view.AddComponent<AudioListener>();
            var rig = view.AddComponent<ArenaCameraRig>();
            var runtime = new GameObject("Fluxo do prólogo").AddComponent<PrologueVerticalSliceController>();
            runtime.Configure(campaignSeed, trioSeed, battlesSeed, director, rig, stageView, stage, arena,
                heroes, enemy, enemyVisual, heroSpawn, enemySpawn);
            arena.SetActive(false);

            var path = AssetDatabase.GenerateUniqueAssetPath($"{SceneFolder}/VerticalSlice.unity");
            if (!EditorSceneManager.SaveScene(scene, path))
            {
                Debug.LogError($"VAT: não foi possível salvar a cena em {path}.");
                return;
            }
            AssetDatabase.SaveAssets();
            Selection.activeGameObject = runtime.gameObject;
            Debug.Log($"VAT: vertical slice criada em {path}. Pressione Play para iniciar o Prólogo A.");
        }

        private static T Load<T>(string path) where T : UnityEngine.Object =>
            AssetDatabase.LoadAssetAtPath<T>($"{Root}/{path}");

        private static void CreateLighting()
        {
            var sun = new GameObject("Luz da arena").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.shadows = LightShadows.Soft;
            sun.intensity = 1.25f;
            sun.transform.rotation = Quaternion.Euler(47, -35, 0);
            RenderSettings.sun = sun;
            RenderSettings.ambientMode = AmbientMode.Flat;
            RenderSettings.ambientLight = new Color(.55f, .50f, .58f);
        }

        private static Transform Anchor(string name, Transform parent, Vector3 localPosition)
        {
            var anchor = new GameObject(name).transform;
            anchor.SetParent(parent, false);
            anchor.localPosition = localPosition;
            return anchor;
        }

        private static GameObject Primitive(string name, PrimitiveType type, Transform parent, Vector3 localPosition,
            Vector3 scale, Material material, bool collide = true)
        {
            var obj = GameObject.CreatePrimitive(type);
            obj.name = name;
            obj.transform.SetParent(parent, false);
            obj.transform.localPosition = localPosition;
            obj.transform.localScale = scale;
            obj.GetComponent<Renderer>().sharedMaterial = material;
            if (!collide) UnityEngine.Object.DestroyImmediate(obj.GetComponent<Collider>());
            return obj;
        }

        private static PrologueVerticalSliceController.HeroActor CreateHero(string name, GameObject model,
            Shader shader, RuntimeAnimatorController controller, Transform parent, Vector3 position)
        {
            var fighter = CreateFighter(name, parent, position, out var visual);
            var skin = (GameObject)PrefabUtility.InstantiatePrefab(model, visual);
            foreach (var renderer in skin.GetComponentsInChildren<Renderer>(true))
            {
                var palette = renderer.sharedMaterials.Select(source =>
                {
                    var slot = source != null ? source.name : "Default";
                    var color = source != null && source.HasProperty("_BaseColor") ? source.GetColor("_BaseColor")
                        : source != null && source.HasProperty("_Color") ? source.color : Color.gray;
                    return CreateFighterMaterial(name, shader, slot, color);
                }).ToArray();
                renderer.sharedMaterials = palette;
            }
            BindCharacter(fighter, Rig(skin, controller));
            return new PrologueVerticalSliceController.HeroActor
                { Id = name.ToLowerInvariant(), Fighter = fighter, Visual = visual };
        }

        private static Material CreateFighterMaterial(string hero, Shader shader, string slot, Color color)
        {
            var part = slot.StartsWith("VAT_", StringComparison.Ordinal) ? slot.Substring(4) : slot;
            var map = part switch
            {
                "face" => "Face",
                "iris" => "Iris",
                "hair-blue" or "hair-blue-light" or "hair-dark" or "hair-dark-light" or
                    "hair-white" or "hair-white-light" => "Hair",
                "coal" or "coal-edge" or "shirt" or "shirt-shadow" or "navy" or "navy-edge" or
                    "dark-blue" or "ivory" or "ivory-shadow" or "green" or "green-edge" or
                    "wrap" or "wrap-shadow" or "leather" => "Cloth",
                _ => null
            };
            var folder = $"Art/Textures/Characters/{hero}";
            var albedo = map == null ? null : Load<Texture2D>($"{folder}/{map}.png");
            if (albedo != null && (map == "Face" || map == "Iris")) color = Color.white;
            var material = CreateMaterial(shader, $"Fighter {hero} {SafeName(slot)}", color, albedo);
            material.SetColor("_BaseColor", color);
            material.SetTexture("_BaseMap", albedo);
            var normal = map == "Cloth" ? Load<Texture2D>($"{folder}/ClothNormal.png") : null;
            material.SetTexture("_BumpMap", normal);
            if (normal != null) material.EnableKeyword("_NORMALMAP");
            else material.DisableKeyword("_NORMALMAP");
            EditorUtility.SetDirty(material);
            return material;
        }

        private static FighterController CreateFighter(string name, Transform parent, Vector3 worldPosition,
            out Transform visual)
        {
            var root = Anchor(name, parent, Vector3.zero);
            root.position = worldPosition;
            var body = root.gameObject.AddComponent<CharacterController>();
            body.height = 1.8f;
            body.radius = .30f;
            body.center = new Vector3(0, .9f, 0);
            visual = Anchor("Visual", root, Vector3.zero);
            return root.gameObject.AddComponent<FighterController>();
        }

        private static Animator Rig(GameObject skin, RuntimeAnimatorController controller)
        {
            var animator = skin.GetComponent<Animator>();
            if (animator == null) animator = skin.AddComponent<Animator>();
            animator.runtimeAnimatorController = controller;
            animator.applyRootMotion = false;
            PrefabUtility.RecordPrefabInstancePropertyModifications(animator);
            skin.AddComponent<SkeletonSocketBinder>();
            skin.AddComponent<JointConstraintEnforcer>();
            return animator;
        }

        private static void BindCharacter(FighterController fighter, Animator animator)
        {
            var driver = fighter.gameObject.AddComponent<VatCharacterAnimator>();
            driver.Bind(animator);
            fighter.BindAnimator(driver);
        }

        private static GameObject CreateMannequin(GameObject model, Transform parent,
            RuntimeAnimatorController controller, Material material)
        {
            var skin = (GameObject)PrefabUtility.InstantiatePrefab(model, parent);
            foreach (var renderer in skin.GetComponentsInChildren<Renderer>(true))
                renderer.sharedMaterials = renderer.sharedMaterials.Select(_ => material).ToArray();
            Rig(skin, controller);
            return skin;
        }

        private static void CreateBossVisual(FighterController boss, Transform parent, GameObject mannequin,
            RuntimeAnimatorController controller, Material armor, Material energy)
        {
            var skin = CreateMannequin(mannequin, parent, controller, armor);
            skin.transform.localScale *= HumanoidSkeletonSpec.Preset("Boss_Tall").Height /
                HumanoidSkeletonSpec.Preset(HumanoidSkeletonSpec.DefaultPreset).Height;
            BindCharacter(boss, skin.GetComponent<Animator>());

            var flame = new GameObject("Brasa azul");
            Primitive("Núcleo", PrimitiveType.Sphere, flame.transform, new Vector3(0, 0, .05f),
                new Vector3(.20f, .24f, .10f), energy, false);
            var binder = skin.GetComponent<SkeletonSocketBinder>();
            binder.Refresh();
            binder.Attach(flame, EquipmentKind.ChestEffect);
        }

        private static GameObject CreateStageBackdrop(Transform stage, Shader shader, Texture2D ground,
            Texture2D rock, int index)
        {
            var palette = new[] { new Color(.20f, .48f, .55f), new Color(.54f, .52f, .58f), new Color(.43f, .30f, .26f) };
            var backdrop = Anchor($"Cenografia do Prólogo {(char)('A' + index)}", stage, Vector3.zero).gameObject;
            var backdropMaterial = CreateMaterial(shader, $"Stage {index + 1} Backdrop", palette[index],
                rock, new Vector2(3, 2));
            var groundMaterial = CreateMaterial(shader, $"Stage {index + 1} Ground", palette[index],
                ground, new Vector2(4, 4));
            Primitive("Piso", PrimitiveType.Plane, backdrop.transform, Vector3.zero,
                new Vector3(1.5f, 1, 1.5f), groundMaterial, false);
            Primitive("Fundo", PrimitiveType.Cube, backdrop.transform, new Vector3(0, 2, 2.4f),
                new Vector3(8, 4, .5f), backdropMaterial, false);
            for (int column = -2; column <= 2; column++)
                Primitive("Coluna", index == 0 ? PrimitiveType.Cylinder : PrimitiveType.Cube,
                    backdrop.transform, new Vector3(1.55f * column, 1.75f, 1.8f),
                    new Vector3(.37f, index == 0 ? 1.75f : 3.5f, .42f), backdropMaterial, false);
            backdrop.SetActive(false);
            return backdrop;
        }

        private static string SafeName(string name) =>
            string.Concat(name.Select(character => char.IsLetterOrDigit(character) ? character : '-'));

        private static Material CreateMaterial(Shader shader, string name, Color color, Texture2D map = null,
            Vector2? repeat = null)
        {
            var path = $"{SceneFolder}/{name}.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material != null) return material;
            material = new Material(shader) { name = name };
            material.SetColor("_BaseColor", color);
            if (map != null) material.SetTexture("_BaseMap", map);
            if (repeat.HasValue) material.SetTextureScale("_BaseMap", repeat.Value);
            AssetDatabase.CreateAsset(material, path);
            return material;
        }
    }
}
