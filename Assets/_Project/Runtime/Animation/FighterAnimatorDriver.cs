using UnityEngine;
using VAT.Core.Animation;
using VAT.Core.Combat;
using VAT.Core.World;
using Numerics = System.Numerics;

namespace VAT.Runtime.Animation
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(Animator))]
    public sealed class FighterAnimatorDriver : MonoBehaviour
    {
        public const string PlaybackRate = "ActionPlaybackRate";
        public const string ControllerName = "VAT Humanoid";

        private static readonly int MoveX = Animator.StringToHash(HumanoidParameters.MoveXName);
        private static readonly int MoveZ = Animator.StringToHash(HumanoidParameters.MoveZName);
        private static readonly int Pace = Animator.StringToHash(HumanoidParameters.PaceName);
        private static readonly int Rate = Animator.StringToHash(PlaybackRate);
        private static readonly int Idle = Animator.StringToHash(HumanoidParameters.Layer + ".Locomotion");

        private Animator animator;
        private RuntimeAnimatorController controller;
        private AnimationClip[] clips;
        private int lastState;
        private int lastAction;

        public bool IsReady
        {
            get
            {
                if (!isActiveAndEnabled || animator == null || !animator.isActiveAndEnabled ||
                    animator.avatar == null || !animator.avatar.isValid || !animator.isHuman) return false;
                RefreshController();
                return clips != null && clips.Length > 0 && animator.HasState(0, Idle);
            }
        }

        public bool AllowFootIk { get; private set; }
        public float PlanarSpeed { get; private set; }

        private void Awake()
        {
            animator = GetComponent<Animator>();
            animator.applyRootMotion = false;
        }

        private void OnEnable()
        {
            lastState = 0;
            AllowFootIk = false;
        }

        public void Sample(Vector3 localVelocity, bool grounded, float verticalSpeed, float delta,
            TravelMode travel = TravelMode.Trot, float travelPace = 0, CombatState combat = CombatState.Idle,
            ComboStrike strike = ComboStrike.None, int chainStep = 0, bool drinking = false,
            int action = 0, float actionSeconds = 0)
        {
            if (!IsReady) return;

            var parameters = HumanoidParameters.Evaluate(travel, combat, strike, chainStep, grounded, drinking,
                new Numerics.Vector2(localVelocity.x, localVelocity.z), verticalSpeed, travelPace);
            PlanarSpeed = parameters.LocalVelocity.Length();
            AllowFootIk = grounded && parameters.UseFootIk;

            animator.SetFloat(MoveX, parameters.LocalVelocity.X, .06f, delta);
            animator.SetFloat(MoveZ, parameters.LocalVelocity.Y, .06f, delta);
            animator.SetFloat(Pace, parameters.TravelPace, .08f, delta);

            int state = Animator.StringToHash(HumanoidParameters.Layer + "." + parameters.Pose);
            if (lastState == state && lastAction == action) return;
            bool restart = lastState == state && actionSeconds > 0;
            lastState = state;
            lastAction = action;
            if (!animator.HasState(0, state)) return;
            if (state == Idle && animator.GetCurrentAnimatorStateInfo(0).fullPathHash == Idle &&
                !animator.IsInTransition(0)) return;

            float playback = 1;
            if (actionSeconds > 0)
            {
                var clipName = parameters.Pose.ToString();
                foreach (var clip in clips)
                    if (clip.name == clipName)
                    {
                        playback = clip.length / actionSeconds;
                        break;
                    }
            }
            animator.SetFloat(Rate, playback);
            animator.CrossFadeInFixedTime(state, restart ? .045f : HumanoidParameters.FadeSeconds(parameters.Pose), 0, 0f);
        }

        private void RefreshController()
        {
            if (controller == animator.runtimeAnimatorController) return;
            controller = animator.runtimeAnimatorController;
            clips = controller != null ? controller.animationClips : null;
            lastState = 0;
        }
    }
}
