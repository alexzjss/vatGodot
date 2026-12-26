using System;
using System.Linq;
using System.Numerics;
using VAT.Core.Combat;
using Xunit;

public sealed class MikhailDemoTests
{
    [Theory]
    [InlineData(1, .25f, true)]
    [InlineData(1, .46f, false)]
    [InlineData(-.5f, 0, false)]
    public void HuntingDashHitsCrossedTargetsButNotOutsideItsSweptPath(float x, float y, bool expected)
    {
        Assert.Equal(expected, MikhailDemoHitGeometry.IsWithinDashSweep(Vector2.Zero, new Vector2(2, 0), new Vector2(x, y)));
        Assert.False(MikhailDemoHitGeometry.IsWithinDashSweep(Vector2.Zero, Vector2.Zero, new Vector2(x, y)));
    }

    [Theory]
    [InlineData(1.35f, .70f, 1, true)]
    [InlineData(1.35f, .75f, 1, false)]
    [InlineData(0, 0, 1, false)]
    [InlineData(4.9f, 0, 1, false)]
    [InlineData(1.35f, 0, 4.41f, false)]
    public void KineticTornadoOnlyHitsInsideTheVisibleFunnelAtImpact(float x, float y, float height, bool expected)
    {
        Assert.Equal(expected, MikhailDemoHitGeometry.IsInsideTornado(new Vector2(x, y), Vector2.UnitX, height));
    }

    [Theory]
    [InlineData(1, 1f, .32f, true)]
    [InlineData(1.1f, 1.67f, .155f, true)]
    [InlineData(1.4f, 1.67f, .155f, false)]
    [InlineData(0, 4.5f, .155f, true)]
    [InlineData(0, 4.6f, .155f, false)]
    public void KineticTornadoHitsWhenTheTargetVolumeOverlaps(float lateral, float height, float radius, bool expected)
    {
        Assert.Equal(expected, MikhailDemoHitGeometry.IsInsideTornado(new Vector2(1.35f, lateral), Vector2.UnitX, height, radius));
    }

    [Fact]
    public void RigAndClipCatalogHasDistinctMembersAndEventsInsideTheClips()
    {
        Assert.Equal(54, HumanoidBoneCatalog.Bones.Distinct().Count());
        Assert.Contains("Hand_R", HumanoidBoneCatalog.Bones);
        Assert.DoesNotContain(HumanoidBoneCatalog.WeaponSocket, HumanoidBoneCatalog.Bones);
        Assert.Equal(17, MikhailDemoCatalog.Clips.Select(clip => clip.Name).Distinct().Count());
        Assert.Equal(6, MikhailDemoCatalog.Skills.Select(clip => clip.Skill).Distinct().Count());
        foreach (var clip in MikhailDemoCatalog.Clips.Where(clip => clip.Impact != null))
            Assert.InRange(clip.Impact.Frame, 1, clip.Frames - 1);
        Assert.Null(MikhailDemoCatalog.Find("Unknown"));
    }

    [Fact]
    public void FourKatanaStrikesDispatchOnceAndChainExpires()
    {
        var session = new MikhailDemoSession();
        for (int i = 1; i <= 4; i++)
        {
            var clip = session.Attack(ComboInput.Light, false);
            Assert.Equal($"Attack_Light_{i}", clip.Name);
            Assert.Null(session.Attack(ComboInput.Heavy, false));
            Assert.Null(session.TriggerAnimationEvent("wrong", true, out _));
            Assert.Equal(MikhailVfxKind.BladeRibbon, session.TriggerAnimationEvent(clip.Name, true, out bool hit).Vfx);
            Assert.True(hit);
            Assert.Null(session.TriggerAnimationEvent(clip.Name, true, out _));
            session.FinishAction();
        }
        Assert.Equal(4, session.Dummy.Combo);
        Assert.Equal(807, session.Dummy.Health);
        session.Tick(3);
        Assert.Equal("Attack_Light_1", session.Attack(ComboInput.Light, false).Name);
        session.FinishAction();
        Assert.Equal("Attack_Heavy", session.Attack(ComboInput.Heavy, false).Name);
        session.FinishAction();
        Assert.Equal("Attack_Air", session.Attack(ComboInput.Light, true).Name);
    }

