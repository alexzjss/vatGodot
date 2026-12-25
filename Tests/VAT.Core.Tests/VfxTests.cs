using System;
using System.Collections.Generic;
using System.Numerics;
using VAT.Core.VFX;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class VfxTests
    {
        [Fact]
        public void PoolPrewarmsReusesAndDoesNotExceedMaximum()
        {
            var created = 0;
            var disposed = new List<object>();
            var pool = new VfxPool<object>(() => { created++; return new object(); }, 2, 1, disposed.Add);

            Assert.Equal(1, created);
            Assert.Equal(1, pool.PooledCount);
            var first = pool.Rent();
            var second = pool.Rent();
            Assert.Equal(2, pool.ActiveCount);
            Assert.Null(pool.Rent());
            Assert.False(pool.Release(new object()));
            Assert.True(pool.Release(first));
            Assert.False(pool.Release(first));
            Assert.Same(first, pool.Rent());
            Assert.True(pool.Discard(second));
            Assert.Same(second, Assert.Single(disposed));
            Assert.NotSame(second, pool.Rent());
            Assert.True(pool.Release(first));
            pool.Clear();
            Assert.Equal(3, disposed.Count);
            Assert.Equal(0, pool.ActiveCount);
            Assert.Equal(0, pool.PooledCount);
            Assert.False(pool.Release(first));
            Assert.NotNull(pool.Rent());
        }

        [Fact]
        public void PoolRejectsInvalidCapacityAndFactories()
        {
            Assert.Throws<ArgumentOutOfRangeException>(() => new VfxPool<object>(() => new object(), 1, 2));
            var same = new object();
            var pool = new VfxPool<object>(() => same, 2);
            pool.Rent();
            Assert.Throws<InvalidOperationException>(() => pool.Rent());
            Assert.Throws<InvalidOperationException>(() => new VfxPool<object>(() => null, 1).Rent());
        }

        [Fact]
        public void HitStopUsesTheStrongestLiveImpactAndResets()
        {
            var clock = new HitStopClock();
            Assert.False(clock.IsActive);
            clock.Trigger(HitStopImpact.Ultimate);
            Assert.Equal(.06f, clock.TimeScale);
            clock.Tick(.13);
            clock.Trigger(HitStopImpact.Heavy);
            Assert.Equal(.06f, clock.TimeScale);
            clock.Tick(.015);
            Assert.Equal(.23f, clock.TimeScale);
            clock.Tick(.063);
            Assert.False(clock.IsActive);
            clock.Trigger(HitStopImpact.Parry);
            Assert.True(clock.IsActive);
            clock.Reset();
            Assert.Equal(1f, clock.TimeScale);
            Assert.Throws<ArgumentOutOfRangeException>(() => clock.Tick(-1));
            Assert.Throws<ArgumentOutOfRangeException>(() => clock.Trigger((HitStopImpact)99));
        }

        [Theory]
        [InlineData(HitStopImpact.Light, .045, .45f)]
        [InlineData(HitStopImpact.Heavy, .078, .23f)]
        [InlineData(HitStopImpact.Special, .105, .14f)]
        [InlineData(HitStopImpact.Ultimate, .145, .06f)]
        [InlineData(HitStopImpact.Parry, .085, .18f)]
        public void HitStopProfilesExpire(HitStopImpact impact, double duration, float scale)
        {
            var clock = new HitStopClock();
            clock.Trigger(impact);
            clock.Tick(duration - .001);
            Assert.Equal(scale, clock.TimeScale);
            clock.Tick(.001);
            Assert.Equal(1f, clock.TimeScale);
        }

        [Fact]
        public void DimmerFollowsItsFullOnePointTwoSecondEnvelope()
        {
            var dimmer = new ArenaDimmerController();
            dimmer.Tick(7);
            Assert.Equal(ArenaDimmerPhase.Inactive, dimmer.Phase);
            Assert.Equal(1.2, dimmer.Duration, 6);
            dimmer.Trigger();
            Assert.Equal(ArenaDimmerPhase.FadeIn, dimmer.Phase);
            dimmer.Tick(.09);
            Assert.Equal(.5f, dimmer.Intensity);
            dimmer.Tick(.09);
            Assert.Equal(ArenaDimmerPhase.Hold, dimmer.Phase);
            Assert.Equal(1f, dimmer.Intensity);
            dimmer.Tick(.87);
            Assert.Equal(ArenaDimmerPhase.FadeOut, dimmer.Phase);
            Assert.Equal(.5f, dimmer.Intensity, 5);
            dimmer.Tick(.15);
            Assert.Equal(ArenaDimmerPhase.Inactive, dimmer.Phase);
            Assert.Equal(0f, dimmer.Intensity);
        }

        [Theory]
        [InlineData(.09, .5f)]
        [InlineData(.25, 1f)]
        public void SkippingDimmerPreservesCurrentIntensityAndReleases(double elapsed, float intensity)
        {
            var dimmer = new ArenaDimmerController();
            dimmer.Trigger();
            dimmer.Tick(elapsed);
            dimmer.SkipCloseUp();
            Assert.Equal(ArenaDimmerPhase.FadeOut, dimmer.Phase);
            Assert.Equal(intensity, dimmer.Intensity);
            dimmer.Tick(.15);
            dimmer.SkipCloseUp();
            Assert.Equal(intensity / 2, dimmer.Intensity, 5);
            dimmer.Tick(.15);
            Assert.Equal(ArenaDimmerPhase.Inactive, dimmer.Phase);
        }

        [Fact]
        public void DimmerHandlesImmediateSkipAndRejectsInvalidDurations()
        {
            var dimmer = new ArenaDimmerController();
            dimmer.Trigger();
            dimmer.SkipCloseUp();
            Assert.Equal(ArenaDimmerPhase.Inactive, dimmer.Phase);
            Assert.Throws<ArgumentException>(() => new ArenaDimmerController(fadeOut: 0));
            Assert.Throws<ArgumentOutOfRangeException>(() => dimmer.Tick(double.NaN));
        }

        [Fact]
        public void TrailKeepsLatestSamplesInOrderAndExpiresByAge()
        {
            var trail = new SlashTrailBuffer(2);
            var width = trail.Width;
            Assert.Throws<ArgumentOutOfRangeException>(() => trail.GetNormalizedAge(0));
            trail.AddSample(Vector3.Zero, Vector3.One);
            trail.Tick(.06);
            trail.AddSample(Vector3.UnitX, Vector3.UnitY);
            Assert.Equal(.5f, trail.GetNormalizedAge(0));
            trail.AddSample(Vector3.UnitY, Vector3.UnitZ);
            Assert.Equal(2, trail.Count);
            Assert.Equal(Vector3.UnitX, trail[0].Root);
            Assert.Equal(Vector3.UnitZ, trail[1].Tip);
            trail.Tick(.12);
            Assert.Equal(0, trail.Count);
            trail.AddSample(Vector3.Zero, Vector3.One);
            trail.SetStyle(TrailStyle.HeavyPainted);
            Assert.Equal(0, trail.Count);
            Assert.True(trail.Width > width);
            trail.SetStyle(TrailStyle.SpecialPainted);
            trail.AddSample(Vector3.Zero, Vector3.One);
            trail.Tick(.2);
            Assert.Equal(.625f, trail.GetNormalizedAge(0));
            trail.Clear();
            Assert.Equal(0, trail.Count);
            Assert.Throws<ArgumentOutOfRangeException>(() => trail.Tick(double.PositiveInfinity));
        }

        [Fact]
        public void TimelineDispatchesAllDueEventsOnceInStableOrder()
        {
            var timeline = new SkillVfxTimeline(new[]
            {
                new SkillVfxEvent(.4, SkillVfxEventKind.SlashTrailEnd),
                new SkillVfxEvent(0, SkillVfxEventKind.SlashTrailStart, trail: TrailStyle.SpecialPainted),
                new SkillVfxEvent(.2, SkillVfxEventKind.SpawnElement, VfxElement.Fire, .8, effectKey: "burst"),
                new SkillVfxEvent(.2, SkillVfxEventKind.HitStop, impact: HitStopImpact.Special),
                new SkillVfxEvent(.05, SkillVfxEventKind.ArenaDim),
                new SkillVfxEvent(.3, SkillVfxEventKind.Aura, VfxElement.Dark)
            });
            var fired = new List<SkillVfxEvent>();
            timeline.Tick(0, fired.Add);
            Assert.Equal(TrailStyle.SpecialPainted, Assert.Single(fired).Trail);
            timeline.Tick(.2, fired.Add);
            Assert.Collection(fired,
                e => Assert.Equal(SkillVfxEventKind.SlashTrailStart, e.Kind),
                e => Assert.Equal(SkillVfxEventKind.ArenaDim, e.Kind),
                e => { Assert.Equal(VfxElement.Fire, e.Element); Assert.Equal("burst", e.EffectKey); Assert.Equal(.8, e.Duration); },
                e => Assert.Equal(HitStopImpact.Special, e.Impact));
            Assert.False(timeline.IsComplete);
            timeline.Tick(1, fired.Add);
            Assert.True(timeline.IsComplete);
            Assert.Equal(SkillVfxEventKind.Aura, fired[4].Kind);
            Assert.Equal(SkillVfxEventKind.SlashTrailEnd, fired[5].Kind);
            timeline.Tick(1, fired.Add);
            Assert.Equal(6, fired.Count);
        }

        [Fact]
        public void EmptyTimelineDoesNotDispatchAndNegativeTimesAreRejected()
        {
            var timeline = new SkillVfxTimeline(Array.Empty<SkillVfxEvent>());
            Assert.True(timeline.IsComplete);
            timeline.Tick(2, _ => throw new InvalidOperationException());
            Assert.Throws<ArgumentOutOfRangeException>(() => timeline.Tick(-1, _ => { }));
            Assert.Throws<ArgumentOutOfRangeException>(() => new SkillVfxEvent(-1, SkillVfxEventKind.Aura));
            Assert.Throws<ArgumentOutOfRangeException>(() => new SkillVfxEvent(0, SkillVfxEventKind.Aura, duration: -1));
        }

        [Theory]
        [InlineData(VfxElement.None)]
        [InlineData(VfxElement.Lightning)]
        [InlineData(VfxElement.Fire)]
        [InlineData(VfxElement.Wind)]
        [InlineData(VfxElement.Water)]
        [InlineData(VfxElement.Poison)]
        [InlineData(VfxElement.Smoke)]
        [InlineData(VfxElement.Dark)]
        [InlineData(VfxElement.GoldAura)]
        public void PalettesHaveBrighterCores(VfxElement element)
        {
            var palette = VfxPresets.For(element);
            Assert.True(palette.Core.R > palette.Body.R && palette.Core.G > palette.Body.G && palette.Core.B > palette.Body.B);
            Assert.Throws<ArgumentOutOfRangeException>(() => VfxPresets.For((VfxElement)(-1)));
        }
    }
}
