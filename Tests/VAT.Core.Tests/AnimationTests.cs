using System;
using System.Numerics;
using VAT.Core.Animation;
using VAT.Core.Combat;
using VAT.Core.World;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class AnimationTests
    {
        [Theory]
        [InlineData(0, 1, false, 0, 5.5f)]
        [InlineData(0, 1, true, 0, 9)]
        [InlineData(-1, 0, false, -4, 0)]
        [InlineData(1, 0, true, 6.5f, 0)]
        [InlineData(0, -1, false, 0, -3.5f)]
        [InlineData(0, -1, true, 0, -5)]
        public void GroundVelocityMatchesDirectionalBlendThresholds(float x, float z, bool sprint, float vx, float vz)
        {
            Assert.Equal(new Vector2(vx, vz), HumanoidParameters.GroundVelocity(new Vector2(x, z), sprint));
        }

        [Fact]
        public void DiagonalMotionIsCappedAndAnalogMotionIsPreserved()
        {
            Assert.Equal(2.75f, HumanoidParameters.GroundVelocity(new Vector2(0, .5f), false).Y);
            Assert.InRange(HumanoidParameters.GroundVelocity(Vector2.One, true).Length(), 0, 9);
        }

        [Theory]
        [InlineData(TravelMode.Trot, CombatState.Move, ComboStrike.None, 0, true, 0, false, HumanoidPose.Locomotion, true)]
        [InlineData(TravelMode.Sprint, CombatState.Idle, ComboStrike.None, 0, false, 1, false, HumanoidPose.Jump, false)]
        [InlineData(TravelMode.Trot, CombatState.Idle, ComboStrike.None, 0, false, -1, false, HumanoidPose.Fall, false)]
        [InlineData(TravelMode.Trot, CombatState.Guard, ComboStrike.None, 0, true, 0, false, HumanoidPose.Guard, true)]
        [InlineData(TravelMode.Trot, CombatState.Idle, ComboStrike.None, 0, true, 0, true, HumanoidPose.Drink, false)]
        [InlineData(TravelMode.Trot, CombatState.Dodge, ComboStrike.None, 0, true, 0, false, HumanoidPose.Dodge, false)]
        [InlineData(TravelMode.Trot, CombatState.GroundCombo, ComboStrike.Light, 4, true, 0, false, HumanoidPose.Light4, false)]
        [InlineData(TravelMode.Trot, CombatState.GroundCombo, ComboStrike.Launcher, 2, true, 0, false, HumanoidPose.Launcher, false)]
        [InlineData(TravelMode.Trot, CombatState.AirCombo, ComboStrike.AirLight, 3, false, 0, false, HumanoidPose.AirLight3, false)]
        [InlineData(TravelMode.Trot, CombatState.AirCombo, ComboStrike.AirSlam, 4, false, -8, false, HumanoidPose.AirSlam, false)]
        [InlineData(TravelMode.Trot, CombatState.Ultimate, ComboStrike.None, 0, true, 0, false, HumanoidPose.Ultimate, false)]
        [InlineData(TravelMode.Swim, CombatState.AirCombo, ComboStrike.AirSlam, 4, false, 0, false, HumanoidPose.Swim, false)]
        [InlineData(TravelMode.Horse, CombatState.Idle, ComboStrike.None, 0, true, 0, false, HumanoidPose.Horse, false)]
        public void SelectsPoseAndIkPolicy(TravelMode travel, CombatState state, ComboStrike strike, int step,
            bool grounded, float verticalSpeed, bool drinking, HumanoidPose expected, bool footIk)
        {
            var parameters = HumanoidParameters.Evaluate(travel, state, strike, step, grounded, drinking,
                new Vector2(1, 2), verticalSpeed, 2);
            Assert.Equal(expected, parameters.Pose);
            Assert.Equal(footIk, parameters.UseFootIk);
            Assert.Equal(new Vector2(1, 2), parameters.LocalVelocity);
            Assert.Equal(1, parameters.TravelPace);
        }

        [Fact]
        public void ActionAllowsOneImpactAndDashCancelsBeforeComboLinks()
        {
            var timing = new ActionTiming();
            timing.Begin(.4f, true);
            Assert.False(timing.Tick(.1f));
            Assert.False(timing.CanCancel(ActionInput.Dash));
            Assert.True(timing.Tick(.1f));
            Assert.True(timing.CanCancel(ActionInput.Dash));
            Assert.False(timing.CanCancel(ActionInput.Light));
            Assert.False(timing.Tick(.05f));
            Assert.True(timing.CanCancel(ActionInput.Light));
            Assert.False(timing.Tick(.2f));
            Assert.False(timing.Active);
        }

        [Fact]
        public void BufferedInputCrossesTheLinkWindowButExpiresAndResets()
        {
            var timing = new ActionTiming();
            timing.Begin(.4f, true);
            timing.Tick(.12f);
            timing.Buffer(ActionInput.Light);
            timing.Tick(.12f);
            Assert.True(timing.CanCancel(ActionInput.Light));
            Assert.Equal(ActionInput.Light, timing.Peek());
            timing.Tick(.07f);
            Assert.Equal(ActionInput.None, timing.Peek());
            timing.Buffer(ActionInput.Dodge);
            timing.Reset();
            Assert.Equal(ActionInput.None, timing.Peek());
            Assert.False(timing.Active);
            Assert.False(timing.Tick(1));
        }

        [Fact]
        public void GripPreventsBothOvertwistAndBladePointingBack()
        {
            var twist = HumanoidConstraints.LimitGrip(Quaternion.Identity,
                Quaternion.CreateFromAxisAngle(Vector3.UnitX, MathF.PI), Vector3.UnitX, Vector3.UnitX);
            var angle = 2f * MathF.Acos(MathF.Abs(twist.W)) * 180f / MathF.PI;
            Assert.InRange(angle, 71.9f, 72.1f);

            var tilted = Quaternion.CreateFromAxisAngle(Vector3.UnitY, MathF.PI / 3f);
            var limited = HumanoidConstraints.LimitGrip(Quaternion.Identity, tilted, Vector3.UnitZ, -Vector3.UnitX);
            Assert.InRange(Vector3.Dot(Vector3.Transform(Vector3.UnitZ, limited), -Vector3.UnitX), -.14f, 0);
        }

        [Fact]
        public void FootIkRejectsUnreachableOrSteepSurfacesAndKeepsPlantThroughCurveNoise()
        {
            var animated = new Vector3(0, .1f, 0);
            Assert.True(HumanoidConstraints.TryFootGoal(animated, Vector3.Zero, Vector3.UnitY, .03f, out var target));
            Assert.Equal(.03f, target.Y);
            Assert.False(HumanoidConstraints.TryFootGoal(animated, Vector3.UnitX, Vector3.UnitY, .03f, out _));
            Assert.False(HumanoidConstraints.TryFootGoal(animated, Vector3.Zero, Vector3.UnitX, .03f, out _));
            Assert.False(HumanoidConstraints.KeepFootPlant(false, .6f));
            Assert.True(HumanoidConstraints.KeepFootPlant(true, .6f));
            Assert.False(HumanoidConstraints.KeepFootPlant(true, .2f));
        }
    }
}
