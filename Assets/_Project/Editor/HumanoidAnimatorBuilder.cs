using System;
using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;
using VAT.Core.Animation;
using VAT.Core.World;
using VAT.Runtime.Animation;

namespace VAT.Editor
{
    public static class HumanoidAnimatorBuilder
    {
        private const string Folder = "Assets/_Project/Art/Animations";
        private const string Source = Folder + "/Mixamo";
        public const string ControllerPath = Folder + "/" + FighterAnimatorDriver.ControllerName + ".controller";

        [MenuItem("VAT/Animation/Build Humanoid Animator")]
        public static void Build()
        {
            Generate();
        }

        public static AnimatorController Generate()
        {
            var clips = CollectClips();
            var missing = new HashSet<string>();
            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
            if (controller == null) controller = AnimatorController.CreateAnimatorControllerAtPath(ControllerPath);
            var layer = controller.layers[0];
            var graph = layer.stateMachine;
            foreach (var child in graph.states) graph.RemoveState(child.state);
            foreach (var asset in AssetDatabase.LoadAllAssetsAtPath(ControllerPath))
                if (asset is AnimatorState || asset is BlendTree) UnityEngine.Object.DestroyImmediate(asset, true);

            controller.parameters = Array.Empty<AnimatorControllerParameter>();
            AddFloat(HumanoidParameters.MoveXName);
            AddFloat(HumanoidParameters.MoveZName);
            AddFloat(HumanoidParameters.PaceName);
            AddFloat(HumanoidParameters.LeftPlantName);
            AddFloat(HumanoidParameters.RightPlantName);
            AddFloat(FighterAnimatorDriver.PlaybackRate, 1);

            layer.name = HumanoidParameters.Layer;
            layer.iKPass = true;
            controller.layers = new[] { layer };

            foreach (HumanoidPose pose in Enum.GetValues(typeof(HumanoidPose)))
            {
                int index = (int)pose;
                var state = graph.AddState(pose.ToString(), new Vector3(220 + index % 5 * 185, 40 + index / 5 * 62));
                state.writeDefaultValues = false;
                switch (pose)
                {
                    case HumanoidPose.Locomotion:
                        state.motion = GroundTree();
                        graph.defaultState = state;
                        break;
                    case HumanoidPose.Swim:
                        state.motion = TravelTree("SwimIdle", "SwimForward", "SwimFast");
                        break;
                    case HumanoidPose.Horse:
                        state.motion = TravelTree("HorseIdle", "HorseTrot", "HorseGallop");
                        break;
                    default:
                        state.motion = Clip(pose.ToString());
                        state.speedParameter = FighterAnimatorDriver.PlaybackRate;
                        state.speedParameterActive = true;
                        break;
                }
            }

            EditorUtility.SetDirty(graph);
            EditorUtility.SetDirty(controller);
            AssetDatabase.SaveAssets();
            if (missing.Count > 0)
                Debug.LogWarning($"VAT: controller gerado. Clipes ausentes em {Source}: " +
                    string.Join(", ", missing.OrderBy(key => key)));
            else Debug.Log($"VAT: controller Humanoid gerado em {ControllerPath}.");
            return controller;

            void AddFloat(string name, float defaultValue = 0) =>
                controller.AddParameter(new AnimatorControllerParameter
                    { name = name, type = AnimatorControllerParameterType.Float, defaultFloat = defaultValue });

            AnimationClip Clip(string key)
            {
                if (clips.TryGetValue(key, out var clip)) return clip;
                missing.Add(key);
                return clips.TryGetValue("Idle", out var idle) ? idle : null;
            }

            BlendTree MakeTree(string name, BlendTreeType type, string x, string y = null)
            {
                var tree = new BlendTree { name = name, blendType = type, blendParameter = x,
                    useAutomaticThresholds = false };
                if (y != null) tree.blendParameterY = y;
                AssetDatabase.AddObjectToAsset(tree, controller);
                return tree;
            }

            BlendTree GroundTree()
            {
                var tree = MakeTree("Locomoção direcional (m/s)", BlendTreeType.FreeformDirectional2D,
                    HumanoidParameters.MoveXName, HumanoidParameters.MoveZName);
                tree.AddChild(Clip("Idle"), Vector2.zero);
                tree.AddChild(Clip("Trot"), new Vector2(0, OpenWorldState.TrotSpeed));
                tree.AddChild(Clip("Run"), new Vector2(0, OpenWorldState.SprintSpeed));
                tree.AddChild(Clip("StrafeLeft"), new Vector2(-HumanoidParameters.StrafeSpeed, 0));
                tree.AddChild(Clip("StrafeRight"), new Vector2(HumanoidParameters.StrafeSpeed, 0));
                tree.AddChild(Clip("Backpedal"), new Vector2(0, -HumanoidParameters.BackpedalSpeed));
                tree.AddChild(Clip("RunStrafeLeft"), new Vector2(-HumanoidParameters.RunStrafeSpeed, 0));
                tree.AddChild(Clip("RunStrafeRight"), new Vector2(HumanoidParameters.RunStrafeSpeed, 0));
                tree.AddChild(Clip("RunBackpedal"), new Vector2(0, -HumanoidParameters.RunBackpedalSpeed));
                return tree;
            }

            BlendTree TravelTree(string idle, string move, string fast)
            {
                var tree = MakeTree(idle, BlendTreeType.Simple1D, HumanoidParameters.PaceName);
                tree.AddChild(Clip(idle), 0f);
                tree.AddChild(Clip(move), .6f);
                tree.AddChild(Clip(fast), 1f);
                return tree;
            }
        }

        private static Dictionary<string, AnimationClip> CollectClips()
        {
            var clips = new Dictionary<string, AnimationClip>(StringComparer.Ordinal);
            if (!AssetDatabase.IsValidFolder(Source)) return clips;
            foreach (var path in AssetDatabase.FindAssets("", new[] { Source })
                .Select(AssetDatabase.GUIDToAssetPath).Distinct().OrderBy(path => path, StringComparer.Ordinal))
            foreach (var clip in AssetDatabase.LoadAllAssetsAtPath(path).OfType<AnimationClip>())
            {
                if (!clip.humanMotion || clip.name.StartsWith("__preview__", StringComparison.Ordinal)) continue;
                if (clips.ContainsKey(clip.name))
                    Debug.LogWarning($"VAT: clipe duplicado '{clip.name}' ignorado em {path}.");
                else clips.Add(clip.name, clip);
            }
            return clips;
        }
    }
}
