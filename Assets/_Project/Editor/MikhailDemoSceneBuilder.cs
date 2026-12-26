using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEditor.SceneManagement;
using UnityEngine;
using UnityEngine.SceneManagement;
using VAT.Core.Combat;
using VAT.Runtime.Demo;

namespace VAT.Editor
{
    public static class MikhailDemoSceneBuilder
    {
        private const string Project = "Assets/_Project";
        private const string ScenePath = Project + "/Scenes/MikhailDemoArena.unity";
        private const string ControllerPath = Project + "/Art/Animations/VAT_MikhailDemo.controller";

        [InitializeOnLoadMethod]
        private static void PrepareOnImport()
        {
            EditorApplication.delayCall += () =>
            {
                if (EditorApplication.isPlayingOrWillChangePlaymode) return;
                var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
                if (controller && !Valid(controller)) Populate(controller);
            };
        }

        [MenuItem("VAT/Abrir Demo Jogável do Mikhail")]
        private static void Open()
        {
            if (EditorApplication.isPlayingOrWillChangePlaymode) return;
            if (!EditorSceneManager.SaveCurrentModifiedScenesIfUserWantsTo()) return;
            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
            if (!controller) controller = AnimatorController.CreateAnimatorControllerAtPath(ControllerPath);
            if (!Valid(controller)) Populate(controller);

            var scene = AssetDatabase.LoadAssetAtPath<SceneAsset>(ScenePath)
                ? EditorSceneManager.OpenScene(ScenePath)
                : EditorSceneManager.NewScene(NewSceneSetup.EmptyScene, NewSceneMode.Single);
            var arena = scene.GetRootGameObjects().Select(root => root.GetComponent<MikhailDemoArenaController>())
                .FirstOrDefault(component => component);
            if (!arena) arena = new GameObject("Pátio do Vento • Demo jogável").AddComponent<MikhailDemoArenaController>();

            var model = Load<GameObject>("Art/Models/Trio/Mikhail.fbx");
            if (!IsHumanoid(model)) model = Load<GameObject>("Art/Models/Mikhail.fbx");
            if (!IsHumanoid(model))
            {
                model = null;
                Debug.LogWarning("VAT: Mikhail Humanoid ausente ou inválido; a demo usará o modelo de contingência.");
            }
            var weapon = Load<GameObject>("Art/Models/Weapon_MikhailKatana.fbx");
            var cel = Load<Shader>("Shaders/VAT_AnimeCelLit.shader");
            var wind = Load<Shader>("Shaders/VAT_AnimeVfxTrail.shader");
            if (!Valid(controller) || !cel || !wind)
            {
                Debug.LogError("VAT: controlador de animação ou shaders URP inválidos; a cena não foi salva.");
                return;
            }
            arena.Configure(model, weapon, controller, cel, wind, Load<Texture2D>("Art/Textures/Ground037_1K-JPG_Color.jpg"),
                Load<Texture2D>("Art/Textures/aerial_rocks_02_diff_1k.jpg"));
            EditorSceneManager.MarkSceneDirty(scene);
            if (EditorSceneManager.SaveScene(scene, ScenePath))
            {
                Selection.activeGameObject = arena.gameObject;
                Debug.Log("VAT: MikhailDemoArena pronta. Clique em Play para jogar.", arena);
            }
        }

        private static T Load<T>(string path) where T : UnityEngine.Object =>
            AssetDatabase.LoadAssetAtPath<T>($"{Project}/{path}");

        private static bool IsHumanoid(GameObject model)
        {
            var animator = model ? model.GetComponentInChildren<Animator>() : null;
            return animator && animator.avatar && animator.avatar.isValid && animator.avatar.isHuman;
        }

        private static bool Valid(AnimatorController controller)
        {
            if (!controller || controller.layers.Length != 1 || controller.layers[0].name != "Base Layer") return false;
            var stateMachine = controller.layers[0].stateMachine;
            if (!stateMachine || stateMachine.states.Length != MikhailDemoCatalog.Clips.Count) return false;
            return MikhailDemoCatalog.Clips.All(definition =>
            {
                var state = stateMachine.states.FirstOrDefault(child => child.state.name == definition.Name).state;
                if (!state || !(state.motion is AnimationClip clip) || clip.empty ||
                    Mathf.Abs(clip.length - definition.Duration) > .001f) return false;
                var events = AnimationUtility.GetAnimationEvents(clip);
                return definition.Impact == null ? events.Length == 0 : events.Length == 1 &&
                    events[0].functionName == nameof(MikhailAnimationEventRelay.OnDemoAnimationEvent) &&
                    events[0].stringParameter == definition.Name &&
                    Mathf.Abs(events[0].time - definition.Impact.Frame / (float)MikhailDemoClip.SampleRate) < .001f;
            });
        }

