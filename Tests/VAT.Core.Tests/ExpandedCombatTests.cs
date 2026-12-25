using System;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class ExpandedCombatTests
    {
        [Fact]
        public void DodgeIgnoresHitsOnlyDuringItsInvulnerabilityWindow()
        {
            var fighter = Fighter();
            Assert.False(fighter.IsInvulnerable);
            Assert.True(fighter.TryStartAction(CombatState.Dodge));
            fighter.Tick(.21f);
            Assert.True(fighter.IsInvulnerable);
            Assert.Equal(HitResult.Ignored, fighter.ReceiveHit(20, 20, parryable: false));
            Assert.Equal(100, fighter.Health);
            fighter.Tick(.011f);
            Assert.False(fighter.IsInvulnerable);
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(20, 0));
            Assert.False(fighter.TryStartAction(CombatState.Dodge));
        }

        [Fact]
        public void BrokenGuardRegeneratesOnlyAfterStunAndAllyGuardIsCapped()
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(.2f);
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, 1, parryable: true, forceGuardBreak: true));
            Assert.Equal(CombatState.Hitstun, fighter.State);
            Assert.True(fighter.IsGuardBroken);
            fighter.FinishAction();
            fighter.Tick(.5f);
            Assert.Equal(CombatState.GuardBroken, fighter.State);
            Assert.Equal(0, fighter.Guard);
            Assert.False(fighter.TryStartGuard());
            fighter.Tick(1.25f);
            Assert.False(fighter.IsGuardBroken);
            Assert.Equal(3, fighter.Guard, 4);
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(1);
            Assert.Equal(3, fighter.Guard);
            fighter.ReleaseGuard();
            fighter.SetAllyGuard(true);
            fighter.Tick(10);
            Assert.Equal(7.5f, fighter.Guard);
            float hp = fighter.Health;
            fighter.ReceiveHit(10, 0);
            Assert.Equal(hp - 10, fighter.Health);
        }

        [Fact]
        public void ShortFollowUpHitstunReturnsToGuardBreakUntilItExpires()
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(.2f);
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, fighter.MaxGuard));
            fighter.Tick(.25f);
            Assert.Equal(CombatState.GuardBroken, fighter.State);

            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, 0));
            fighter.Tick(.25f);
            Assert.Equal(CombatState.Hitstun, fighter.State);
            fighter.FinishAction();
            Assert.Equal(CombatState.GuardBroken, fighter.State);
            Assert.True(fighter.IsGuardBroken);
            Assert.False(fighter.TryStartAction(CombatState.Dodge));

            fighter.Tick(.5f);
            Assert.Equal(CombatState.GuardBroken, fighter.State);
            fighter.Tick(.25f);
            Assert.Equal(CombatState.Idle, fighter.State);
            Assert.True(fighter.TryStartAction(CombatState.Dodge));
        }

        [Fact]
        public void AFollowUpHitOutlastsTheOldGuardBreakTimer()
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(.2f);
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, fighter.MaxGuard));
            fighter.Tick(DifficultyTuning.GuardBreakStunSeconds - .05f);
            Assert.Equal(CombatState.GuardBroken, fighter.State);

            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, 0));
            Assert.True(fighter.IsGuardBroken);
            fighter.SetMoving(true);
            fighter.Tick(.1f);
            Assert.Equal(CombatState.Hitstun, fighter.State);
            Assert.False(fighter.IsGuardBroken);
            Assert.Equal(0, fighter.Guard);
            Assert.False(fighter.TryStartAction(CombatState.Dodge));

            fighter.FinishAction();
            Assert.Equal(CombatState.Move, fighter.State);
            Assert.True(fighter.TryStartAction(CombatState.Dodge));
        }

        [Fact]
        public void AirChaseCarriesDamageScalingAndDashResetsChainAfterSlam()
        {
            var combo = new ComboSystem();
            Assert.False(combo.TryAirChase());
            Assert.False(combo.CanDashCancel);
            combo.Attack(ComboInput.Light);
            combo.Attack(ComboInput.Light);
            Assert.Equal(ComboStrike.Launcher, combo.Attack(ComboInput.Heavy));
            Assert.True(combo.IsAirborne);
            Assert.True(combo.CanDashCancel);
            Assert.True(combo.TryDashCancel());
            Assert.False(combo.TryAirChase());
            Assert.Equal(3, combo.HitCount);
            Assert.Equal(.8f, combo.ComboDamageMultiplier, 4);
            Assert.Equal(ComboStrike.AirLight, combo.Attack(ComboInput.Light));
            Assert.Equal(ComboStrike.AirSlam, combo.Attack(ComboInput.Heavy));
            Assert.Equal(ComboStrike.None, combo.Attack(ComboInput.Heavy));
            Assert.Equal(5, combo.HitCount);
            Assert.Equal(.6f, combo.ComboDamageMultiplier, 4);
            Assert.True(combo.TryDashCancel());
            Assert.False(combo.IsAirborne);
            Assert.Equal(0, combo.HitCount);
            Assert.Throws<ArgumentOutOfRangeException>(() => combo.Attack((ComboInput)99));
        }

        [Fact]
        public void LandingAfterAirSlamAllowsAnImmediateGroundAttack()
        {
            var combo = new ComboSystem();
            Assert.Equal(ComboStrike.AirLight, combo.Attack(ComboInput.Light, airborne: true));
            Assert.Equal(ComboStrike.AirSlam, combo.Attack(ComboInput.Heavy, airborne: true));
            Assert.Equal(ComboStrike.None, combo.Attack(ComboInput.Light, airborne: true));

            combo.Land();
            Assert.False(combo.IsAirborne);
            Assert.Equal(ComboStrike.Light, combo.Attack(ComboInput.Light));
            Assert.Equal(1, combo.HitCount);
        }

        [Fact]
        public void BetweenFightsRevivesBothTypesOfFallenAndDoesNotRefillFlasks()
        {
            var party = Trio();
            var dead = party.Heroes[0].Combat;
            var down = party.Heroes[1].Combat;
            dead.ReceiveHit(50, 0);
            dead.FinishAction();
            Assert.True(dead.TryDrinkFlask());
            dead.ReceiveHit(50, 0);
            dead.GiveUp();
            down.ReceiveHit(100, 0);
            Assert.Equal(2, party.ReviveFallenBetweenFights());
            Assert.Equal(30, dead.Health, 4);
            Assert.Equal(30, down.Health, 4);
            Assert.Equal(0, dead.FlaskCharges);
            Assert.Equal(1, down.FlaskCharges);
            Assert.Equal(100, party.Heroes[2].Combat.Health);
            Assert.Equal(0, party.ReviveFallenBetweenFights());
        }

        [Fact]
        public void TeamCataclysmIsAtomicAndUsesAnActualCutscene()
        {
            var party = Trio();
            var loadout = Loadout(party.ActiveHero);
            foreach (var hero in party.Heroes) hero.Combo.GainGauge(hero.Combo.MaxGauge);
            party.Heroes[2].Combat.ReceiveHit(100, 0);
            Assert.False(party.TryTriggerTrioCataclysm(loadout, out _));
            Assert.All(party.Heroes, hero => Assert.True(hero.Combo.CanUseUltimate));
            party.ReviveFallenBetweenFights();
            Assert.True(party.CanTriggerTrioCataclysm());
            Assert.True(party.TryTriggerTrioCataclysm(loadout, out var ultimate));
            Assert.True(ultimate.IsTeamResonance);
            Assert.Equal(1.2f, loadout.CutsceneRemaining);
            Assert.Equal(CombatState.Ultimate, party.ActiveHero.Combat.State);
            Assert.All(party.Heroes, hero => Assert.Equal(0, hero.Combo.Gauge));
            Assert.False(party.TryTriggerTrioCataclysm());
        }

        [Fact]
        public void QuickSwapCommitsSkillOrUltimateOnlyWhenBothAreAvailable()
        {
            var party = Trio();
            var first = Loadout(party.Heroes[0]);
            var second = Loadout(party.Heroes[1]);
            Assert.False(party.TryQuickSwapIntoSkill(1, second, "enbu", out _));
            Assert.Equal(0, party.ActiveIndex);
            party.Heroes[1].Combo.GainEnergy(100);
            Assert.False(party.TryQuickSwapIntoSkill(1, first, "raijin", out _));
            Assert.False(party.TryQuickSwapIntoSkill(9, second, "enbu", out _));
            Assert.True(party.TryQuickSwapIntoSkill(1, second, "enbu", out var skill));
            Assert.Equal(ElementType.Fire, skill.Element);
            Assert.Equal(CombatState.Skill, party.ActiveHero.Combat.State);
            Assert.Equal(100 - skill.EnergyCost, party.ActiveHero.Combo.Energy);
            party.Heroes[0].Combo.GainGauge(100);
            Assert.False(party.TryQuickSwapIntoUltimate(0, first, "canhao-de-raios", out _));
            Assert.Equal(100, party.Heroes[0].Combo.Gauge);
            party.Tick(DifficultyTuning.HeroSwapCooldownSeconds);
            Assert.True(party.TryQuickSwapIntoUltimate(0, first, "canhao-de-raios", out var ultimate));
            Assert.Equal(0, party.ActiveIndex);
            Assert.Same(ultimate, first.ActiveUltimate);
            Assert.Equal(CombatState.Ultimate, party.ActiveHero.Combat.State);
        }

        [Theory]
        [InlineData(ElementType.Thunder, ElementType.Fire, ElementalReaction.Overload)]
        [InlineData(ElementType.Fire, ElementType.Thunder, ElementalReaction.Overload)]
        [InlineData(ElementType.Wind, ElementType.Fire, ElementalReaction.Swirl)]
        [InlineData(ElementType.Thunder, ElementType.Wind, ElementalReaction.Swirl)]
        [InlineData(ElementType.Wind, ElementType.Shadow, ElementalReaction.Swirl)]
        [InlineData(ElementType.Shadow, ElementType.Light, ElementalReaction.Eclipse)]
        [InlineData(ElementType.Light, ElementType.Shadow, ElementalReaction.Eclipse)]
        public void ElementalReactionConsumesTheTargetsAuraAndReturnsFeedback(ElementType first, ElementType second,
            ElementalReaction reaction)
        {
            var target = new ElementalReactions();
            Assert.Equal(ElementalReaction.None, target.Apply(first).Reaction);
            Assert.Equal(ElementalReaction.None, target.Apply(ElementType.None).Reaction);
            Assert.Equal(first, target.LastElement);
            var preview = target.Preview(second);
            Assert.Equal(reaction, preview.Reaction);
            Assert.Equal(first, target.LastElement);
            var effect = target.Apply(second);
            Assert.Equal(reaction, effect.Reaction);
            Assert.True(effect.DamageMultiplier > 1);
            Assert.True(effect.HitstopSeconds > 0);
            Assert.InRange(effect.ImpactIntensity, .5f, 1);
            Assert.Equal(ElementType.None, target.LastElement);
        }

        [Fact]
        public void AuraDoesNotLeakAcrossTargetsOrLastIndefinitely()
        {
            var target = new ElementalReactions();
            var other = new ElementalReactions();
            target.Apply(ElementType.Fire);
            Assert.Equal(ElementalReaction.None, other.Apply(ElementType.Thunder).Reaction);
            target.Tick(5);
            Assert.Equal(ElementType.None, target.LastElement);
            Assert.Equal(ElementalReaction.None, target.Apply(ElementType.Thunder).Reaction);
            Assert.Throws<ArgumentOutOfRangeException>(() => target.Tick(-1));
        }

        private static CombatStateMachine Fighter() => new CombatStateMachine(100, 30);

        private static PartyCombatController Trio() => new PartyCombatController(
            new PartyHero("shinkai", Fighter(), new ComboSystem()), new PartyHero("thomas", Fighter(), new ComboSystem()),
            new PartyHero("mikhail", Fighter(), new ComboSystem()));

        private static SkillLoadoutRuntime Loadout(PartyHero hero) =>
            new SkillLoadoutRuntime(SkillCatalog.CreateDefault().FindKit(hero.Id), hero.Combo);
    }
}
