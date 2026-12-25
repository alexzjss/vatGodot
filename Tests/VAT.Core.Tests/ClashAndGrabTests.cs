using System;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class ClashAndGrabTests
    {
        [Fact]
        public void SamePressesEscapeWeakGrabButDoNotEscapeStrongGrab()
        {
            var weak = new GrabStruggle();
            var strong = new GrabStruggle();
            Assert.True(weak.TryStart(1));
            Assert.True(strong.TryStart(2));
            Assert.False(weak.TryStart(1));
            for (int i = 0; i < 6; i++)
            {
                weak.PushPlayer();
                strong.PushPlayer();
                weak.Tick(.1f);
                strong.Tick(.1f);
            }
            Assert.Equal(GrabOutcome.Escaped, weak.Outcome);
            Assert.Equal(0, weak.ThrowDamage);
            Assert.Equal(GrabOutcome.Active, strong.Outcome);
            strong.Tick(3);
            Assert.Equal(GrabOutcome.Thrown, strong.Outcome);
            Assert.True(strong.ThrowDamage > 0);
            Assert.True(strong.Knockback > 0);
        }

        [Theory]
        [InlineData(5, 1, ClashOutcome.PlayerWin)]
        [InlineData(0, 2, ClashOutcome.EnemyWin)]
        [InlineData(3, 1, ClashOutcome.Draw)]
        public void ClashResolvesPressureAndTimeout(int pushes, float strength, ClashOutcome expected)
        {
            var clash = new PowerClash();
            Assert.True(clash.TryStart(strength));
            Assert.False(clash.TryStart(strength));
            for (int i = 0; i < pushes; i++) clash.PushPlayer();
            clash.Tick(3);
            Assert.Equal(expected, clash.Outcome);
            Assert.InRange(clash.Balance, -1, 1);
            Assert.Equal(expected != ClashOutcome.Draw, clash.ExplosionDamage > 0);
            clash.Reset();
            Assert.Equal(ClashOutcome.None, clash.Outcome);
            Assert.Equal(0, clash.ExplosionDamage);
        }

        [Fact]
        public void InactiveContestsIgnoreActionsAndRejectInvalidTimeOrStrength()
        {
            var grab = new GrabStruggle();
            var clash = new PowerClash();
            grab.Tick(1);
            clash.PushPlayer();
            Assert.Equal(GrabOutcome.None, grab.Outcome);
            Assert.Equal(ClashOutcome.None, clash.Outcome);
            Assert.Throws<ArgumentOutOfRangeException>(() => grab.TryStart(0));
            Assert.Throws<ArgumentOutOfRangeException>(() => clash.TryStart(1, 0));
        }
    }
}
