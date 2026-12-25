using System;
using System.Numerics;

namespace VAT.Core.Animation
{
    public static class HumanoidConstraints
    {
        private const float ToRadians = MathF.PI / 180f;
        public const float GripTurnDegrees = 72f;
        public const float GripBackDegrees = 8f;
        public const float MaxFootReach = .23f;
        public const float MaxGroundSlope = 48f;
        public const float FootPlantThreshold = .8f;
        public const float FootReleaseThreshold = .45f;

        public static Quaternion LimitGrip(Quaternion neutral, Quaternion requested, Vector3 bladeAxis,
            Vector3 forearmAxis)
        {
            neutral = Quaternion.Normalize(neutral);
            requested = Quaternion.Normalize(requested);
            bladeAxis = Vector3.Normalize(bladeAxis);
            forearmAxis = Vector3.Normalize(forearmAxis);
            var backLimit = -MathF.Sin(GripBackDegrees * ToRadians);
            var neutralBlade = Vector3.Transform(bladeAxis, neutral);
            if (Vector3.Dot(neutralBlade, forearmAxis) < backLimit)
                neutral = Quaternion.Normalize(FromTo(neutralBlade, forearmAxis) * neutral);

            var angle = 2f * MathF.Acos(Math.Clamp(MathF.Abs(Quaternion.Dot(neutral, requested)), 0f, 1f));
            var limit = angle > 0 ? Math.Min(GripTurnDegrees * ToRadians / angle, 1f) : 1f;
            var candidate = Quaternion.Slerp(neutral, requested, limit);
            if (Vector3.Dot(Vector3.Transform(bladeAxis, candidate), forearmAxis) >= backLimit) return candidate;

            float safe = 0;
            for (int i = 0; i < 12; i++)
            {
                var sample = (safe + limit) * .5f;
                var rotation = Quaternion.Slerp(neutral, requested, sample);
                if (Vector3.Dot(Vector3.Transform(bladeAxis, rotation), forearmAxis) >= backLimit) safe = sample;
                else limit = sample;
            }
            return Quaternion.Slerp(neutral, requested, safe);
        }

        public static bool TryFootGoal(Vector3 animated, Vector3 surface, Vector3 normal, float soleHeight,
            out Vector3 target)
        {
            target = animated;
            if (normal.LengthSquared() < .001f) return false;
            normal = Vector3.Normalize(normal);
            if (Vector3.Dot(normal, Vector3.UnitY) < MathF.Cos(MaxGroundSlope * ToRadians)) return false;
            var goal = surface + normal * Math.Max(0, soleHeight);
            if (!WithinFootReach(animated, goal)) return false;
            target = goal;
            return true;
        }

        public static bool WithinFootReach(Vector3 animated, Vector3 target) =>
            Vector3.DistanceSquared(animated, target) <= MaxFootReach * MaxFootReach;

        public static bool KeepFootPlant(bool planted, float contact) =>
            contact >= (planted ? FootReleaseThreshold : FootPlantThreshold);

        private static Quaternion FromTo(Vector3 from, Vector3 to)
        {
            var dot = Vector3.Dot(from, to);
            if (dot > -.9999f) return Quaternion.Normalize(new Quaternion(Vector3.Cross(from, to), 1f + dot));
            var helper = MathF.Abs(from.X) < .9f ? Vector3.UnitX : Vector3.UnitY;
            return Quaternion.CreateFromAxisAngle(Vector3.Normalize(Vector3.Cross(from, helper)), MathF.PI);
        }
    }
}
