using System.Linq;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    public sealed class BossAiAgent : MonoBehaviour
    {
        private FighterController boss;
        private PartyArenaController party;
        private ArenaCameraRig cameraRig;
        private BossAiController brain;
        private float wait;
        private bool followUp;
        private bool canCancelOpening;
        private float transition;

        public void Bind(FighterController actor, PartyArenaController arena, ArenaCameraRig camera, int phaseCount)
        {
            Stop();
            boss = actor;
            party = arena;
            cameraRig = camera;
            brain = new BossAiController(BossAiController.ForPhaseCount(phaseCount));
            brain.PhaseChanged += OnPhaseChanged;
            boss.ActualHitTaken += brain.RecordHitTaken;
            boss.ActualHitLanded += brain.RecordHitLanded;
            wait = .65f;
            transition = 0;
            followUp = canCancelOpening = false;
        }

        public void Tick(float seconds)
        {
            if (brain == null || !boss.Combat.IsStanding) return;
            var health = boss.Combat.Health / boss.Combat.MaxHealth;
            brain.UpdateHealth(health);
            if (transition > 0)
            {
                transition -= seconds;
                boss.SetMove(Vector2.zero);
                return;
            }
            if (!boss.CanUseWeapon)
            {
                boss.SetMove(Vector2.zero);
                return;
            }
            if (brain.BurstReady) boss.InterruptForBurst();
            if (canCancelOpening && boss.CanCancelOpening && boss.Opponent != null &&
                brain.TryFeintOpening(Snapshot(boss.Opponent)))
            {
                boss.CancelOpening();
                canCancelOpening = followUp = false;
                wait = .13f;
                return;
            }
            if (!boss.Combat.IsFree) return;
            wait -= seconds;
            if (wait > 0 && !brain.BurstReady && !party.Fighters.Any(hero => hero.Combat.IsDrinking)) return;
            canCancelOpening = false;
            var options = party.Fighters.Select(Snapshot);
            var decision = brain.Decide(health, options, followUp);
            var target = party.Fighters.FirstOrDefault(hero => hero.Loadout.Kit.Id == decision.TargetId);
            if (target == null)
            {
                boss.SetMove(Vector2.zero);
                followUp = false;
                return;
            }
            boss.Configure(target, null, false);
            var direction = target.transform.position - boss.transform.position;
            var plane = new Vector2(direction.x, direction.z);
            if (decision.Action == BossActionType.Approach ||
                (decision.Action == BossActionType.PunishFlask && plane.magnitude > 3.5f))
            {
                boss.SetMove(plane.normalized);
                return;
            }

            boss.SetMove(Vector2.zero);
            var duration = decision.AttackDurationSeconds;
            var power = decision.DamageMultiplier;
            switch (decision.Action)
            {
                case BossActionType.Feint:
                    boss.TryFeint(duration);
                    wait = decision.PauseSeconds * .2f;
                    break;
                case BossActionType.Burst:
                    boss.TryBossStrike(21 * power, duration, DifficultyTuning.BossBurstRadius, false, false, party.Fighters);
                    followUp = false;
                    wait = decision.PauseSeconds;
                    break;
                case BossActionType.PunishFlask:
                    boss.TryBossStrike(16 * power, duration, 3.6f, true, false);
                    followUp = false;
                    wait = decision.PauseSeconds;
                    break;
                case BossActionType.PhaseSkill:
                    if (decision.SkillId == "phase-grab" && target == party.Active &&
                        target.TryStartContest(boss, false, power))
                    {
                        wait = decision.PauseSeconds;
                        break;
                    }
                    bool smash = decision.SkillId == "phase-smash";
                    boss.TryBossStrike((smash ? 21 : 17) * power, duration, smash ? 3.8f : 4.5f, true, smash);
                    wait = decision.PauseSeconds;
                    break;
                case BossActionType.SwitchTarget:
                case BossActionType.ComboAttack:
                    if (boss.TryBossStrike((followUp ? 15 : 10) * power, duration, followUp ? 4 : 2.75f, true, false))
                        canCancelOpening = decision.CanFeintOpening;
                    wait = followUp ? decision.PauseSeconds : .065f;
                    followUp = !followUp;
                    break;
            }
        }

        private BossTargetSnapshot Snapshot(FighterController hero)
        {
            var combat = hero.Combat;
            return new BossTargetSnapshot(hero.Loadout.Kit.Id, combat.Health / combat.MaxHealth,
                combat.IsDrinking, combat.IsStanding, Vector3.Distance(hero.transform.position, boss.transform.position),
                combat.State == CombatState.Guard, combat.State == CombatState.PerfectParry ||
                combat.State == CombatState.Guard && combat.GuardAgeSeconds <= DifficultyTuning.PerfectParryWindowSeconds,
                combat.GuardAgeSeconds);
        }

        public void Stop()
        {
            if (brain == null) return;
            brain.PhaseChanged -= OnPhaseChanged;
            if (boss != null)
            {
                boss.ActualHitTaken -= brain.RecordHitTaken;
                boss.ActualHitLanded -= brain.RecordHitLanded;
            }
            brain = null;
        }

        private void OnDisable() => Stop();

        private void OnPhaseChanged(int phase)
        {
            transition = .38f;
            followUp = false;
            cameraRig.DarkenForPhase(transition);
        }
    }
}
