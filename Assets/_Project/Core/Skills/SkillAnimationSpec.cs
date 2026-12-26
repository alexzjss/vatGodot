using System;
using System.Collections.Generic;

namespace VAT.Core.Skills
{
    public enum SkillCharacterId { Shinkai, Thomas, Mikhail, Kaiser }
    public enum SkillCategory { Active, Buff, Movement, Counter, Form, Ultimate, TeamCombo }
    public enum SkillElement { Lightning, Poison, Aura, Wind, Ice, Solar, Shadow, Fire, Combined }
    public enum SkillPhaseType { Windup, Active, FollowThrough, Recovery }
    public enum CameraCutStyle { None, DramaticCloseUp, ArenaDarkenOnly }
    public enum TimelineEventKind { Vfx, Sfx, HitStop, CameraCut, DamageBox, Invulnerability }

    public readonly struct HumanoidPose
    {
        public HumanoidPose(float hipsOffsetX, float hipsOffsetY, float hipsOffsetZ, float spinePitch, float spineYaw,
            float leftShoulderPitch, float rightShoulderPitch, float leftElbowFlex, float rightElbowFlex,
            float leftKneeFlex, float rightKneeFlex, float weaponAngle, float leftHipPitch, float rightHipPitch,
            float leftShoulderRoll, float rightShoulderRoll, float leftWristTwist = 0, float rightWristTwist = 0,
            float leftAnklePitch = 0, float rightAnklePitch = 0)
        {
            HipsOffsetX = hipsOffsetX;
            HipsOffsetY = hipsOffsetY;
            HipsOffsetZ = hipsOffsetZ;
            SpinePitch = spinePitch;
            SpineYaw = spineYaw;
            LeftShoulderPitch = leftShoulderPitch;
            RightShoulderPitch = rightShoulderPitch;
            LeftElbowFlex = leftElbowFlex;
            RightElbowFlex = rightElbowFlex;
            LeftKneeFlex = leftKneeFlex;
            RightKneeFlex = rightKneeFlex;
            WeaponAngle = weaponAngle;
            LeftHipPitch = leftHipPitch;
            RightHipPitch = rightHipPitch;
            LeftShoulderRoll = leftShoulderRoll;
            RightShoulderRoll = rightShoulderRoll;
            LeftWristTwist = leftWristTwist;
            RightWristTwist = rightWristTwist;
            LeftAnklePitch = leftAnklePitch;
            RightAnklePitch = rightAnklePitch;
        }

        public float HipsOffsetX { get; }
        public float HipsOffsetY { get; }
        public float HipsOffsetZ { get; }
        public float SpinePitch { get; }
        public float SpineYaw { get; }
        public float LeftShoulderPitch { get; }
        public float RightShoulderPitch { get; }
        public float LeftElbowFlex { get; }
        public float RightElbowFlex { get; }
        public float LeftKneeFlex { get; }
        public float RightKneeFlex { get; }
        public float WeaponAngle { get; }
        public float LeftHipPitch { get; }
        public float RightHipPitch { get; }
        public float LeftShoulderRoll { get; }
        public float RightShoulderRoll { get; }
        public float LeftWristTwist { get; }
        public float RightWristTwist { get; }
        public float LeftAnklePitch { get; }
        public float RightAnklePitch { get; }

        internal static HumanoidPose Lerp(HumanoidPose a, HumanoidPose b, float t)
        {
            float L(float x, float y) => x + (y - x) * t;
            return new HumanoidPose(L(a.HipsOffsetX, b.HipsOffsetX), L(a.HipsOffsetY, b.HipsOffsetY),
                L(a.HipsOffsetZ, b.HipsOffsetZ), L(a.SpinePitch, b.SpinePitch), L(a.SpineYaw, b.SpineYaw),
                L(a.LeftShoulderPitch, b.LeftShoulderPitch), L(a.RightShoulderPitch, b.RightShoulderPitch),
                L(a.LeftElbowFlex, b.LeftElbowFlex), L(a.RightElbowFlex, b.RightElbowFlex),
                L(a.LeftKneeFlex, b.LeftKneeFlex), L(a.RightKneeFlex, b.RightKneeFlex), L(a.WeaponAngle, b.WeaponAngle),
                L(a.LeftHipPitch, b.LeftHipPitch), L(a.RightHipPitch, b.RightHipPitch),
                L(a.LeftShoulderRoll, b.LeftShoulderRoll), L(a.RightShoulderRoll, b.RightShoulderRoll),
                L(a.LeftWristTwist, b.LeftWristTwist), L(a.RightWristTwist, b.RightWristTwist),
                L(a.LeftAnklePitch, b.LeftAnklePitch), L(a.RightAnklePitch, b.RightAnklePitch));
        }
    }

