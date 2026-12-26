using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.Skills
{
    public sealed class SkillKeyframe
    {
        public SkillKeyframe(float timeNormalized, string label, HumanoidPose pose)
        { TimeNormalized = timeNormalized; Label = label; Pose = pose; }
        public float TimeNormalized { get; }
        public string Label { get; }
        public HumanoidPose Pose { get; }
    }

    public sealed class SkillKeyframeTimeline
    {
        public SkillKeyframeTimeline(IEnumerable<SkillKeyframe> keyframes)
        {
            if (keyframes == null) throw new ArgumentNullException(nameof(keyframes));
            var frames = keyframes.ToArray();
            if (frames.Length < 4 || frames.Any(f => f == null || !HumanoidJointLimits.Finite(f.TimeNormalized)) ||
                frames[0].TimeNormalized != 0 || frames[frames.Length - 1].TimeNormalized != 1)
                throw new ArgumentException("A timeline needs at least four ordered poses and endpoints at 0 and 1.", nameof(keyframes));

            for (var i = 1; i < frames.Length; i++)
                if (frames[i].TimeNormalized <= frames[i - 1].TimeNormalized)
                    throw new ArgumentException("Pose times must be strictly increasing.", nameof(keyframes));

            Keyframes = Array.AsReadOnly(frames);
        }

        public IReadOnlyList<SkillKeyframe> Keyframes { get; }
        public bool AllPosesValid(HumanoidJointLimits limits) => Keyframes.All(f => limits.ValidatePose(f.Pose));

        public HumanoidPose Sample(float normalizedTime)
        {
            if (float.IsNaN(normalizedTime)) throw new ArgumentOutOfRangeException(nameof(normalizedTime));
            if (normalizedTime <= 0) return Keyframes[0].Pose;
            if (normalizedTime >= 1) return Keyframes[Keyframes.Count - 1].Pose;

            for (var i = 1; i < Keyframes.Count; i++)
            {
                var after = Keyframes[i];
                if (normalizedTime > after.TimeNormalized) continue;
                var before = Keyframes[i - 1];
                var t = (normalizedTime - before.TimeNormalized) / (after.TimeNormalized - before.TimeNormalized);
                return HumanoidPose.Lerp(before.Pose, after.Pose, t * t * (3 - 2 * t));
            }

            return Keyframes[Keyframes.Count - 1].Pose;
        }
    }
}
