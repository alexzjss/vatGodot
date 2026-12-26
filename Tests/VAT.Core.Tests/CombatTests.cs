using System;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class CombatTests
    {
        [Theory]
        [InlineData(20, HitResult.Hit, CombatState.Skill, 80)]
        [InlineData(0, HitResult.Ignored, CombatState.Skill, 100)]
        [InlineData(100, HitResult.Knockdown, CombatState.Knockdown, 0)]
        public void UninterruptedHitsKeepTheActionUnlessLethal(float damage, HitResult result, CombatState state, float health)
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartAction(CombatState.Skill));
            Assert.Equal(result, fighter.ReceiveHit(damage, 0, interrupt: false));
            Assert.Equal(state, fighter.State);
            Assert.Equal(health, fighter.Health);
        }

        [Theory]
        [InlineData(TrioKit.Shinkai, 3, 0, TrioTechnique.Absorb)]
        [InlineData(TrioKit.Shinkai, 3, 2, TrioTechnique.Absorb)]
        [InlineData(TrioKit.Shinkai, 3, 3, TrioTechnique.Discharge)]
        [InlineData(TrioKit.Thomas, 4, 3, TrioTechnique.Shukoudan)]
        public void TechniqueSlotsResolvePerHeroAndFullChargeReplacesAbsorb(TrioKit kit, int slot, int charges, TrioTechnique expected)
        {
            Assert.True(TrioTechniques.TryPick(kit, slot, charges, out var action));
            Assert.Equal(expected, action);
        }

        [Theory]
        [InlineData(TrioKit.Shinkai, 4, TrioTechnique.ThousandThunders)]
        [InlineData(TrioKit.Thomas, 5, TrioTechnique.SickPunch)]
        public void UltimateIsSeparateFromRegularSlots(TrioKit kit, int count, TrioTechnique ultimate)
        {
            Assert.Equal(count, TrioTechniques.Count(kit));
            Assert.False(TrioTechniques.TryPick(kit, -1, 0, out _));
            Assert.False(TrioTechniques.TryPick(kit, count, 0, out _));
            Assert.Equal(ultimate, TrioTechniques.Ultimate(kit));
            Assert.Equal(0, TrioTechniques.Timing(ultimate).Cost);
        }

        [Fact]
        public void EveryTechniqueHasAnImpactBeforeItsRecoveryEnds()
        {
            foreach (var technique in Enum.GetValues<TrioTechnique>())
            {
                var timing = TrioTechniques.Timing(technique);
                Assert.InRange(timing.Impact, .01f, timing.Duration - .01f);
            }
            Assert.Throws<ArgumentOutOfRangeException>(() => TrioTechniques.Timing((TrioTechnique)(-1)));
        }

        [Fact]
        public void OnlyConnectedFinishingBlowsHoldThePose()
        {
            Assert.Equal((.065f, -8f), TrioTechniques.ImpactFraming(TrioTechnique.ThousandThunders, true));
            Assert.Equal((.085f, 9f), TrioTechniques.ImpactFraming(TrioTechnique.SickPunch, true));
            Assert.Equal((.055f, 5f), TrioTechniques.ImpactFraming(TrioTechnique.Suplex, true));
            Assert.Equal((0f, 0f), TrioTechniques.ImpactFraming(TrioTechnique.SickPunch, false));
            Assert.Equal((0f, 0f), TrioTechniques.ImpactFraming(TrioTechnique.Raijin, true));
            Assert.Equal((0f, 0f), TrioTechniques.ImpactFraming((TrioTechnique)(-1), true));
        }

        [Fact]
        public void DifficultyIsSingleAndUsesTheApprovedValues()
        {
            Assert.Equal(0.11f, DifficultyTuning.PerfectParryWindowSeconds);
            Assert.Equal(1, DifficultyTuning.BaseFlaskCharges);
            Assert.Equal(0.35f, DifficultyTuning.FlaskHealFraction);
            Assert.Equal(0.20f, DifficultyTuning.AllyDamageMultiplier);
            Assert.Equal(1.60f, DifficultyTuning.BossHpMultiplierVsTrio);
            Assert.False(DifficultyTuning.ShowAttackTells);
            Assert.Equal(160f, PartyCombatController.BossHealth(100f));
        }

        [Theory]
        [InlineData(0.109f, HitResult.PerfectParry, 30)]
        [InlineData(0.11f, HitResult.PerfectParry, 30)]
        [InlineData(0.111f, HitResult.Blocked, 22)]
        public void PerfectParryStopsAtPointElevenSeconds(float elapsed, HitResult expected, float guard)
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(elapsed);

            Assert.Equal(expected, fighter.ReceiveHit(20, 8));
            Assert.Equal(100, fighter.Health);
            Assert.Equal(guard, fighter.Guard);
            Assert.Equal(expected == HitResult.PerfectParry ? CombatState.PerfectParry : CombatState.Guard, fighter.State);
        }

        [Fact]
        public void GuardBreakAndUnparryableHitsDoDamage()
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartGuard());
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(20, 1, parryable: false));
            fighter.FinishAction();
            Assert.True(fighter.TryStartGuard());
            fighter.Tick(0.2f);
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, 30));
            Assert.Equal(70, fighter.Health);
            Assert.Equal(0, fighter.Guard);
            Assert.Equal(CombatState.Hitstun, fighter.State);
            Assert.False(fighter.TryStartGuard());
        }

        [Fact]
        public void MovementAndActionsCannotBypassGuardOrHitstun()
        {
            var fighter = Fighter();
            fighter.SetMoving(true);
            Assert.Equal(CombatState.Move, fighter.State);
            Assert.True(fighter.TryStartGuard());
            Assert.False(fighter.TryStartAction(CombatState.Skill));
            fighter.ReleaseGuard();
            Assert.True(fighter.TryStartAction(CombatState.GroundCombo));
            Assert.True(fighter.TryStartAction(CombatState.Dash));
            fighter.ReceiveHit(1, 0);
            Assert.False(fighter.TryStartAction(CombatState.Ultimate));
            fighter.FinishAction();
            Assert.Equal(CombatState.Move, fighter.State);
            fighter.SetMoving(false);
            Assert.Equal(CombatState.Idle, fighter.State);
            Assert.False(fighter.TryStartAction(CombatState.Dead));
        }

        [Fact]
        public void RiseOnceIsAvailableOnlyAfterFallingAndResetsForANewFight()
        {
            var fighter = Fighter();
            Assert.False(fighter.TryRise());
            Assert.Equal(HitResult.Knockdown, fighter.ReceiveHit(100, 0));
            Assert.Equal(CombatState.Knockdown, fighter.State);
            Assert.False(fighter.TryStartAction(CombatState.Dodge));
            Assert.True(fighter.TryRise());
            Assert.Equal(CombatState.RiseOnce, fighter.State);
            Assert.Equal(30, fighter.Health, 4);
            Assert.Equal(HitResult.Ignored, fighter.ReceiveHit(20, 0));
            fighter.FinishAction();
            Assert.Equal(HitResult.Knockdown, fighter.ReceiveHit(30.01f, 0));
            Assert.Equal(CombatState.Dead, fighter.State);
            Assert.False(fighter.TryRise());
            fighter.StartFight();
            Assert.False(fighter.HasRisen);
            fighter.ReceiveHit(100, 0);
            Assert.True(fighter.TryRise());
        }

        [Fact]
        public void FlaskHealsOnlyAfterDrinkingAndSpendsOneCharge()
        {
            var fighter = Fighter();
            Assert.False(fighter.TryDrinkFlask());
            Hurt(fighter, 50);
            Assert.True(fighter.TryDrinkFlask());
            Assert.Equal(0, fighter.FlaskCharges);
            Assert.False(fighter.TryStartAction(CombatState.Skill));
            fighter.Tick(0.1f);
            Assert.Equal(50, fighter.Health);
            fighter.Tick(DifficultyTuning.FlaskDrinkSeconds);
            Assert.False(fighter.IsDrinking);
            Assert.Equal(85, fighter.Health);
            Assert.False(fighter.TryDrinkFlask());
        }

        [Fact]
        public void FlaskHealingIsCappedAndAnInterruptionStillConsumesTheDose()
        {
            var fighter = new CombatStateMachine(100, 30, extraFlaskCharges: 1);
            Hurt(fighter, 20);
            Assert.True(fighter.TryDrinkFlask());
            fighter.Tick(DifficultyTuning.FlaskDrinkSeconds);
            Assert.Equal(100, fighter.Health);

            Hurt(fighter, 20);
            Assert.True(fighter.TryDrinkFlask());
            Assert.Equal(HitResult.Hit, fighter.ReceiveHit(10, 0));
            fighter.Tick(10);
            Assert.False(fighter.IsDrinking);
            Assert.Equal(70, fighter.Health);
            Assert.Equal(0, fighter.FlaskCharges);
        }

        [Theory]
        [InlineData(0, ComboStrike.Heavy)]
        [InlineData(1, ComboStrike.GuardBreak)]
        [InlineData(2, ComboStrike.Launcher)]
        [InlineData(3, ComboStrike.Knockback)]
        [InlineData(4, ComboStrike.Finisher)]
        public void GroundLightChainsChooseTheCorrectHeavyFinisher(int lights, ComboStrike expected)
        {
            var combo = new ComboSystem();
            for (var i = 0; i < lights; i++) Assert.Equal(ComboStrike.Light, combo.Attack(ComboInput.Light));
            if (lights == 4) Assert.Equal(ComboStrike.None, combo.Attack(ComboInput.Light));
            Assert.Equal(expected, combo.Attack(ComboInput.Heavy));
            if (expected != ComboStrike.Launcher) Assert.Equal(ComboStrike.None, combo.Attack(ComboInput.Heavy));
        }

        [Fact]
        public void LauncherOpensTheAirChainAndDashCancelsIt()
        {
            var combo = new ComboSystem();
            Assert.False(combo.TryDashCancel());
            combo.Attack(ComboInput.Light);
            combo.Attack(ComboInput.Light);
            Assert.Equal(ComboStrike.Launcher, combo.Attack(ComboInput.Heavy));
            Assert.Equal(ComboStrike.AirLight, combo.Attack(ComboInput.Light));
            Assert.Equal(ComboStrike.AirSlam, combo.Attack(ComboInput.Heavy, airborne: true));
            Assert.True(combo.TryDashCancel());
            Assert.Equal(0, combo.LightCount);
            Assert.False(combo.TryDashCancel());
            Assert.Equal(ComboStrike.Light, combo.Attack(ComboInput.Light));
        }

        [Fact]
        public void FourthAirLightEndsTheChainWithASlam()
        {
            var combo = new ComboSystem();
            for (var hit = 0; hit < 3; hit++)
                Assert.Equal(ComboStrike.AirLight, combo.Attack(ComboInput.Light, airborne: true));
            Assert.Equal(ComboStrike.AirSlam, combo.Attack(ComboInput.Light, airborne: true));
            Assert.Equal(ComboStrike.None, combo.Attack(ComboInput.Light, airborne: true));
        }

        [Fact]
        public void EnergySpendAndUltimateTriggerRequireResources()
        {
            var combo = new ComboSystem(maxEnergy: 50, maxGauge: 80);
            Assert.False(combo.TrySpendEnergy(25));
            combo.GainEnergy(60);
            Assert.True(combo.TrySpendEnergy(25));
            Assert.Equal(25, combo.Energy);
            combo.GainGauge(79);
            Assert.False(combo.TryUltimate());
            Assert.Equal(79, combo.Gauge);
            combo.GainGauge(5);
            Assert.True(combo.TryUltimate());
            Assert.Equal(0, combo.Gauge);
            Assert.False(combo.TryUltimate());
            Assert.Throws<ArgumentOutOfRangeException>(() => combo.TrySpendEnergy(-1));
        }

        [Theory]
        [InlineData(CombatState.GroundCombo)]
        [InlineData(CombatState.AirCombo)]
        public void UltimateCanReplaceAnActiveCombo(CombatState state)
        {
            var fighter = Fighter();
            Assert.True(fighter.TryStartAction(state));
            Assert.True(fighter.TryStartAction(CombatState.Ultimate));
            Assert.Equal(CombatState.Ultimate, fighter.State);
            Assert.False(fighter.CanStartAction(CombatState.Ultimate));
        }

        [Fact]
        public void TrioPreservesIndividualResourcesAndEnforcesSwapCooldown()
        {
            var party = Trio();
            var first = party.ActiveHero;
            Assert.True(first.Combat.TryStartGuard());
            first.Combat.Tick(0.2f);
            first.Combat.ReceiveHit(25, 5);
            first.Combat.ReleaseGuard();
            Hurt(first.Combat, 15);
            first.Combo.GainEnergy(30);

            Assert.True(party.TrySwap(1));
            Assert.Equal("thomas", party.ActiveHero.Id);
            Assert.Equal(100, party.ActiveHero.Combat.Health);
            Assert.Equal(30, party.ActiveHero.Combat.Guard);
            Assert.Equal(0, party.ActiveHero.Combo.Energy);
            Assert.False(party.TrySwap(2));
            party.Tick(DifficultyTuning.HeroSwapCooldownSeconds);
            Assert.True(party.TrySwap(0));
            Assert.Equal(85, party.ActiveHero.Combat.Health);
            Assert.Equal(25, party.ActiveHero.Combat.Guard);
            Assert.Equal(30, party.ActiveHero.Combo.Energy);
        }

        [Fact]
        public void OnlyOneLivingAllyCanAssistWithoutChangingTheActiveHero()
        {
            var party = Trio();
            Assert.False(party.TryCallAssist(0));
            Assert.False(party.TryCallAssist(9));
            Assert.False(party.TryResolveAssist(50, out _));
            Assert.True(party.TryCallAssist(1));
            Assert.False(party.TryCallAssist(2));
            Assert.False(party.TrySwap(1));
            Assert.True(party.TryResolveAssist(50, out var damage));
            Assert.Equal(10, damage);
            Assert.Equal(0, party.ActiveIndex);
            Assert.Null(party.AssistingHero);

            party.Heroes[1].Combat.ReceiveHit(100, 0);
            Assert.False(party.TryCallAssist(1));
            Assert.True(party.TryCallAssist(2));
        }

        [Fact]
        public void KnockedDownLeaderCanHandOffEvenDuringTheCooldown()
        {
            var party = Trio();
            Assert.True(party.TrySwap(1));
            party.ActiveHero.Combat.ReceiveHit(100, 0);
            Assert.True(party.TrySwap(0));
            Assert.False(party.TrySwap(1));
        }

        [Fact]
        public void RisingHeroCannotBeSwappedDuringTheRise()
        {
            var party = Trio();
            party.ActiveHero.Combat.ReceiveHit(100, 0);
            Assert.True(party.ActiveHero.Combat.TryRise());
            Assert.False(party.TrySwap(1));
            party.ActiveHero.Combat.FinishAction();
            Assert.True(party.TrySwap(1));
        }

        private static CombatStateMachine Fighter() => new CombatStateMachine(100, 30);

        private static PartyCombatController Trio() => new PartyCombatController(
            new PartyHero("shinkai", Fighter(), new ComboSystem()),
            new PartyHero("thomas", Fighter(), new ComboSystem()),
            new PartyHero("mikhail", Fighter(), new ComboSystem()));

        private static void Hurt(CombatStateMachine fighter, float amount)
        {
            fighter.ReceiveHit(amount, 0);
            fighter.FinishAction();
        }
    }
}