        private static void Populate(AnimatorController controller)
        {
            if (controller.layers.Length == 0) controller.AddLayer("Base Layer");
            var layer = controller.layers[0].stateMachine;
            var motions = AssetDatabase.LoadAllAssetsAtPath(ControllerPath).OfType<AnimationClip>()
                .ToDictionary(clip => clip.name);
            var definitions = MikhailDemoCatalog.Clips;
            for (int i = 0; i < definitions.Count; i++)
            {
                var definition = definitions[i];
                if (!motions.TryGetValue(definition.Name, out var clip))
                {
                    clip = new AnimationClip { name = definition.Name };
                    AssetDatabase.AddObjectToAsset(clip, controller);
                }
                AuthorClip(clip, definition);
                var state = layer.states.FirstOrDefault(child => child.state.name == definition.Name).state;
                if (!state) state = layer.AddState(definition.Name, new Vector3(270 + i % 3 * 220, 60 + i / 3 * 55));
                state.motion = clip;
                state.writeDefaultValues = true;
                if (definition.Name == "Idle") layer.defaultState = state;
                EditorUtility.SetDirty(state);
                EditorUtility.SetDirty(clip);
            }
            EditorUtility.SetDirty(layer);
            EditorUtility.SetDirty(controller);
            AssetDatabase.SaveAssets();
        }

        private static void AuthorClip(AnimationClip clip, MikhailDemoClip definition)
        {
            clip.ClearCurves();
            clip.frameRate = MikhailDemoClip.SampleRate;
            var poses = Poses(definition);
            var bindings = new List<EditorCurveBinding>();
            var curves = new List<AnimationCurve>();
            foreach (string muscle in MuscleNames)
            {
                if (!HumanTrait.MuscleName.Contains(muscle))
                    throw new InvalidOperationException($"VAT: músculo Humanoid não reconhecido: {muscle}.");
                int index = bindings.Count;
                bindings.Add(EditorCurveBinding.FloatCurve("", typeof(Animator), muscle));
                var curve = new AnimationCurve(poses.Select(p =>
                    new Keyframe(p.Time * definition.Duration, p.Values[index])).ToArray());
                curves.Add(curve);
            }
            AnimationUtility.SetEditorCurves(clip, bindings.ToArray(), curves.ToArray());
            var settings = AnimationUtility.GetAnimationClipSettings(clip);
            settings.loopTime = definition.Loop;
            settings.keepOriginalPositionY = true;
            settings.keepOriginalPositionXZ = true;
            settings.keepOriginalOrientation = true;
            AnimationUtility.SetAnimationClipSettings(clip, settings);
            AnimationUtility.SetAnimationEvents(clip, definition.Impact == null ? Array.Empty<AnimationEvent>() : new[]
            {
                new AnimationEvent
                {
                    time = definition.Impact.Frame / (float)MikhailDemoClip.SampleRate,
                    functionName = nameof(MikhailAnimationEventRelay.OnDemoAnimationEvent),
                    stringParameter = definition.Name,
                    messageOptions = SendMessageOptions.RequireReceiver
                }
            });
        }

        private static readonly string[] MuscleNames =
        {
            "Spine Front-Back", "Chest Twist Left-Right", "Head Turn Left-Right",
            "Right Arm Down-Up", "Right Arm Front-Back", "Right Arm Twist In-Out", "Right Forearm Stretch",
            "Left Arm Down-Up", "Left Arm Front-Back", "Left Forearm Stretch",
            "Right Upper Leg Front-Back", "Right Lower Leg Stretch", "Right Foot Up-Down",
            "Left Upper Leg Front-Back", "Left Lower Leg Stretch", "Left Foot Up-Down"
        };

        private readonly struct Pose
        {
            public float Time { get; }
            public float[] Values { get; }
            public Pose(float time, params float[] values) { Time = time; Values = values; }
        }

        private static Pose Guard(float time, float lean = 0) => new Pose(time,
            lean, .10f, -.06f, -.71f, .11f, -.12f, .76f, -.75f, .06f, .89f,
            -.05f, .94f, 0, .035f, .96f, 0);

