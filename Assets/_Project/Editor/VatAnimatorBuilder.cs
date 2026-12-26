using System;
using System.Linq;
using UnityEditor;
using UnityEditor.Animations;
using UnityEngine;
using VAT.Core.Combat;
using VAT.Runtime.Characters;

namespace VAT.Editor
{
    /// <summary>Gera o Animator Controller comum a todos os personagens Humanoid: um estado por clipe.</summary>
    public static class VatAnimatorBuilder
    {
        public const string ControllerPath = "Assets/_Project/Art/Animations/VAT_Character.controller";
        private const string ClipPath = "Assets/_Project/Art/Animations/Humanoid/VAT_HumanoidMasterRig@{0}.fbx";

        [MenuItem("VAT/Build Character Animator")]
        private static void BuildFromMenu()
        {
            if (Build() != null) Debug.Log($"VAT: Animator Controller criado em {ControllerPath}.");
        }

        public static AnimatorController Build()
        {
            var clips = CombatAnimationCatalog.All.Select(info => LoadClip(info.Name)).ToArray();
            if (clips.Any(clip => clip == null))
            {
                Debug.LogError("VAT: clipes ausentes em Art/Animations/Humanoid; reimporte a pasta.");
                return null;
            }

            var controller = AssetDatabase.LoadAssetAtPath<AnimatorController>(ControllerPath);
            if (controller != null) return controller;
            controller = AnimatorController.CreateAnimatorControllerAtPath(ControllerPath);
            controller.AddParameter(VatCharacterAnimator.SpeedParameter, AnimatorControllerParameterType.Float);
            controller.AddParameter(VatCharacterAnimator.RateParameter, AnimatorControllerParameterType.Float);
            // Atores de palco não têm quem defina a velocidade.
            var parameters = controller.parameters;
            parameters[parameters.Length - 1].defaultFloat = 1;
            controller.parameters = parameters;

            var machine = controller.layers[0].stateMachine;
            for (var i = 0; i < clips.Length; i++)
            {
                var state = machine.AddState(CombatAnimationCatalog.All[i].Name);
                state.motion = clips[i];
                UseRate(state);
                if (CombatAnimationCatalog.All[i] == CombatAnimationCatalog.Idle) machine.defaultState = state;
            }

            var locomotion = controller.CreateBlendTreeInController(CombatAnimationCatalog.Locomotion, out var tree);
            UseRate(locomotion);
            tree.blendParameter = VatCharacterAnimator.SpeedParameter;
            tree.useAutomaticThresholds = false;
            tree.AddChild(LoadClip(CombatAnimationCatalog.Idle.Name), 0);
            tree.AddChild(LoadClip(CombatAnimationCatalog.Walk.Name), CombatAnimationCatalog.WalkSpeed);
            tree.AddChild(LoadClip(CombatAnimationCatalog.Run.Name), CombatAnimationCatalog.RunSpeed);
            tree.AddChild(LoadClip(CombatAnimationCatalog.NinjaRun.Name), CombatAnimationCatalog.NinjaRunSpeed);

            EditorUtility.SetDirty(controller);
            AssetDatabase.SaveAssets();
            return controller;
        }

        private static void UseRate(AnimatorState state)
        {
            state.speedParameterActive = true;
            state.speedParameter = VatCharacterAnimator.RateParameter;
        }

        private static AnimationClip LoadClip(string name) =>
            AssetDatabase.LoadAllAssetsAtPath(string.Format(ClipPath, name)).OfType<AnimationClip>()
                .FirstOrDefault(clip => !clip.name.StartsWith("__preview__", StringComparison.Ordinal));
    }
}
