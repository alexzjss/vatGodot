using System;
using System.Collections.Generic;
using VAT.Core.Combat;
using Xunit;

namespace VAT.Core.Tests
{
    public sealed class BossAiTests
    {
        [Fact]
        public void PhasesChangeAtThresholdsAndDoNotRevert()
        {
            var brain = new BossAiController();
            var changes = new List<int>();
            brain.PhaseChanged += changes.Add;
            brain.UpdateHealth(.66f);
            Assert.Equal(0, brain.PhaseIndex);
            brain.UpdateHealth(.65f);
            Assert.Equal(1, brain.PhaseIndex);
            brain.UpdateHealth(.30f);
            Assert.Equal(2, brain.PhaseIndex);
            brain.UpdateHealth(.9f);
            Assert.Equal(new[] { 1, 2 }, changes);
            Assert.Equal(1.3f, brain.CurrentPhase.DamageMultiplier, 4);
            var single = new BossAiController(BossAiController.ForPhaseCount(1));
            single.UpdateHealth(.1f);
            Assert.Equal(0, single.PhaseIndex);
            Assert.Throws<ArgumentOutOfRangeException>(() => BossAiController.ForPhaseCount(0));
        }

        [Fact]
        public void PunishesFlasksBeforeLowHealthThenSwitchesDuringCombo()
        {
            var brain = new BossAiController();
            var targets = new[] { Target("fallen", 0, standing: false), Target("weak", .15f),
                Target("fresh", .9f), Target("drinking", .7f, drinking: true) };
            var punish = brain.Decide(1, targets);
            Assert.Equal(BossActionType.PunishFlask, punish.Action);
            Assert.Equal("drinking", punish.TargetId);
            targets[3] = Target("drinking", .7f);
            var attack = brain.Decide(1, targets);
            Assert.Equal(BossActionType.ComboAttack, attack.Action);
            Assert.Equal("weak", attack.TargetId);
            var followup = brain.Decide(1, targets, comboInProgress: true);
            Assert.Equal(BossActionType.SwitchTarget, followup.Action);
            Assert.Equal("drinking", followup.TargetId);
            Assert.Equal("drinking", brain.Decide(1, targets, comboInProgress: true).TargetId);
        }

        [Theory]
        [InlineData(true, .08f)]
        [InlineData(false, .5f)]
        public void FeintsAgainstPrematureParryOrSustainedGuardButDoesNotLoop(bool parry, float guardAge)
        {
            var brain = new BossAiController();
            var targets = new[] { new BossTargetSnapshot("hero", 1, false, true, 2, true, parry, guardAge) };
            Assert.Equal(BossActionType.Feint, brain.Decide(1, targets).Action);
            var next = brain.Decide(1, targets);
            Assert.Equal(BossActionType.ComboAttack, next.Action);
            Assert.False(next.CanFeintOpening);
        }

        [Fact]
        public void ACommittedOpeningCanBeFeintedOnceButThePunishCannotBeCanceled()
        {
            var brain = new BossAiController();
            Assert.True(brain.Decide(1, new[] { Target("hero", 1) }).CanFeintOpening);
            var parry = new BossTargetSnapshot("hero", 1, false, true, 2, true, true);
            Assert.True(brain.TryFeintOpening(parry));
            Assert.False(brain.TryFeintOpening(parry));
            var retaliate = brain.Decide(1, new[] { parry });
            Assert.Equal(BossActionType.ComboAttack, retaliate.Action);
            Assert.False(retaliate.CanFeintOpening);
        }

        [Fact]
        public void BurstNeedsFourConsecutiveHitsAndIsConsumedOnce()
        {
            var brain = new BossAiController();
            var targets = new[] { Target("hero", 1) };
            for (int i = 0; i < 3; i++) brain.RecordHitTaken();
            Assert.Equal(BossActionType.ComboAttack, brain.Decide(1, targets).Action);
            brain.RecordHitLanded();
            brain.RecordHitTaken();
            Assert.False(brain.BurstReady);
            for (int i = 0; i < 3; i++) brain.RecordHitTaken();
            Assert.True(brain.BurstReady);
            Assert.Equal(BossActionType.Burst, brain.Decide(1, targets).Action);
            Assert.False(brain.BurstReady);
            Assert.Equal(BossActionType.ComboAttack, brain.Decide(1, targets).Action);
        }

        [Fact]
        public void BurstStaysReadyUntilAStandingHeroEntersItsRadius()
        {
            var brain = new BossAiController();
            for (int i = 0; i < DifficultyTuning.BossBurstAfterHits; i++) brain.RecordHitTaken();

            var targets = new[]
            {
                Target("fallen", 0, standing: false, distance: 1),
                Target("weak", .1f, distance: 10),
                Target("nearer", .8f, distance: DifficultyTuning.BossBurstRadius + .01f)
            };
            var approach = brain.Decide(1, targets);
            Assert.Equal(BossActionType.Approach, approach.Action);
            Assert.Equal("nearer", approach.TargetId);
            Assert.True(brain.BurstReady);

            targets[2] = Target("nearer", .8f, distance: DifficultyTuning.BossBurstRadius);
            var burst = brain.Decide(1, targets);
            Assert.Equal(BossActionType.Burst, burst.Action);
            Assert.Equal("nearer", burst.TargetId);
            Assert.False(brain.BurstReady);
        }

        [Fact]
        public void EveryActionHasNoAttackTellAndScaledPhaseTimingApplies()
        {
            var brain = new BossAiController();
            var nearby = new[] { Target("hero", 1), Target("ally", 1) };
            var actions = new List<BossDecision>
            {
                brain.Decide(1, Array.Empty<BossTargetSnapshot>()),
                brain.Decide(1, new[] { Target("hero", 1, distance: 5) }),
                brain.Decide(1, nearby, baseAttackDuration: 1.1f, basePause: 2),
                brain.Decide(1, nearby, comboInProgress: true),
                brain.Decide(1, new[] { Target("hero", 1, drinking: true) }),
                brain.Decide(1, new[] { new BossTargetSnapshot("hero", 1, false, true, 1, true, true) })
            };
            for (int i = 0; i < 4; i++) brain.RecordHitTaken();
            actions.Add(brain.Decide(1, nearby));
            brain.Decide(.65f, nearby);
            var phaseSkill = brain.Decide(.65f, nearby);
            actions.Add(phaseSkill);
            Assert.Equal("phase-lunge", phaseSkill.SkillId);
            Assert.Equal(1, actions[2].AttackDurationSeconds, 4);
            Assert.Equal(1.3f, actions[2].PauseSeconds, 4);
            Assert.True(phaseSkill.AttackDurationSeconds < .5f);
            Assert.All(actions, decision => Assert.False(decision.ShowsAttackTell));
            foreach (BossActionType action in Enum.GetValues(typeof(BossActionType)))
                Assert.Contains(actions, decision => decision.Action == action);
            Assert.Throws<ArgumentNullException>(() => brain.Decide(1, null));
        }

        private static BossTargetSnapshot Target(string id, float health, bool standing = true,
            bool drinking = false, float distance = 2) => new BossTargetSnapshot(id, health, drinking, standing, distance);
    }
}
