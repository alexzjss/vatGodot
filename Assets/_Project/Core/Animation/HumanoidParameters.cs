using System;
using System.Numerics;
using VAT.Core.Combat;
using VAT.Core.World;

namespace VAT.Core.Animation
{
    public enum HumanoidPose
    {
        Locomotion, Jump, Fall, Dash, Dodge, Guard, PerfectParry, Drink,
        Light1, Light2, Light3, Light4, Heavy, GuardBreak, Launcher, Knockback, Finisher,
        AirLight1, AirLight2, AirLight3, AirSlam, Skill, Ultimate, Hitstun, Knockdown,
        Rise, Dead, Swim, Horse
    }

    public readonly struct HumanoidParameters
    {
        public const float StrafeSpeed = 4f;
        public const float BackpedalSpeed = 3.5f;
        public const float RunStrafeSpeed = 6.5f;
        public const float RunBackpedalSpeed = 5f;
        public const string Layer = "Base Layer";
        public const string MoveXName = "MoveX";
        public const string MoveZName = "MoveZ";
        public const string PaceName = "TravelPace";
        public const string LeftPlantName = "LeftFootPlant";
        public const string RightPlantName = "RightFootPlant";

        public readonly HumanoidPose Pose;
        public readonly Vector2 LocalVelocity;
        public readonly float TravelPace;

        private HumanoidParameters(HumanoidPose pose, Vector2 localVelocity, float travelPace)
        {
            Pose = pose;
            LocalVelocity = localVelocity;
            TravelPace = Math.Clamp(travelPace, 0f, 1f);
        }

        public bool UseFootIk => Pose == HumanoidPose.Locomotion || Pose == HumanoidPose.Guard;

        public static Vector2 GroundVelocity(Vector2 input, bool sprint)
        {
            if (input.LengthSquared() > 1f) input = Vector2.Normalize(input);
            var forward = input.Y >= 0
                ? (sprint ? OpenWorldState.SprintSpeed : OpenWorldState.TrotSpeed)
                : (sprint ? RunBackpedalSpeed : BackpedalSpeed);
            return new Vector2(input.X * (sprint ? RunStrafeSpeed : StrafeSpeed), input.Y * forward);
        }

        public static HumanoidParameters Evaluate(TravelMode travel, CombatState combat, ComboStrike strike,
            int comboStep, bool grounded, bool drinking, Vector2 localVelocity, float verticalSpeed,
            float travelPace = 0)
        {
            var pose = travel switch
            {
                TravelMode.Swim => HumanoidPose.Swim,
                TravelMode.Horse => HumanoidPose.Horse,
                _ => CombatPose(combat, strike, comboStep, grounded, drinking, verticalSpeed)
            };
            return new HumanoidParameters(pose, localVelocity, travelPace);
        }

        private static HumanoidPose CombatPose(CombatState combat, ComboStrike strike, int comboStep,
            bool grounded, bool drinking, float verticalSpeed) => combat switch
            {
                CombatState.Dash => HumanoidPose.Dash,
                CombatState.Dodge => HumanoidPose.Dodge,
                CombatState.Guard => HumanoidPose.Guard,
                CombatState.PerfectParry => HumanoidPose.PerfectParry,
                CombatState.GroundCombo or CombatState.AirCombo => StrikePose(strike, comboStep),
                CombatState.Skill => HumanoidPose.Skill,
                CombatState.Ultimate => HumanoidPose.Ultimate,
                CombatState.Hitstun => HumanoidPose.Hitstun,
                CombatState.Knockdown => HumanoidPose.Knockdown,
                CombatState.RiseOnce => HumanoidPose.Rise,
                CombatState.Dead => HumanoidPose.Dead,
                _ when drinking => HumanoidPose.Drink,
                _ when !grounded => verticalSpeed > 0 ? HumanoidPose.Jump : HumanoidPose.Fall,
                _ => HumanoidPose.Locomotion
            };

        public static float FadeSeconds(HumanoidPose pose) => pose switch
        {
            HumanoidPose.Locomotion or HumanoidPose.Swim or HumanoidPose.Horse => .12f,
            HumanoidPose.Dash or HumanoidPose.Dodge or HumanoidPose.Hitstun => .045f,
            _ => .075f
        };

        private static HumanoidPose StrikePose(ComboStrike strike, int step) => strike switch
        {
            ComboStrike.Light => (HumanoidPose)((int)HumanoidPose.Light1 + Math.Clamp(step, 1, 4) - 1),
            ComboStrike.AirLight => (HumanoidPose)((int)HumanoidPose.AirLight1 + Math.Clamp(step, 1, 3) - 1),
            ComboStrike.Heavy => HumanoidPose.Heavy,
            ComboStrike.GuardBreak => HumanoidPose.GuardBreak,
            ComboStrike.Launcher => HumanoidPose.Launcher,
            ComboStrike.Knockback => HumanoidPose.Knockback,
            ComboStrike.Finisher => HumanoidPose.Finisher,
            ComboStrike.AirSlam => HumanoidPose.AirSlam,
            _ => HumanoidPose.Locomotion
        };
    }
}
