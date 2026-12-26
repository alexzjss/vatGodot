using System;
using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Animations;
using UnityEngine.Playables;
using UnityEngine.Timeline;
using VAT.Core.Skills;
using VAT.Runtime.Combat;

namespace VAT.Runtime.Skills
{
    [Serializable]
    public sealed class SkillClipBinding
    {
        [SerializeField] private string skillId;
        [SerializeField] private AnimationClip clip;
        [SerializeField] private TimelineAsset timeline;

        public SkillClipBinding(string id, AnimationClip animationClip, TimelineAsset timelineAsset)
        {
            skillId = id;
            clip = animationClip;
            timeline = timelineAsset;
        }

        public string SkillId => skillId;
        public AnimationClip Clip => clip;
        public TimelineAsset Timeline => timeline;
    }

    [DisallowMultipleComponent]
    public sealed class SkillAnimationDirector : MonoBehaviour
    {
        [SerializeField] private SkillCharacterId character;
        [SerializeField] private Animator animator;
        [SerializeField] private PlayableDirector timelinePlayer;
        [SerializeField] private List<SkillClipBinding> clipBindings = new();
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
        private PlayableGraph clipGraph;
        private AnimationClipPlayable clipPlayable;
        private double clipLength;
        private bool playingTimeline;
        private bool savedApplyRootMotion;
        private AnimatorCullingMode savedCulling;

        public void ConfigureOwner(SkillCharacterId owner) => character = owner;

        public void ConfigureClips(Animator target, PlayableDirector player,
            IEnumerable<SkillClipBinding> bindings)
        {
            animator = target;
            timelinePlayer = player;
            clipBindings = new List<SkillClipBinding>(bindings);
        }

        public SkillCharacterId Character => character;

        public SkillAnimationSpec Current { get; private set; }
        public float ElapsedSeconds { get; private set; }
        public bool IsPlaying => Current != null;
        public bool IsInvulnerable => IsPlaying && Current.IsInvulnerableAt(ElapsedSeconds);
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
            if (!CanPlay(id) || !SkillCatalog.TryGetById(id, out var spec)) return false;

            if (animator != null && animator.isHuman && animator.avatar != null && animator.avatar.isValid &&
                !StartBoundPlayback(id))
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
            SamplePlayback();
            PhaseChanged?.Invoke(spec.Phases[0]);
            return true;
        }

        public bool CanPlay(string id) => Current == null && SupportsSkill(id);

        public bool SupportsSkill(string id)
        {
            if (!isActiveAndEnabled || !SkillCatalog.TryGetById(id, out var spec)) return false;
            foreach (var owner in spec.Characters)
                if (owner == character) return true;
            return false;
        }

        private bool StartBoundPlayback(string id)
        {
            var binding = clipBindings.Find(entry => entry != null && entry.SkillId == id);
            var track = FindHumanoidTrack(binding?.Timeline);
            playingTimeline = timelinePlayer != null && track != null;
            if (!playingTimeline && (binding?.Clip == null || !binding.Clip.humanMotion)) return false;

            savedApplyRootMotion = animator.applyRootMotion;
            savedCulling = animator.cullingMode;
            // The catalog moves the fighter. The animation supplies the pose only.
            animator.applyRootMotion = false;
            animator.cullingMode = AnimatorCullingMode.AlwaysAnimate;
            if (playingTimeline)
            {
                timelinePlayer.playableAsset = binding.Timeline;
                timelinePlayer.SetGenericBinding(track, animator);
                timelinePlayer.timeUpdateMode = DirectorUpdateMode.Manual;
                timelinePlayer.extrapolationMode = DirectorWrapMode.Hold;
                timelinePlayer.Play();
            }
            else
            {
                clipLength = binding.Clip.length;
                clipGraph = PlayableGraph.Create("VAT Skill");
                clipGraph.SetTimeUpdateMode(DirectorUpdateMode.Manual);
                clipPlayable = AnimationClipPlayable.Create(clipGraph, binding.Clip);
                clipPlayable.SetSpeed(0);
                AnimationPlayableOutput.Create(clipGraph, "Humanoid", animator).SetSourcePlayable(clipPlayable);
                clipGraph.Play();
            }
            return true;
        }

        private static AnimationTrack FindHumanoidTrack(TimelineAsset timeline)
        {
            if (timeline == null) return null;
            foreach (var track in timeline.GetOutputTracks())
                if (track is AnimationTrack animation && animation.name == "Humanoid") return animation;
            return null;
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

        public void Interrupt()
        {
            if (Current != null) EndPlayback(true);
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
            if (Current != null && poseHandler != null) SamplePlayback();
        }

        private void SamplePlayback()
        {
            if (playingTimeline)
            {
                timelinePlayer.time = ElapsedSeconds;
                timelinePlayer.Evaluate();
            }
            else if (clipGraph.IsValid())
            {
                clipPlayable.SetTime(clipLength * ElapsedSeconds / Current.TotalDurationSeconds);
                clipGraph.Evaluate(0);
            }
            if (poseHandler == null && weaponPivot == null) return;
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
                if (Current.RootMotion.TeleportsOrBlinks)
                    Blink(step);
                else if (controller == null || !controller.enabled)
                    transform.position += step;
                else
                    controller.Move(step);
            }

            SamplePlayback();
            if (CurrentPhase != oldPhase) PhaseChanged?.Invoke(CurrentPhase);
        }

        private void Blink(Vector3 step)
        {
            const float clearance = .01f;
            var distance = step.magnitude;
            var direction = step / distance;
            var padding = clearance;
            RaycastHit[] hits;
            if (controller != null)
            {
                var scale = controller.transform.lossyScale;
                var radius = controller.radius * Mathf.Max(Mathf.Abs(scale.x), Mathf.Abs(scale.z));
                var halfSegment = Mathf.Max(0, controller.height * Mathf.Abs(scale.y) * .5f - radius);
                var center = controller.transform.TransformPoint(controller.center);
                var segment = controller.transform.up * halfSegment;
                // Sweep inside the skin so touching the ground does not start the cast overlapped.
                var inset = Mathf.Min(controller.skinWidth + clearance, radius * .5f);
                padding += inset;
                hits = Physics.CapsuleCastAll(center + segment, center - segment, radius - inset,
                    direction, distance + padding, Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore);
            }
            else
            {
                hits = Physics.RaycastAll(transform.position, direction, distance + padding,
                    Physics.DefaultRaycastLayers, QueryTriggerInteraction.Ignore);
            }

            foreach (var hit in hits)
            {
                if (hit.collider == null || hit.collider.transform.IsChildOf(transform) ||
                    hit.collider.GetComponentInParent<FighterController>() != null) continue;
                distance = Mathf.Min(distance, Mathf.Max(0, hit.distance - padding));
            }
            if (distance <= 0) return;
            var wasEnabled = controller != null && controller.enabled;
            if (wasEnabled) controller.enabled = false;
            transform.position += direction * distance;
            if (wasEnabled) controller.enabled = true;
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
            if (playingTimeline || clipGraph.IsValid())
            {
                if (playingTimeline)
                {
                    timelinePlayer.Stop();
                    var track = FindHumanoidTrack(timelinePlayer.playableAsset as TimelineAsset);
                    if (track != null) timelinePlayer.ClearGenericBinding(track);
                    timelinePlayer.playableAsset = null;
                    playingTimeline = false;
                }
                else clipGraph.Destroy();
                animator.applyRootMotion = savedApplyRootMotion;
                animator.cullingMode = savedCulling;
                animator.Rebind();
            }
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
            Interrupt();
        }
    }
}
