using System;

namespace VAT.Core.Animation
{
    public static class HumanoidJointLimits
    {
        public const float Elbow = 146, Knee = 148, Pronation = 82, WristUp = 22, WristDown = 42,
            GripOpen = 40, GripClose = 12, GripTurn = 72, GripBack = 8,
            NeckYaw = 74, NeckPitch = 48, NeckRoll = 34, FootTwist = 38, FootBend = 54,
            HipFlex = 130, HipExt = 50, HipOut = 95, HipIn = 45;

        public static (float Pitch, float Twist, float Roll) ClampBoneEuler(string boneName,
            float pitch, float twist, float roll)
        {
            return boneName switch
            {
                "haL" or "haR" => (Clamp(pitch, -WristUp, WristDown),
                    Clamp(twist, -GripTurn, GripTurn), Clamp(roll, -GripBack, GripBack)),
                "foL" or "foR" => (Clamp(pitch, -Elbow, 0), Clamp(twist, -Pronation, Pronation), roll),
                "shL" or "shR" => (Clamp(pitch, 0, Knee), twist, roll),
                "head" => (Clamp(pitch, -NeckPitch, NeckPitch), Clamp(twist, -NeckYaw, NeckYaw),
                    Clamp(roll, -NeckRoll, NeckRoll)),
                "ftL" or "ftR" => (Clamp(pitch, -FootBend, FootBend), Clamp(twist, -FootTwist, FootTwist), roll),
                "thL" => (Clamp(pitch, -HipFlex, HipExt), twist, Clamp(roll, -HipIn, HipOut)),
                "thR" => (Clamp(pitch, -HipFlex, HipExt), twist, Clamp(roll, -HipOut, HipIn)),
                _ => (pitch, twist, roll)
            };
        }

        public static bool ValidateWristAndGrip(float pitch, float twist, float roll) =>
            ClampBoneEuler("haR", pitch, twist, roll) == (pitch, twist, roll);

        public static bool ValidateFootPlant(float start, float end, float contactHeight,
            float speed, float duration, float tolerance = .001f) =>
            duration > 0 && Math.Abs(contactHeight) <= tolerance &&
            Math.Abs(end - start + speed * duration) <= tolerance;

        internal static float Clamp(float value, float min, float max) => Math.Max(min, Math.Min(max, value));
    }
}