    [Theory]
    [InlineData(MikhailDemoSkillId.PassoDoCaoDeCaca, MikhailVfxKind.WindDash)]
    [InlineData(MikhailDemoSkillId.LaminaDeVento, MikhailVfxKind.WindBlade)]
    [InlineData(MikhailDemoSkillId.Wakaze, MikhailVfxKind.WakazeSphere)]
    [InlineData(MikhailDemoSkillId.CanhaoDeAura, MikhailVfxKind.AuraBeam)]
    [InlineData(MikhailDemoSkillId.TornadoCinetico, MikhailVfxKind.KineticTornado)]
    [InlineData(MikhailDemoSkillId.FormaPrateada, MikhailVfxKind.SilverAura)]
    public void SkillsDispatchOnTheirOwnEventEvenWithoutATarget(MikhailDemoSkillId id, MikhailVfxKind vfx)
    {
        var session = new MikhailDemoSession();
        Assert.Null(session.TriggerAnimationEvent("unused", true, out _));
        Assert.Null(session.UseSkill((MikhailDemoSkillId)(-1)));
        var clip = session.UseSkill(id);
        Assert.Equal(session.Combos.MaxEnergy - clip.Cost, session.Combos.Energy);
        Assert.Equal(clip.Cooldown, session.Cooldown(id));
        Assert.False(session.DarkenArena);
        Assert.Equal(vfx, session.TriggerAnimationEvent(clip.Name, false, out bool hit).Vfx);
        Assert.False(hit);
        Assert.Equal(TrainingDummyModel.MaxHealth, session.Dummy.Health);
        session.FinishAction();
        Assert.Null(session.UseSkill(id));
        session.Tick(clip.Cooldown);
        Assert.NotNull(session.UseSkill(id));
    }

    [Fact]
    public void AuraCutAndSilverStartOnImpactAndExpire()
    {
        var session = new MikhailDemoSession();
        var silver = session.UseSkill(MikhailDemoSkillId.FormaPrateada);
        Assert.Equal(0, session.SilverRemaining);
        session.TriggerAnimationEvent(silver.Name, true, out _);
        session.FinishAction();
        var beam = session.UseSkill(MikhailDemoSkillId.CanhaoDeAura);
        session.TriggerAnimationEvent(beam.Name, true, out _);
        Assert.Equal(766, session.Dummy.Health);
        Assert.Equal(1.2f, session.CameraCutRemaining);
        session.Tick(1);
        Assert.True(session.DarkenArena);
        session.Tick(.21f);
        Assert.False(session.DarkenArena);
        session.Tick(10);
        Assert.Equal(0, session.SilverRemaining);
    }

    [Fact]
    public void DummyTracksHitsDecayAndReset()
    {
        var dummy = new TrainingDummyModel();
        Assert.False(dummy.Hit(0, 10, 1, .1f));
        Assert.Throws<ArgumentOutOfRangeException>(() => dummy.Hit(-1, 0, 0, 0));
        Assert.True(dummy.Hit(105, 100, 2, .1f));
        Assert.Equal(895, dummy.Health);
        Assert.Equal(0, dummy.Posture);
        Assert.True(dummy.IsStaggered);
        Assert.Equal(.1f, dummy.HitStopRemaining);
        Assert.Equal(2, dummy.TakeKnockback());
        Assert.Equal(0, dummy.TakeKnockback());
        Assert.Equal(105, Assert.Single(dummy.Damage).Amount);
        Assert.Equal(1, dummy.Combo);
        Assert.Equal(21, dummy.Dps);
        dummy.Tick(3);
        Assert.False(dummy.IsStaggered);
        Assert.Equal(100, dummy.Posture);
        Assert.Equal(0, dummy.HitStopRemaining);
        Assert.Equal(0, dummy.Combo);
        dummy.Tick(2);
        Assert.Empty(dummy.Damage);
        Assert.Equal(0, dummy.Dps);
        dummy.Hit(2000, 100, 4, .1f);
        Assert.False(dummy.Hit(20, 10, 1, .1f));
        dummy.Reset();
        Assert.Equal(1000, dummy.Health);
        Assert.Equal(100, dummy.Posture);
        Assert.False(dummy.IsStaggered);
        Assert.Equal(0, dummy.TakeKnockback());
        Assert.Equal(0, dummy.HitStopRemaining);
        Assert.Equal(0, dummy.Combo);
        Assert.Empty(dummy.Damage);
        Assert.Equal(0, dummy.Dps);
    }
}
