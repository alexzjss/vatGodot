using System;
using System.IO;
using System.Linq;
using VAT.Core.Animation;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class BasicAnimationTests
    {
        private static string MotionText() => File.ReadAllText(Path.Combine(AppContext.BaseDirectory, "MikhailMotion.txt"));

        [Fact]
        public void AuthoredBasicClipsHaveSafeWristsRelaxedIdleAndContinuousComboPoses()
        {
            var clips = BasicMotionLibrary.ParseMotionText(MotionText());
            Assert.Empty(BasicMotionLibrary.ValidateLibrary(clips));
            Assert.Equal(21, BasicMotionLibrary.RequiredClips.Count);
            Assert.False(clips["Idle"].Hang);
            Assert.True(clips["Idle"].IsLoop);
            var idle = clips["Idle"].Frames;
            Assert.Equal(idle.First().Angles, idle.Last().Angles);
            Assert.Equal(idle.First().HipHeight, idle.Last().HipHeight);
            Assert.Contains(idle, frame => frame.Angles["chest"] != idle.First().Angles["chest"]);
            Assert.True(clips["Guard_Loop"].IsLoop);
            Assert.False(clips["Jump_Air"].IsLoop);
            Assert.Equal(clips["Jump_Start"].Frames.Last().Angles, clips["Jump_Air"].Frames.First().Angles);
            Assert.Equal(clips["Jump_Air"].Frames.Last().Angles, clips["Land"].Frames.First().Angles);
            for (int i = 1; i < 4; i++)
            {
                var a = clips[$"Attack_Light_{i}"].Frames.Last();
                var b = clips[$"Attack_Light_{i + 1}"].Frames.First();
                Assert.Equal(a.HipHeight, b.HipHeight);
                Assert.Equal(a.HipForward, b.HipForward);
                Assert.Equal(a.Angles, b.Angles);
            }
        }

        [Theory]
        [InlineData("Attack_Light_1")]
        [InlineData("Attack_Light_2")]
        [InlineData("Attack_Light_3")]
        [InlineData("Attack_Light_4")]
        [InlineData("Attack_Heavy")]
        public void GroundStrikesLoadThenTransferWeightThroughTheImpact(string name)
        {
            var clip = BasicMotionLibrary.ParseMotionText(MotionText())[name];
            float impact = clip.Impact / clip.Duration;
            Assert.Contains(clip.Frames, frame => frame.Phase < impact && frame.HipForward < 0);
            Assert.Contains(clip.Frames, frame => Math.Abs(frame.Phase - impact) < .01f && frame.HipForward > 0);
            Assert.Contains(clip.Frames, frame => frame.Phase > impact + .05f && frame.HipForward > 0);
        }

        [Theory]
        [InlineData("Passo_do_Cão_de_Caça", .51f, .17f, 8)]
        [InlineData("Lâmina_de_Vento", .48f, .20f, 8)]
        [InlineData("Canhão_de_Aura", 1.62f, .60f, 9)]
        [InlineData("Tornado_Cinético", 1.04f, .40f, 8)]
        [InlineData("Forma_Prateada", .83f, .23f, 8)]
        [InlineData("Wakaze", 1.12f, .31f, 8)]
        public void TechniqueChoreographyAddsKeyPosesWithoutMovingCombatEvents(string name, float duration, float impact, int frames)
        {
            var clip = BasicMotionLibrary.ParseMotionText(MotionText())[name];
            Assert.Equal(duration, clip.Duration);
            Assert.Equal(impact, clip.Impact);
            Assert.True(clip.Frames.Count >= frames);
            Assert.Contains(clip.Frames, frame => frame.HipHeight < 0 && frame.Phase < impact / duration);
            Assert.Contains(clip.Frames, frame => frame.Phase > impact / duration && frame.Phase < .9f);
        }

        [Theory]
        [InlineData("Walk")]
        [InlineData("Run")]
        [InlineData("Sprint")]
        public void EachPlantedFootCancelsWorldSpeedAndTheSwingClearsTheGround(string gait)
        {
            var clip = BasicMotionLibrary.ParseMotionText(MotionText())[gait];
            float duty = BasicMotionLibrary.Duty(clip.Speed * clip.Duration);
            foreach (float offset in new[] { 0f, .5f })
            {
                float phase = (1 - offset) % 1;
                var start = BasicMotionLibrary.FootAt(phase + offset, clip.Speed, clip.Duration, 1);
                for (int i = 1; i <= 20; i++)
                {
                    float t = duty * i / 20;
                    var sample = BasicMotionLibrary.FootAt(t, clip.Speed, clip.Duration, 1);
                    Assert.True(sample.Planted);
                    Assert.True(HumanoidJointLimits.ValidateFootPlant(start.Forward, sample.Forward, sample.Height,
                        clip.Speed, t * clip.Duration));
                }
                var swing = BasicMotionLibrary.FootAt((1 + duty) / 2, clip.Speed, clip.Duration, 1);
                Assert.False(swing.Planted);
                Assert.True(swing.Height > .05f);
            }
            Assert.False(HumanoidJointLimits.ValidateFootPlant(.4f, -.3f, 0, 2, .4f));
            Assert.False(HumanoidJointLimits.ValidateFootPlant(.4f, -.4f, .05f, 2, .4f));
        }

        [Theory]
        [InlineData("Mikhail", 2, 1, .95f, 1)]
        [InlineData("Shinkai", 5, 1, .80f, .70f)]
        [InlineData("Thomas", -2, 1.10f, 1.10f, 1.10f)]
        [InlineData("other", 0, 1, 1, 1)]
        public void HeroProfilesUseDistinctStrideParameters(string id, float lean, float knee, float free, float blade)
        {
            var profile = BasicMotionLibrary.ProfileFor(id);
            Assert.Equal((lean, knee, free, blade), (profile.Lean, profile.Knee, profile.Free, profile.Blade));
            var frame = BasicMotionLibrary.ApplyHeroProfile(new MotionFrame(.2f), profile, 6);
            Assert.NotEqual(0, frame.Angles["hips"].Twist);
            Assert.True(frame.Angles["hips"].Pitch > 0);
        }

        [Fact]
        public void JointLimitsRejectOverextensionAndBackwardsGripOffsets()
        {
            Assert.Equal((-22f, 72f, -8f), HumanoidJointLimits.ClampBoneEuler("haR", -100, 95, -30));
            Assert.Equal((-146f, 82f, 0f), HumanoidJointLimits.ClampBoneEuler("foR", -200, 98, 0));
            Assert.Equal((148f, 0f, 0f), HumanoidJointLimits.ClampBoneEuler("shL", 200, 0, 0));
            Assert.False(HumanoidJointLimits.ValidateWristAndGrip(-23, 10, 2));
            Assert.False(HumanoidJointLimits.ValidateWristAndGrip(0, 10, -9));
            Assert.True(HumanoidJointLimits.ValidateWristAndGrip(15, -32, -5));
        }

        [Fact]
        public void MissingClipsAndInvalidAuthoredPosesAreDetected()
        {
            Assert.Empty(BasicMotionLibrary.ParseMotionText(""));
            var invalid = BasicMotionLibrary.ParseMotionText("@ Idle 1 -\n0 haR:0,100,0\n1");
            var errors = BasicMotionLibrary.ValidateLibrary(invalid);
            Assert.Contains("Clipe ausente: Walk.", errors);
            Assert.Contains("Idle precisa manter a base baixa e os cotovelos flexionados.", errors);
            Assert.Contains("Punho fora do limite: Idle, 0, haR.", errors);
        }

        [Theory]
        [InlineData("@ Idle 0 -\n0\n1")]
        [InlineData("@ Idle 1 1.1\n0\n1")]
        [InlineData("@ Idle 1 -\n0\n.8\n.6\n1")]
        [InlineData("@ Idle 1 -\n0\n1 haR:0,NaN,2")]
        [InlineData("@ Idle 1 -\n0\n1 forward:NaN")]
        [InlineData("@ Idle 1 -\n0\n1 forward:0 forward:1")]
        [InlineData("@ Idle 1 -\n0\n1\n@ Idle 1 -\n0\n1")]
        public void MalformedMotionTextThrows(string text) =>
            Assert.Throws<FormatException>(() => BasicMotionLibrary.ParseMotionText(text));
    }
}