    public sealed class HumanoidJointLimits
    {
        public static HumanoidJointLimits Default { get; } = new HumanoidJointLimits();
        public (float Min, float Max) SpinePitch => (-25, 45);
        public (float Min, float Max) SpineYaw => (-45, 45);
        public (float Min, float Max) ShoulderPitch => (-40, 165);
        public (float Min, float Max) ShoulderRoll => (-25, 100);
        public (float Min, float Max) ElbowFlexion => (0, 145);
        public (float Min, float Max) WristTwist => (-70, 70);
        public (float Min, float Max) HipPitch => (-25, 115);
        public (float Min, float Max) KneeFlexion => (0, 140);
        public (float Min, float Max) AnklePitch => (-35, 35);

        public bool ValidatePose(HumanoidPose p)
        {
            bool Within(float angle, (float Min, float Max) limit) => angle >= limit.Min && angle <= limit.Max;
            return Finite(p.HipsOffsetX) && Finite(p.HipsOffsetY) && Finite(p.HipsOffsetZ)
                && Within(p.WeaponAngle, (-180, 180))
                && Within(p.SpinePitch, SpinePitch) && Within(p.SpineYaw, SpineYaw)
                && Within(p.LeftShoulderPitch, ShoulderPitch) && Within(p.RightShoulderPitch, ShoulderPitch)
                && Within(p.LeftShoulderRoll, ShoulderRoll) && Within(p.RightShoulderRoll, ShoulderRoll)
                && Within(p.LeftElbowFlex, ElbowFlexion) && Within(p.RightElbowFlex, ElbowFlexion)
                && Within(p.LeftWristTwist, WristTwist) && Within(p.RightWristTwist, WristTwist)
                && Within(p.LeftHipPitch, HipPitch) && Within(p.RightHipPitch, HipPitch)
                && Within(p.LeftKneeFlex, KneeFlexion) && Within(p.RightKneeFlex, KneeFlexion)
                && Within(p.LeftAnklePitch, AnklePitch) && Within(p.RightAnklePitch, AnklePitch);
        }

        internal static bool Finite(float value) => !float.IsNaN(value) && !float.IsInfinity(value);
    }

    public sealed class SkillPhase
    {
        public SkillPhase(SkillPhaseType phaseType, float startSeconds, float durationSeconds)
        { PhaseType = phaseType; StartSeconds = startSeconds; DurationSeconds = durationSeconds; }
        public SkillPhaseType PhaseType { get; }
        public float StartSeconds { get; }
        public float DurationSeconds { get; }
        public float EndSeconds => StartSeconds + DurationSeconds;
    }

    public sealed class CancelWindow
    {
        public CancelWindow(float startSeconds, float endSeconds, bool allowsDodgeCancel, bool allowsSkillCancel)
        { StartSeconds = startSeconds; EndSeconds = endSeconds; AllowsDodgeCancel = allowsDodgeCancel; AllowsSkillCancel = allowsSkillCancel; }
        public float StartSeconds { get; }
        public float EndSeconds { get; }
        public bool AllowsDodgeCancel { get; }
        public bool AllowsSkillCancel { get; }
        public bool Contains(float timeSeconds) => timeSeconds >= StartSeconds && timeSeconds <= EndSeconds;
    }

    public sealed class RootMotionCurve
    {
        public RootMotionCurve(float forwardMeters, float verticalMeters, float lateralMeters, float travelSeconds, bool teleportsOrBlinks)
        {
            ForwardMeters = forwardMeters;
            VerticalMeters = verticalMeters;
            LateralMeters = lateralMeters;
            TeleportsOrBlinks = teleportsOrBlinks;
            var distance = Math.Sqrt(forwardMeters * forwardMeters + lateralMeters * lateralMeters);
            PeakVelocityMps = teleportsOrBlinks ? 0 :
                (float)((Math.Max(1.5 * distance, 4 * Math.Abs(verticalMeters))) / travelSeconds);
        }
        public float ForwardMeters { get; }
        public float VerticalMeters { get; }
        public float LateralMeters { get; }
        public float PeakVelocityMps { get; }
        public bool TeleportsOrBlinks { get; }

