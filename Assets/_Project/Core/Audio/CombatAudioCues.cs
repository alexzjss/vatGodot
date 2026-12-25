using System;
using System.Collections.Generic;
using VAT.Core.Combat;

namespace VAT.Core.Audio
{
    public struct FighterSnapshot
    {
        public CombatState State;
        public float HealthFraction;
        public bool Drinking;
        public bool HasRisen;
    }

    /// <summary>Traduz o que acontece no combate em IDs de cue do catálogo.</summary>
    public static class CombatAudioCues
    {
        public const float HeavyDamage = 15;

        public static string Skill(string fighterId)
        {
            switch (fighterId?.ToLowerInvariant())
            {
                case "shinkai": return "skill.lightning";
                case "thomas": return "skill.fire";
                case "mikhail": return "skill.wind";
                default: return "skill.generic";
            }
        }

        public static void Strike(ComboStrike strike, bool bladed, ICollection<string> cues)
        {
            if (strike == ComboStrike.None) return;
            bool heavy = strike != ComboStrike.Light && strike != ComboStrike.AirLight;
            cues.Add(heavy ? "combat.swing.heavy" : "combat.swing.light");
            if (bladed) cues.Add("combat.swing.blade");
        }

        public static void Hit(HitResult result, float damage, bool guardBroken, bool bladed, ICollection<string> cues)
        {
            switch (result)
            {
                case HitResult.PerfectParry:
                    cues.Add("combat.guard.parry");
                    return;
                case HitResult.Blocked:
                    cues.Add("combat.guard.block");
                    return;
                case HitResult.Hit:
                case HitResult.Knockdown:
                    if (guardBroken) cues.Add("combat.guard.break");
                    cues.Add(bladed ? "combat.hit.blade" : "combat.hit.blunt");
                    if (result == HitResult.Knockdown) cues.Add("combat.knockdown");
                    else if (damage >= HeavyDamage) cues.Add("combat.hit.heavy");
                    return;
            }
        }
    }

    /// <summary>Observa um lutador quadro a quadro: mudanças de estado, frasco e coração quando a vida está baixa.</summary>
    public sealed class FighterAudioObserver
    {
        public const float LowHealthFraction = 0.3f;
        public const float HeartbeatSeconds = 1.1f;

        private readonly string fighterId;
        private FighterSnapshot last = new FighterSnapshot { State = CombatState.Idle, HealthFraction = 1 };
        private float heartbeat;

        public FighterAudioObserver(string fighterId) => this.fighterId = fighterId;

        public void Reset(FighterSnapshot snapshot)
        {
            last = snapshot;
            heartbeat = 0;
        }

        public void Observe(FighterSnapshot now, float seconds, bool playerControlled, ICollection<string> cues)
        {
            if (cues == null) throw new ArgumentNullException(nameof(cues));
            if (now.State != last.State)
            {
                switch (now.State)
                {
                    case CombatState.Dash:
                    case CombatState.Dodge:
                        cues.Add("combat.dash");
                        cues.Add("foley.cloth");
                        break;
                    case CombatState.Guard:
                        cues.Add("foley.cloth");
                        break;
                    case CombatState.Skill:
                        cues.Add(CombatAudioCues.Skill(fighterId));
                        break;
                    case CombatState.Ultimate:
                        cues.Add("ultimate.cast");
                        break;
                    case CombatState.Dead:
                        cues.Add("combat.death");
                        break;
                }
            }
            // no banco o herói levanta e sai de RiseOnce antes de voltar à cena
            if (now.HasRisen && !last.HasRisen) cues.Add("combat.rise");
            if (now.Drinking && !last.Drinking) cues.Add("combat.flask");

            if (playerControlled && now.HealthFraction > 0 && now.HealthFraction < LowHealthFraction)
            {
                heartbeat -= seconds;
                if (heartbeat <= 0)
                {
                    cues.Add("foley.heartbeat");
                    heartbeat = HeartbeatSeconds;
                }
            }
            else heartbeat = 0;
            last = now;
        }
    }

    /// <summary>Um passo a cada passada percorrida; saltos de posição (troca de herói, viagem) não contam.</summary>
    public sealed class FootstepTracker
    {
        public const float WalkStride = 1.3f;
        public const float RunStride = 2.1f;
        public const float TeleportDistance = 2f;
        private float travelled;

        public bool Move(float distance, float seconds, bool grounded)
        {
            if (!grounded || seconds <= 0 || distance <= 0.001f || distance > TeleportDistance)
            {
                travelled = 0;
                return false;
            }
            float stride = distance / seconds > 7 ? RunStride : WalkStride;
            travelled += distance;
            if (travelled < stride) return false;
            travelled -= stride;
            return true;
        }
    }
}
