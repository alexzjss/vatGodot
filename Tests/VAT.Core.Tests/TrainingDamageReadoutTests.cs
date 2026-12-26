using System;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class TrainingDamageReadoutTests
    {
        [Fact]
        public void TracksHealthLostOnTheLatestHitWithoutTreatingHealingAsDamage()
        {
            var readout = new TrainingDamageReadout();
            readout.Observe(100);
            readout.Observe(60);
            Assert.Equal(40f, readout.LastDamage);
            readout.Observe(70);
            readout.Observe(70);
            Assert.Equal(40f, readout.LastDamage);
            readout.Observe(50);
            Assert.Equal(20f, readout.LastDamage);
        }

        [Fact]
        public void StartsAndResetsWithoutAnExistingHealthSample()
        {
            var readout = new TrainingDamageReadout();
            Assert.Equal(0f, readout.LastDamage);
            readout.Observe(100);
            readout.Observe(70);
            readout.Reset();
            readout.Observe(40);
            Assert.Equal(0f, readout.LastDamage);
        }

        [Theory]
        [InlineData(-1f)]
        [InlineData(float.NaN)]
        [InlineData(float.PositiveInfinity)]
        public void RejectsInvalidHealthWithoutLosingThePreviousSample(float invalid)
        {
            var readout = new TrainingDamageReadout();
            readout.Observe(100);
            Assert.Throws<ArgumentOutOfRangeException>(() => readout.Observe(invalid));
            readout.Observe(90);
            Assert.Equal(10f, readout.LastDamage);
        }
    }
}