        private static Pose Stride(float time, float stride, float power, bool toeOff)
        {
            float right = stride * power;
            return new Pose(time, -.12f * power, stride * .16f, -stride * .05f,
                -.68f, stride * .29f, -.12f, .67f, -.73f, -stride * .48f, .53f,
                right, .95f - Mathf.Max(0, -stride) * power - (toeOff ? .15f : 0), -right * .42f,
                -right, .95f - Mathf.Max(0, stride) * power - (toeOff ? 0 : .15f), right * .42f);
        }

        private static Pose Strike(float time, float lean, float turn, float height, float reach, float twist,
            float extension, float leftHeight, float leftReach, float leftExtension, float stance) => new Pose(time,
                lean, turn, -turn * .36f, height, reach, twist, extension, leftHeight, leftReach, leftExtension,
                stance * .5f, .86f - Mathf.Abs(stance) * .35f, -stance * .25f,
                -stance, .81f - Mathf.Abs(stance) * .30f, stance * .22f);

        private static Pose[] Poses(MikhailDemoClip clip)
        {
            if (clip.Name == "Idle") return new[] { Guard(0), Guard(.5f, .045f), Guard(1) };
            if (clip.Name == "Walk" || clip.Name == "Run")
            {
                float power = clip.Name == "Walk" ? .34f : .69f;
                return new[] { Stride(0, 1, power, false), Stride(.25f, 0, power, true),
                    Stride(.50f, -1, power, true), Stride(.75f, 0, power, false), Stride(1, 1, power, false) };
            }
            if (clip.Name == "Jump") return new[]
            {
                Guard(0), Strike(.13f, -.29f, -.15f, -.56f, -.4f, .2f, .48f, -.56f, -.2f, .55f, .38f),
                Strike(.47f, -.10f, .2f, -.29f, .2f, .3f, .5f, -.45f, .35f, .46f, -.65f),
                Strike(.76f, .10f, .06f, -.48f, -.05f, 0, .66f, -.52f, .19f, .68f, .19f), Guard(1)
            };

            float impact = clip.Impact.Frame / (float)clip.Frames;
            float prep = impact * .72f;
            float through = Mathf.Lerp(impact, 1, .29f);
            switch (clip.Name)
            {
                case "Dash_Wind":
                case "Skill_PassoDoCaoDeCaca":
                    return new[] { Guard(0),
                        Strike(impact, -.6f, .23f, -.59f, -.66f, -.2f, .65f, -.37f, .61f, .29f, -.59f),
                        Strike(.62f, -.31f, -.21f, -.62f, -.2f, -.06f, .72f, -.55f, .21f, .49f, .51f), Guard(1) };
                case "Skill_Wakaze":
                case "Skill_CanhaoDeAura":
                case "Skill_FormaPrateada":
                    bool silver = clip.Skill == MikhailDemoSkillId.FormaPrateada;
                    bool beam = clip.Skill == MikhailDemoSkillId.CanhaoDeAura;
                    return new[] { Guard(0),
                        Strike(prep, .19f, -.30f, -.54f, .16f, -.32f, .09f, -.36f, .61f, .08f, .39f),
                        Strike(impact, beam ? -.32f : -.14f, .28f, silver ? -.19f : -.53f, silver ? -.08f : -.44f,
                            -.17f, .66f, silver ? -.17f : -.25f, silver ? -.09f : .91f, .98f, -.45f),
                        Strike(beam ? .83f : through, -.15f, .14f, -.50f, -.41f, -.19f, .74f,
                            -.36f, beam ? .87f : .51f, .79f, -.41f), Guard(1) };
                default:
                    int number = clip.Name[clip.Name.Length - 1] - '0';
                    bool reverse = number == 2 || number == 4 || clip.Skill == MikhailDemoSkillId.TornadoCinetico;
                    bool overhead = number == 3 || clip.Name == "Attack_Heavy" || clip.Name == "Attack_Air";
                    float sign = reverse ? -1 : 1;
                    return new[] { Guard(0),
                        Strike(prep, overhead ? .20f : -.06f, -.62f * sign, overhead ? .70f : -.24f,
                            -.72f * sign, -.35f * sign, .10f, -.43f, .15f, .37f, .37f * sign),
                        Strike(impact, overhead ? -.52f : -.25f, .42f * sign, overhead ? -.34f : .03f,
                            .79f * sign, .44f * sign, .97f, -.57f, -.19f, .69f, -.58f * sign),
                        Strike(through, -.20f, .64f * sign, overhead ? -.68f : -.36f, .55f * sign,
                            .41f * sign, .55f, -.64f, -.37f, .64f, -.28f * sign), Guard(1) };
            }
        }
    }
}
