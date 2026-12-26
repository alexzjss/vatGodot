using System.Linq;
using UnityEditor;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.Rendering;
using UnityEngine.Rendering.Universal;
using VAT.Core.Combat;
using VAT.Core.Story;
using VAT.Runtime.Combat;
using VAT.Runtime.Story;
using VAT.Runtime.VerticalSlice;

namespace VAT.Editor
{
    public static partial class VatProjectBootstrap
    {
        private const string Root = "Assets/_Project";
        private const string SceneFolder = Root + "/Scenes";
        private const string ShaderName = "VAT/AnimeCelLit";
        private const string LitShaderName = "Universal Render Pipeline/Lit";
        private const string SkyShaderName = "VAT/AnimeSky";
        private const string WebModels = "Art/Models/ImportedFromWeb";
        private static readonly string[] HeroNames = { "Shinkai", "Thomas", "Mikhail" };

        [MenuItem("VAT/Bootstrap Vertical Slice Scene")]
        private static void Bootstrap()
        {
            var shader = Shader.Find(ShaderName);
            var lit = Shader.Find(LitShaderName);
            var sky = Shader.Find(SkyShaderName);
            var models = HeroNames.Select(name => Load<GameObject>($"{WebModels}/{name.ToLowerInvariant()}/model.fbx")).ToArray();
            var bossModel = Load<GameObject>($"{WebModels}/omega/model.fbx");
            var profile = Load<VolumeProfile>("Settings/VAT_AnimeVolumeProfile.asset");
            var mikhailMotion = Load<TextAsset>("Art/Animations/MikhailMotion.txt");
            var campaignSeed = Load<TextAsset>("Data/Seed/campaign_full.json");
            var trioSeed = Load<TextAsset>("Data/Seed/trio_kit.json");
            var battlesSeed = Load<TextAsset>("Data/Seed/battles_full.json");
            var ground = LoadSurface("Ground037_1K-JPG_Color.jpg", "Ground037_1K-JPG_NormalGL.jpg",
                "Ground037_1K-JPG_AmbientOcclusion.jpg");
            var rock = LoadSurface("aerial_rocks_02_diff_1k.jpg", "aerial_rocks_02_nor_gl_1k.jpg",
                "aerial_rocks_02_ao_1k.jpg");
            var techniqueShader = Shader.Find("VAT/Anime VFX Trail");
            if (shader == null || techniqueShader == null || lit == null || sky == null ||
                profile == null || models.Any(model => model == null) ||
                bossModel == null || campaignSeed == null || trioSeed == null || battlesSeed == null ||
                !ground.IsValid || !rock.IsValid || mikhailMotion == null)
            {
                Debug.LogError("VAT: faltou carregar um shader, o perfil URP, um FBX, um seed ou uma textura CC0.");
                return;
            }

            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            if (!AssetDatabase.IsValidFolder(SceneFolder)) AssetDatabase.CreateFolder(Root, "Scenes");
            var prologues = LoreSeedLoader.LoadCampaignJson(campaignSeed.text).Acts.Single(act => act.Id == "prologos");
            var scene = EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            CreateLighting(sky);
            var volume = new GameObject("Pós-processamento anime").AddComponent<Volume>();
            volume.isGlobal = true;
            volume.sharedProfile = profile;

            var arena = new GameObject("Ataque ao bunker");
            var groundMaterial = CreateEnvironmentMaterial(lit, "Arena Ground", new Color(.89f, .88f, .84f), ground, new Vector2(8, 8));
            var rockMaterial = CreateEnvironmentMaterial(lit, "Arena Rock", new Color(.67f, .71f, .77f), rock, new Vector2(3, 2));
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
                heroes[i] = CreateHero(HeroNames[i], models[i], arena.transform, heroSpawn.position, mikhailMotion);
            var enemy = CreateFighter("Ômega", arena.transform, enemySpawn.position, out var enemyVisual);
            PlaceImportedModel(InstantiateImportedModel(bossModel, enemyVisual), enemyVisual);

            var stage = new GameObject("Palco dos prólogos");
            stage.transform.position = new Vector3(0, 0, -48);
            var left = Anchor("Heróis", stage.transform, new Vector3(-.63f, .03f, 0));
            var right = Anchor("Outros personagens", stage.transform, new Vector3(.63f, .03f, .04f));
            var stageView = Anchor("Enquadramento do prólogo", stage.transform, new Vector3(0, 1.38f, -4.45f));
            stageView.localRotation = Quaternion.Euler(5, 0, 0);
            var director = stage.AddComponent<DialogueStageDirector>();

            var proxy = Anchor("Modelo temporário de NPC", stage.transform, Vector3.zero);
            Primitive("Corpo", PrimitiveType.Capsule, proxy, new Vector3(0, .77f, 0),
                new Vector3(.34f, .65f, .24f), cloth, false);
            Primitive("Capuz", PrimitiveType.Sphere, proxy, new Vector3(0, 1.48f, 0),
                new Vector3(.26f, .30f, .25f), cloth, false);
            proxy.gameObject.SetActive(false);
            var templates = heroes.Select(hero => new DialogueStageDirector.ActorTemplate
                { Id = hero.Id, Visual = hero.Visual.gameObject }).ToArray();
            var locations = prologues.Chapters.SelectMany((chapter, index) =>
            {
                var backdrop = CreateStageBackdrop(stage.transform, lit, ground, rock, index);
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
            ConfigureAtmosphereCamera(lens);
            view.AddComponent<AudioListener>();
            var rig = view.AddComponent<ArenaCameraRig>();
            var runtime = new GameObject("Fluxo do prólogo").AddComponent<PrologueVerticalSliceController>();
            runtime.Configure(campaignSeed, trioSeed, battlesSeed, director, rig, stageView, stage, arena,
                heroes, enemy, enemyVisual, heroSpawn, enemySpawn);
            var training = arena.AddComponent<TrainingSandboxUI>();
            training.Configure(heroes.Select(hero => hero.Fighter).ToArray(), System.Array.Empty<TrainingSandboxUI.ImportedCharacter>(),
                enemy, rig, enemySpawn, runtime);
            runtime.SetTrainingPanel(training);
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

        private static void ConfigureAtmosphereCamera(Camera camera)
        {
            camera.clearFlags = CameraClearFlags.Skybox;
            camera.allowHDR = true;
            var additionalData = camera.GetUniversalAdditionalCameraData();
            additionalData.renderPostProcessing = true;
            additionalData.renderShadows = true;
        }

        private static void CreateLighting(Shader skyShader)
        {
            var sun = new GameObject("Sol de fim de tarde").AddComponent<Light>();
            sun.type = LightType.Directional;
            sun.shadows = LightShadows.Soft;
            sun.shadowStrength = .91f;
            sun.intensity = 1.77f;
            sun.color = new Color(1f, .88f, .72f);
            sun.transform.rotation = Quaternion.Euler(23, -52, 0);
            RenderSettings.sun = sun;
            const string skyPath = SceneFolder + "/Golden Hour Sky.mat";
            var sky = AssetDatabase.LoadAssetAtPath<Material>(skyPath);
            if (sky == null)
            {
                sky = new Material(skyShader) { name = "Golden Hour Sky" };
                AssetDatabase.CreateAsset(sky, skyPath);
            }
            sky.SetVector("_SunDirection", -sun.transform.forward);
            EditorUtility.SetDirty(sky);
            RenderSettings.skybox = sky;
            RenderSettings.ambientMode = AmbientMode.Trilight;
            RenderSettings.ambientSkyColor = new Color(.51f, .64f, .85f);
            RenderSettings.ambientEquatorColor = new Color(.78f, .65f, .56f);
            RenderSettings.ambientGroundColor = new Color(.34f, .39f, .53f);
            RenderSettings.fog = true;
            RenderSettings.fogMode = FogMode.ExponentialSquared;
            RenderSettings.fogColor = sky.GetColor("_Horizon");
            RenderSettings.fogDensity = .05f;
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
            Transform parent, Vector3 position, TextAsset mikhailMotion)
        {
            var fighter = CreateFighter(name, parent, position, out var visual);
            var id = name.ToLowerInvariant();
            var skin = InstantiateImportedModel(model, visual);
            if (!MikhailMotionBuilder.Attach(fighter, skin, mikhailMotion, id))
                PlaceImportedModel(skin, visual);
            else if (id != "mikhail")
                AttachTechniqueKit(fighter, skin, id == "shinkai" ? TrioKit.Shinkai : TrioKit.Thomas);
            return new PrologueVerticalSliceController.HeroActor
                { Id = id, Fighter = fighter, Visual = visual };
        }

        private static void AttachTechniqueKit(FighterController fighter, GameObject skin, TrioKit kit)
        {
            var bones = skin.GetComponentsInChildren<Transform>(true);
            Transform Bone(string name) => bones.First(t => t.name == name);
            var root = fighter.transform;
            var limbs = new[] { "upL", "foL", "haL", "upR", "foR", "haR",
                "thL", "shL", "ftL", "thR", "shR", "ftR" }.Select(Bone).ToArray();
            var palmL = MikhailMotionBuilder.Palm(bones, root, limbs[2], "L");
            var palmR = MikhailMotionBuilder.Palm(bones, root, limbs[5], "R");
            var distal = Bone("f12R");
            var digit = (distal.position - Bone("f11R").position).normalized;
            var index = MikhailMotionBuilder.Socket("IndexPad_R", distal,
                distal.position + digit * .018f + palmR.forward * .008f, (digit + palmR.forward * .28f).normalized);
            var knuckles = MikhailMotionBuilder.Socket("IndexMiddleKnuckles_R", limbs[5],
                (Bone("f10R").position + Bone("f20R").position) * .5f - palmR.forward * .014f, -palmR.forward);
            Transform Sole(string side, bool heel = false)
            {
                var foot = Bone("ft" + side);
                var position = foot.position + root.forward * (heel ? -.035f : .09f) - root.up * .045f;
                return MikhailMotionBuilder.Socket(heel ? "Heel_" + side : "Sole_" + side, foot, position, -root.up);
            }

            Transform guard = null, tip = null;
            if (kit == TrioKit.Shinkai)
            {
                var weapon = Bone("Weapon_R");
                tip = weapon.Find("Blade Trail");
                guard = MikhailMotionBuilder.Socket("BladeEdgeBase", weapon,
                    Vector3.Lerp(weapon.position, tip.position, .18f), (tip.position - weapon.position).normalized);
            }
            var fx = CreateMaterial(Shader.Find("VAT/Anime VFX Trail"), $"Technique {kit}",
                kit == TrioKit.Shinkai ? new Color(.92f, .76f, .39f) : new Color(.37f, .72f, .25f));
            fighter.gameObject.AddComponent<TrioTechniqueMotion>().Configure(kit, fx, Bone("hips"), Bone("chest"),
                limbs, guard, tip, index, knuckles, palmL, palmR, Sole("L"), Sole("R"), Sole("R", true),
                MikhailMotionBuilder.InkMaterial());
        }

        private static GameObject InstantiateImportedModel(GameObject model, Transform parent)
        {
            var skin = UnityEngine.Object.Instantiate(model, parent, false);
            skin.name = model.name;
            return skin;
        }

        private static void PlaceImportedModel(GameObject skin, Transform visual)
        {
            var bones = skin.GetComponentsInChildren<Transform>(true);
            var right = bones.FirstOrDefault(bone => bone.name == "haR");
            var left = bones.FirstOrDefault(bone => bone.name == "haL");
            if (right != null && left != null)
            {
                var front = Vector3.Cross(Vector3.ProjectOnPlane(right.position - left.position, visual.up), visual.up);
                if (front.sqrMagnitude > .001f)
                    skin.transform.rotation = Quaternion.FromToRotation(front, visual.forward) * skin.transform.rotation;
            }
            var body = skin.GetComponentsInChildren<Renderer>(true).FirstOrDefault(renderer => renderer.name == "body");
            if (body != null)
                skin.transform.position += visual.up * (visual.position.y - body.bounds.min.y);
            var weapon = bones.FirstOrDefault(bone => bone.name == "weapon");
            if (right != null && weapon != null && weapon.TryGetComponent<MeshFilter>(out var blade) && blade.sharedMesh != null)
                MikhailMotionBuilder.MountWeapon(visual, right, weapon, out _);
            MikhailMotionBuilder.SetReadyPose(visual, bones);
            MikhailMotionBuilder.MountSheath(visual, bones);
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

        private static GameObject CreateStageBackdrop(Transform stage, Shader shader,
            (Texture2D Color, Texture2D Normal, Texture2D AO, bool IsValid) ground,
            (Texture2D Color, Texture2D Normal, Texture2D AO, bool IsValid) rock, int index)
        {
            var palette = new[] { new Color(.63f, .74f, .75f), new Color(.74f, .71f, .77f), new Color(.76f, .68f, .61f) };
            var backdrop = Anchor($"Cenografia do Prólogo {(char)('A' + index)}", stage, Vector3.zero).gameObject;
            var backdropMaterial = CreateEnvironmentMaterial(shader, $"Stage {index + 1} Backdrop", palette[index],
                rock, new Vector2(3, 2));
            var groundMaterial = CreateEnvironmentMaterial(shader, $"Stage {index + 1} Ground", palette[index],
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

        private static (Texture2D Color, Texture2D Normal, Texture2D AO, bool IsValid)
            LoadSurface(string color, string normal, string ao)
        {
            var albedo = Load<Texture2D>($"Art/Textures/{color}");
            var bump = Load<Texture2D>($"Art/Textures/{normal}");
            var occlusion = Load<Texture2D>($"Art/Textures/{ao}");
            return (albedo, bump, occlusion, albedo != null && bump != null && occlusion != null);
        }

        private static Material CreateEnvironmentMaterial(Shader shader, string name, Color tint,
            (Texture2D Color, Texture2D Normal, Texture2D AO, bool IsValid) maps, Vector2 repeat, bool refresh = false)
        {
            return CreateMaterial(shader, name, tint, material =>
            {
                material.SetTexture("_BaseMap", maps.Color);
                material.SetTextureScale("_BaseMap", repeat);
                material.SetTexture("_BumpMap", maps.Normal);
                material.SetFloat("_BumpScale", .48f);
                material.EnableKeyword("_NORMALMAP");
                material.SetTexture("_OcclusionMap", maps.AO);
                material.SetFloat("_OcclusionStrength", .48f);
                material.EnableKeyword("_OCCLUSIONMAP");
                material.SetFloat("_Metallic", 0);
                material.SetFloat("_Smoothness", .18f);
            }, refresh);
        }

        private static Material CreateMaterial(Shader shader, string name, Color color,
            System.Action<Material> initialize = null, bool refresh = false)
        {
            var path = $"{SceneFolder}/{name}.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            bool existing = material != null;
            if (existing && !refresh) return material;
            if (!existing) material = new Material(shader) { name = name };
            material.shader = shader;
            material.SetColor("_BaseColor", color);
            initialize?.Invoke(material);
            if (existing) EditorUtility.SetDirty(material);
            else AssetDatabase.CreateAsset(material, path);
            return material;
        }
    }
}
