using System;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    [DisallowMultipleComponent]
    public sealed class PartyArenaController : MonoBehaviour
    {
        private PartyCombatController party;
        private FighterController[] fighters;
        private FighterController opponent;
        private ArenaCameraRig cameraRig;
        private int assistIndex = -1;
        private float assistRemaining;
        private float focusHeight;

        public FighterController Active => fighters[party.ActiveIndex];
        public FighterController[] Fighters => fighters;

        public void Bind(PartyCombatController controller, FighterController[] trio, FighterController boss,
            ArenaCameraRig view, float actorFocusHeight = 1.1f)
        {
            if (controller == null) throw new ArgumentNullException(nameof(controller));
            if (trio == null || trio.Length != controller.Heroes.Count)
                throw new ArgumentException("The arena must bind the whole trio.", nameof(trio));
            party = controller;
            fighters = trio;
            opponent = boss;
            cameraRig = view;
            focusHeight = actorFocusHeight;
            assistIndex = -1;
            RefreshFormation();
        }

        public void Tick(float seconds)
        {
            foreach (var fighter in fighters) fighter.TickLoadout(seconds);
            if (assistIndex >= 0)
            {
                var assist = fighters[assistIndex];
                if (party.AssistingHero == null || !assist.Combat.IsStanding || !Active.Combat.IsStanding ||
                    !opponent.Combat.IsStanding || (assistRemaining -= seconds) <= 0)
                    StopAssistance();
                else
                {
                    var delta = Planar(opponent.transform.position - assist.transform.position);
                    if (delta.magnitude <= 3.1f &&
                        Mathf.Abs(opponent.transform.position.y - assist.transform.position.y) <= 1.5f &&
                        assist.Combat.IsFree)
                    {
                        if (party.TryResolveAssist(35, out var damage))
                        {
                            assist.AssistStrike(opponent, damage, AssistElement(assist));
                            assistIndex = -1;
                            assist.SetMove(Vector2.zero);
                        }
                    }
                    else assist.SetMove(delta.normalized);
                }
            }

            for (int i = 0; i < fighters.Length; i++)
            {
                if (i == party.ActiveIndex || i == assistIndex) continue;
                var fighter = fighters[i];
                var position = ReservePosition(i);
                var move = Planar(position - fighter.transform.position);
                fighter.SetMove(move.magnitude > .75f ? move.normalized : Vector2.zero);
            }
        }

        public bool TrySwap(int index)
        {
            var old = Active;
            if (!party.TrySwap(index)) return false;
            ApplySwap(old);
            return true;
        }

        public bool TryQuickSwapIntoSkill(int index, string id)
        {
            var old = Active;
            if (!TryGetFighter(index, out var next) || !next.CanUseWeapon ||
                !party.TryQuickSwapIntoSkill(index, next.Loadout, id, out var skill)) return false;
            ApplySwap(old);
            next.ExecuteSkill(skill);
            return true;
        }

        public bool TryQuickSwapIntoUltimate(int index, string id)
        {
            var old = Active;
            if (!TryGetFighter(index, out var next) ||
                !party.TryQuickSwapIntoUltimate(index, next.Loadout, id, out var ultimate)) return false;
            ApplySwap(old);
            next.ExecuteUltimate(ultimate);
            return true;
        }

        public bool TryCallAssist(int index)
        {
            if (!party.TryCallAssist(index)) return false;
            assistIndex = index;
            assistRemaining = 2.5f;
            return true;
        }

        public bool TryTriggerTrioCataclysm()
        {
            if (!party.TryTriggerTrioCataclysm(Active.Loadout, out var ultimate)) return false;
            Active.ExecuteUltimate(ultimate);
            return true;
        }

        public void Stop()
        {
            StopAssistance();
            foreach (var fighter in fighters)
            {
                fighter.ExitArenaSlot();
                fighter.enabled = false;
            }
        }

        private void ApplySwap(FighterController old)
        {
            var next = Active;
            old.ExitArenaSlot();
            var oldPosition = old.transform.position;
            var oldFacing = old.transform.rotation;
            if (old.Combat.IsStanding) old.PlaceAt(next.transform.position);
            next.PlaceAt(oldPosition);
            next.transform.rotation = oldFacing;
            next.SetMove(Vector2.zero);
            RefreshFormation();
        }

        private void RefreshFormation()
        {
            for (int i = 0; i < fighters.Length; i++)
            {
                var fighter = fighters[i];
                bool active = i == party.ActiveIndex;
                fighter.Combat.SetAllyGuard(!active);
                fighter.Configure(opponent, active ? cameraRig.transform : null, false);
            }
            if (!opponent.HasPendingAttack) opponent.Configure(Active, null, false);
            cameraRig.SetTargets(Active, opponent.transform, focusHeight);
        }

        private void StopAssistance()
        {
            if (assistIndex >= 0) fighters[assistIndex].SetMove(Vector2.zero);
            assistIndex = -1;
            party.CancelAssist();
        }

        private bool TryGetFighter(int index, out FighterController fighter)
        {
            fighter = index >= 0 && index < fighters.Length ? fighters[index] : null;
            return fighter != null;
        }

        private Vector3 ReservePosition(int index)
        {
            var forward = opponent.transform.position - Active.transform.position;
            forward.y = 0;
            forward = forward.sqrMagnitude > .01f ? forward.normalized : Active.transform.forward;
            float side = (index - party.ActiveIndex + fighters.Length) % fighters.Length == 1 ? 1 : -1;
            return Active.transform.position - forward * 3f + Vector3.Cross(Vector3.up, forward) * (side * 4.5f);
        }

        private static Vector2 Planar(Vector3 direction) => new Vector2(direction.x, direction.z);

        private static ElementType AssistElement(FighterController actor) => actor.Loadout?.ActiveTransformation?.Element ??
            (actor.Loadout?.Kit.Id switch
            {
                "shinkai" => ElementType.Thunder, "thomas" => ElementType.Fire,
                "mikhail" => ElementType.Wind, "kaiser" => ElementType.Fire,
                _ => ElementType.None
            });
    }
}
