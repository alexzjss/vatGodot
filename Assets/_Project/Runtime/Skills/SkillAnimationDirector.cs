using System;
using UnityEngine;
using VAT.Core.Skills;

namespace VAT.Runtime.Skills
{
    [DisallowMultipleComponent]
    public sealed class SkillAnimationDirector : MonoBehaviour
    {
        [SerializeField] private SkillCharacterId character;
        [SerializeField] private Animator animator;
        [SerializeField] private CharacterController controller;
        [SerializeField] private Transform weaponPivot;

        private static int freezeOwners;
        private static float previousTimeScale;
        private HumanPoseHandler poseHandler;
        private HumanPose restPose;
        private HumanPose workingPose;
        private Action<int, string, float> writeMuscle;
        private Quaternion weaponRest;
        private Quaternion facing;
        private Vector3 lastRoot;
        private int nextEvent;
        private int sequence;
        private float hitStopRemaining;
        private float cameraRemaining;
        private bool ownsFreeze;

        public SkillAnimationSpec Current { get; private set; }
        public float ElapsedSeconds { get; private set; }
        public SkillPhase CurrentPhase => Current?.PhaseAt(ElapsedSeconds);
        public event Action<SkillAnimationSpec, SkillTimelineEvent> EventTriggered;
        public event Action<SkillPhase> PhaseChanged;
        public event Action CinematicEnded;
        public event Action<SkillAnimationSpec, bool> PlaybackEnded;

        private void Awake()
        {
            if (animator == null) animator = GetComponentInChildren<Animator>();
            if (controller == null) controller = GetComponent<CharacterController>();
            writeMuscle = (index, _, value) => workingPose.muscles[index] = value;
        }

        public bool TryPlay(string id)
        {
            if (!isActiveAndEnabled || Current != null || !SkillCatalog.TryGetById(id, out var spec)) return false;
            var allowed = false;
            foreach (var owner in spec.Characters) allowed |= owner == character;
            if (!allowed) return false;

            if (animator != null && animator.isHuman && animator.avatar != null && animator.avatar.isValid)
            {
                poseHandler = new HumanPoseHandler(animator.avatar, animator.transform);
                poseHandler.GetHumanPose(ref restPose);
                poseHandler.GetHumanPose(ref workingPose);
                var root = animator.transform;
                restPose.bodyPosition = root.InverseTransformDirection(restPose.bodyPosition - root.position / animator.humanScale);
                restPose.bodyRotation = Quaternion.Inverse(root.rotation) * restPose.bodyRotation;
            }
            if (weaponPivot != null) weaponRest = weaponPivot.localRotation;
            facing = transform.rotation;
            lastRoot = Vector3.zero;
            ElapsedSeconds = 0;
            nextEvent = 0;
            sequence++;
            Current = spec;
            PhaseChanged?.Invoke(spec.Phases[0]);
            return true;
        }

        public bool CanCancel(bool intoSkill)
        {
            var window = Current?.CancelWindow;
            return window != null && hitStopRemaining <= 0 && window.Contains(ElapsedSeconds)
                && (intoSkill ? window.AllowsSkillCancel : window.AllowsDodgeCancel);
        }

        public bool TryCancel(bool intoSkill)
        {
            if (!CanCancel(intoSkill)) return false;
            EndPlayback(true);
            return true;
        }

        public bool SkipCinematic()
        {
            if (cameraRemaining <= 0 || Current?.Camera.Skippable != true) return false;
            EndCinematic();
            return true;
        }

