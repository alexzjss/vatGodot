using System;
using System.Collections.Generic;

namespace VAT.Core.Combat
{
    public sealed class PartyHero
    {
        public PartyHero(string id, CombatStateMachine combat, ComboSystem combo)
        {
            if (string.IsNullOrWhiteSpace(id)) throw new ArgumentException("Hero ID is required.", nameof(id));
            Id = id;
            Combat = combat ?? throw new ArgumentNullException(nameof(combat));
            Combo = combo ?? throw new ArgumentNullException(nameof(combo));
        }

        public string Id { get; }
        public CombatStateMachine Combat { get; }
        public ComboSystem Combo { get; }
    }

    public sealed class PartyCombatController
    {
        public PartyCombatController(PartyHero first, PartyHero second, PartyHero third)
        {
            var heroes = new[] { first, second, third };
            var ids = new HashSet<string>(StringComparer.Ordinal);
            var combat = new HashSet<CombatStateMachine>();
            var combos = new HashSet<ComboSystem>();
            foreach (var hero in heroes)
            {
                if (hero == null || !ids.Add(hero.Id) || !combat.Add(hero.Combat) || !combos.Add(hero.Combo))
                    throw new ArgumentException("The trio needs three distinct heroes with independent resources.");
            }
            Heroes = Array.AsReadOnly(heroes);
        }

        public IReadOnlyList<PartyHero> Heroes { get; }
        public int ActiveIndex { get; private set; }
        public PartyHero ActiveHero => Heroes[ActiveIndex];
        public PartyHero AssistingHero { get; private set; }
        public float SwapCooldownRemaining { get; private set; }

        public static float BossHealth(float baseHealth)
        {
            DifficultyTuning.CheckAmount(baseHealth, nameof(baseHealth), true);
            return DifficultyTuning.BossHp(baseHealth, 3);
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            SwapCooldownRemaining = Math.Max(0, SwapCooldownRemaining - seconds);
            foreach (var hero in Heroes) hero.Combat.Tick(seconds);
            if (AssistingHero != null && !AssistingHero.Combat.IsStanding) AssistingHero = null;
        }

        public bool TrySwap(int index)
        {
            if (!CanSend(index) || Heroes[index] == AssistingHero) return false;
            var active = ActiveHero.Combat;
            if (active.State == CombatState.RiseOnce) return false;
            if (active.IsStanding && (SwapCooldownRemaining > 0 || active.IsDrinking ||
                active.State == CombatState.Hitstun || active.State == CombatState.Ultimate)) return false;
            ActiveIndex = index;
            SwapCooldownRemaining = DifficultyTuning.HeroSwapCooldownSeconds;
            return true;
        }

        public bool TryCallAssist(int index)
        {
            if (AssistingHero != null || !ActiveHero.Combat.IsStanding || !CanSend(index) ||
                !Heroes[index].Combat.IsFree) return false;
            AssistingHero = Heroes[index];
            return true;
        }

        public bool TryResolveAssist(float baseDamage, out float damage)
        {
            DifficultyTuning.CheckAmount(baseDamage, nameof(baseDamage));
            damage = 0;
            if (AssistingHero == null) return false;
            var hero = AssistingHero;
            AssistingHero = null;
            if (!hero.Combat.IsStanding) return false;
            damage = baseDamage * DifficultyTuning.AllyDamageMultiplier;
            return true;
        }

        private bool CanSend(int index) => index >= 0 && index < Heroes.Count &&
            index != ActiveIndex && Heroes[index].Combat.IsStanding;
    }
}
