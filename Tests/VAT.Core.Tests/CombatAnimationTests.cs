using System;
using System.IO;
using System.Linq;
using System.Text.Json;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class CombatAnimationTests
    {
        [Fact]
        public void CatalogMatchesTheBakedClips()
        {
            var path = Path.Combine(AppContext.BaseDirectory, "Seed", "animation_clips.json");
            using var document = JsonDocument.Parse(File.ReadAllText(path));
            var baked = document.RootElement.EnumerateArray().ToArray();

            Assert.Equal(baked.Select(c => c.GetProperty("name").GetString()),
                CombatAnimationCatalog.All.Select(c => c.Name));
            foreach (var (entry, clip) in baked.Zip(CombatAnimationCatalog.All))
            {
                Assert.Equal(entry.GetProperty("frames").GetInt32() / CombatAnimationCatalog.FrameRate, clip.Length);
                Assert.Equal(entry.GetProperty("contact").GetInt32() / CombatAnimationCatalog.FrameRate, clip.Contact);
                Assert.Equal(entry.GetProperty("loop").GetBoolean(), clip.Loop);
            }

            float Speed(string name) => baked.Single(c => c.GetProperty("name").GetString() == name)
                .GetProperty("speed").GetSingle();
            Assert.Equal(Speed("Walk"), CombatAnimationCatalog.WalkSpeed);
            Assert.Equal(Speed("Run"), CombatAnimationCatalog.RunSpeed);
            Assert.Equal(Speed("Ninja_Run"), CombatAnimationCatalog.NinjaRunSpeed);
        }

        [Theory]
        [InlineData(ComboStrike.Light, 1, "Punch_Jab")]
        [InlineData(ComboStrike.Light, 2, "Punch_Cross")]
        [InlineData(ComboStrike.Heavy, 0, "Punch_Cross")]
        [InlineData(ComboStrike.GuardBreak, 1, "Palm_Strike")]
        [InlineData(ComboStrike.Launcher, 2, "Uppercut")]
        [InlineData(ComboStrike.Knockback, 3, "Kick_Roundhouse")]
        [InlineData(ComboStrike.Finisher, 4, "Palm_Strike")]
        [InlineData(ComboStrike.AirLight, 1, "Punch_Jab")]
        [InlineData(ComboStrike.AirSlam, 4, "Kick_Roundhouse")]
        public void EveryStrikeHasAClipWithContact(ComboStrike strike, int lights, string expected)
        {
            var state = strike == ComboStrike.AirLight || strike == ComboStrike.AirSlam
                ? CombatState.AirCombo : CombatState.GroundCombo;
            var clip = CombatAnimationCatalog.ForAction(state, strike, lights);

            Assert.Equal(expected, clip.Name);
            Assert.InRange(clip.Contact, 1 / CombatAnimationCatalog.FrameRate, clip.Length);
        }

        [Theory]
        [InlineData(CombatState.Dash, "Dash")]
        [InlineData(CombatState.Dodge, "Dash")]
        [InlineData(CombatState.Skill, "Palm_Strike")]
        [InlineData(CombatState.Ultimate, "Hand_Seals")]
        public void ActionsWithoutComboStrikeHaveClips(CombatState state, string expected) =>
            Assert.Equal(expected, CombatAnimationCatalog.ForAction(state, ComboStrike.None, 0).Name);

        [Fact]
        public void StancesCoverEveryNonActionState()
        {
            foreach (CombatState state in Enum.GetValues(typeof(CombatState)))
            {
                if (CombatAnimationCatalog.IsAction(state)) continue;
                Assert.Null(CombatAnimationCatalog.ForAction(state, ComboStrike.Light, 1));
                Assert.NotNull(CombatAnimationCatalog.ForStance(state, false));
            }
            Assert.Equal("Jump", CombatAnimationCatalog.ForStance(CombatState.Idle, true).Name);
            Assert.Equal("Idle_Breathing", CombatAnimationCatalog.ForStance(CombatState.Guard, false).Name);
        }

        [Fact]
        public void RateFitsTheWholeClipAndItsContactInTheWindow()
        {
            foreach (var clip in CombatAnimationCatalog.All.Where(c => c.Contact > 0))
            {
                var rate = CombatAnimationCatalog.Rate(clip, .4f);
                Assert.Equal(.4f, clip.Length / rate, 5);
                Assert.True(clip.Contact / rate < .4f, clip.Name);
            }
        }
    }
}