        private void Update()
        {
            var realDelta = Time.unscaledDeltaTime;
            var activeSequence = sequence;
            if (cameraRemaining > 0)
            {
                cameraRemaining -= realDelta;
                if (cameraRemaining <= 0) EndCinematic();
            }
            if (Current == null || sequence != activeSequence) return;

            var delta = Time.deltaTime;
            if (hitStopRemaining > 0)
            {
                hitStopRemaining -= realDelta;
                if (hitStopRemaining <= 0) ReleaseFreeze();
                return;
            }
            if (delta <= 0) return;

            var spec = Current;
            var newTime = Mathf.Min(spec.TotalDurationSeconds, ElapsedSeconds + delta);
            while (nextEvent < spec.Events.Count && spec.Events[nextEvent].TimeSeconds <= newTime)
            {
                var cue = spec.Events[nextEvent++];
                AdvanceTo(cue.TimeSeconds);
                if (Current == null || sequence != activeSequence) return;

                if (cue.Kind == TimelineEventKind.HitStop && cue.DurationSeconds > 0) StartFreeze(cue.DurationSeconds);
                if (cue.Kind == TimelineEventKind.CameraCut) cameraRemaining = cue.DurationSeconds;
                EventTriggered?.Invoke(spec, cue);
                if (Current == null || sequence != activeSequence || ownsFreeze) return;
            }
            AdvanceTo(newTime);
            if (Current != null && sequence == activeSequence && ElapsedSeconds >= spec.TotalDurationSeconds && cameraRemaining <= 0)
                EndPlayback(false);
        }

        private void LateUpdate()
        {
            if (Current == null) return;
            var pose = Current.Keyframes.Sample(ElapsedSeconds / Current.TotalDurationSeconds);
            if (poseHandler != null)
            {
                workingPose.bodyPosition = restPose.bodyPosition +
                    SkillHumanoidPose.BodyOffset(pose) / Mathf.Max(.01f, animator.humanScale);
                workingPose.bodyRotation = restPose.bodyRotation;
                SkillHumanoidPose.ForEachMuscle(pose, writeMuscle);
                poseHandler.SetHumanPose(ref workingPose);
            }
            if (weaponPivot != null)
                weaponPivot.localRotation = weaponRest * Quaternion.AngleAxis(pose.WeaponAngle, Vector3.forward);
        }

        private void AdvanceTo(float time)
        {
            var oldPhase = CurrentPhase;
            ElapsedSeconds = time;
            var root = Current.SampleRootMotion(time);
            var nextRoot = new Vector3(root.X, root.Y, root.Z);
            var step = facing * (nextRoot - lastRoot);
            lastRoot = nextRoot;
            if (step.sqrMagnitude > 0)
            {
                if (controller == null || !controller.enabled)
                    transform.position += step;
                else if (Current.RootMotion.TeleportsOrBlinks)
                {
                    controller.enabled = false;
                    transform.position += step;
                    controller.enabled = true;
                }
                else
                    controller.Move(step);
            }

            if (CurrentPhase != oldPhase) PhaseChanged?.Invoke(CurrentPhase);
        }

        private void StartFreeze(float duration)
        {
            hitStopRemaining = duration;
            if (ownsFreeze) return;
            if (freezeOwners++ == 0)
            {
                previousTimeScale = Time.timeScale;
                Time.timeScale = 0;
            }
            ownsFreeze = true;
        }

        private void ReleaseFreeze()
        {
            hitStopRemaining = 0;
            if (!ownsFreeze) return;
            ownsFreeze = false;
            if (--freezeOwners == 0 && Time.timeScale == 0) Time.timeScale = previousTimeScale;
        }

        private void EndCinematic()
        {
            cameraRemaining = 0;
            CinematicEnded?.Invoke();
        }

        private void EndPlayback(bool cancelled)
        {
            var spec = Current;
            var hadCinematic = cameraRemaining > 0;
            Current = null;
            ReleaseFreeze();
            if (poseHandler != null)
            {
                poseHandler.SetHumanPose(ref restPose);
                poseHandler.Dispose();
                poseHandler = null;
            }
            if (weaponPivot != null) weaponPivot.localRotation = weaponRest;
            if (hadCinematic) EndCinematic();
            PlaybackEnded?.Invoke(spec, cancelled);
        }

        private void OnDisable()
        {
            if (Current != null) EndPlayback(true);
        }
    }
}
