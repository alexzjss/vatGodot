using System;
using UnityEngine;
using VAT.Core.Skills;

namespace VAT.Runtime.Skills
{
    public static class SkillHumanoidPose
    {
        private readonly struct Channel
        {
            public Channel(string name, Func<HumanoidPose, float> angle)
            {
                Index = Array.IndexOf(HumanTrait.MuscleName, name);
                if (Index < 0) throw new InvalidOperationException("Músculo Humanoid não encontrado: " + name);
                Name = name;
                Angle = angle;
            }
            public int Index { get; }
            public string Name { get; }
            public Func<HumanoidPose, float> Angle { get; }
        }

        private static readonly Channel[] Channels =
        {
            new Channel("Spine Front-Back", p => p.SpinePitch * .65f),
            new Channel("Chest Front-Back", p => p.SpinePitch * .35f),
            new Channel("Spine Twist Left-Right", p => p.SpineYaw * .52f),
            new Channel("Chest Twist Left-Right", p => p.SpineYaw * .48f),
            new Channel("Left Arm Front-Back", p => p.LeftShoulderPitch),
            new Channel("Right Arm Front-Back", p => p.RightShoulderPitch),
            new Channel("Left Arm Down-Up", p => p.LeftShoulderRoll - 65),
            new Channel("Right Arm Down-Up", p => p.RightShoulderRoll - 65),
            new Channel("Left Forearm Stretch", p => -p.LeftElbowFlex),
            new Channel("Right Forearm Stretch", p => -p.RightElbowFlex),
            new Channel("Left Forearm Twist In-Out", p => p.LeftWristTwist),
            new Channel("Right Forearm Twist In-Out", p => p.RightWristTwist),
            new Channel("Left Upper Leg Front-Back", p => p.LeftHipPitch),
            new Channel("Right Upper Leg Front-Back", p => p.RightHipPitch),
            new Channel("Left Lower Leg Stretch", p => -p.LeftKneeFlex),
            new Channel("Right Lower Leg Stretch", p => -p.RightKneeFlex),
            new Channel("Left Foot Up-Down", p => p.LeftAnklePitch),
            new Channel("Right Foot Up-Down", p => p.RightAnklePitch)
        };

        public static void ForEachMuscle(HumanoidPose pose, Action<int, string, float> apply)
        {
            foreach (var channel in Channels)
            {
                var degrees = channel.Angle(pose);
                var range = degrees < 0 ? -HumanTrait.GetMuscleDefaultMin(channel.Index) : HumanTrait.GetMuscleDefaultMax(channel.Index);
                apply(channel.Index, channel.Name, range > 0 ? Mathf.Clamp(degrees / range, -1, 1) : 0);
            }
        }

        public static Vector3 BodyOffset(HumanoidPose pose) =>
            new Vector3(pose.HipsOffsetX, pose.HipsOffsetY, pose.HipsOffsetZ);
    }
}