        public (float X, float Y, float Z) Sample(float progress)
        {
            var t = Math.Clamp(progress, 0, 1);
            var travel = TeleportsOrBlinks ? (t >= .5f ? 1 : 0) : t * t * (3 - 2 * t);
            return (LateralMeters * travel, 4 * VerticalMeters * t * (1 - t), ForwardMeters * travel);
        }
    }

    public sealed class CinematicCameraSpec
    {
        public CinematicCameraSpec(CameraCutStyle style, float closeUpSeconds, float arenaDarkenAlpha, float fovOverride, bool skippable)
        { Style = style; CloseUpSeconds = closeUpSeconds; ArenaDarkenAlpha = arenaDarkenAlpha; FovOverride = fovOverride; Skippable = skippable; }
        public CameraCutStyle Style { get; }
        public float CloseUpSeconds { get; }
        public float ArenaDarkenAlpha { get; }
        public float FovOverride { get; }
        public bool Skippable { get; }
    }

    public sealed class SkillTimelineEvent
    {
        public SkillTimelineEvent(float timeSeconds, TimelineEventKind kind, string tag, float intensity, float durationSeconds = 0)
        { TimeSeconds = timeSeconds; Kind = kind; Tag = tag; Intensity = intensity; DurationSeconds = durationSeconds; }
        public float TimeSeconds { get; }
        public TimelineEventKind Kind { get; }
        public string Tag { get; }
        public float Intensity { get; }
        public float DurationSeconds { get; }
    }

    public sealed class SkillAnimationSpec
    {
        internal SkillAnimationSpec(string id, string displayName, SkillCharacterId[] characters, SkillCategory category,
            SkillElement element, int energyCost, float cooldownSeconds, float hitStopSeconds, string animeInspiration,
            string visualConcept, SkillPhase[] phases, CancelWindow cancelWindow, RootMotionCurve rootMotion,
            CinematicCameraSpec camera, SkillTimelineEvent[] events, SkillKeyframeTimeline keyframes)
        {
            Id = id;
            DisplayName = displayName;
            Characters = Array.AsReadOnly(characters);
            Category = category;
            Element = element;
            EnergyCost = energyCost;
            CooldownSeconds = cooldownSeconds;
            HitStopSeconds = hitStopSeconds;
            AnimeInspiration = animeInspiration;
            VisualConcept = visualConcept;
            Phases = Array.AsReadOnly(phases);
            CancelWindow = cancelWindow;
            RootMotion = rootMotion;
            Camera = camera;
            Events = Array.AsReadOnly(events);
            Keyframes = keyframes;
        }

        public string Id { get; }
        public string DisplayName { get; }
        public SkillCharacterId PrimaryCharacter => Characters[0];
        public IReadOnlyList<SkillCharacterId> Characters { get; }
        public bool IsShared => Characters.Count > 1;
        public SkillCategory Category { get; }
        public SkillElement Element { get; }
        public int EnergyCost { get; }
        public float CooldownSeconds { get; }
        public float HitStopSeconds { get; }
        public string AnimeInspiration { get; }
        public string VisualConcept { get; }
        public IReadOnlyList<SkillPhase> Phases { get; }
        public CancelWindow CancelWindow { get; }
        public RootMotionCurve RootMotion { get; }
        public CinematicCameraSpec Camera { get; }
        public IReadOnlyList<SkillTimelineEvent> Events { get; }
        public SkillKeyframeTimeline Keyframes { get; }
        public float TotalDurationSeconds => Phases[Phases.Count - 1].EndSeconds;
        public bool IsSpecial => Camera.Style == CameraCutStyle.DramaticCloseUp;

        public bool IsInvulnerableAt(float timeSeconds)
        {
            foreach (var cue in Events)
                if (cue.Kind == TimelineEventKind.Invulnerability && timeSeconds >= cue.TimeSeconds &&
                    timeSeconds <= cue.TimeSeconds + cue.DurationSeconds) return true;
            return false;
        }

        public SkillPhase PhaseAt(float timeSeconds)
        {
            foreach (var phase in Phases)
                if (timeSeconds < phase.EndSeconds) return phase;
            return Phases[Phases.Count - 1];
        }

        public (float X, float Y, float Z) SampleRootMotion(float timeSeconds)
        {
            var active = Phases[1];
            return RootMotion.Sample((timeSeconds - active.StartSeconds) / active.DurationSeconds);
        }
    }
}
