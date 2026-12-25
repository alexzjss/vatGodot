using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Audio;
using VAT.Core.Combat;
using VAT.Runtime.Combat;

namespace VAT.Runtime.Audio
{
    [DisallowMultipleComponent]
    [RequireComponent(typeof(FighterController))]
    public sealed class CombatSfxDriver : MonoBehaviour
    {
        [SerializeField] private string fighterId;
        [SerializeField] private bool bladed = true;
        [Tooltip("A arma de quem bate neste lutador corta.")]
        [SerializeField] private bool struckByBlade;
        [SerializeField] private bool playerControlled = true;

        private readonly List<string> cues = new List<string>();
        private FighterController fighter;
        private FighterAudioObserver observer;
        private CombatStateMachine observed;

        public void Configure(string id, bool usesBlade, bool hitByBlade, bool isPlayer)
        {
            fighterId = id;
            bladed = usesBlade;
            struckByBlade = hitByBlade;
            playerControlled = isPlayer;
        }

        private void Awake()
        {
            fighter = GetComponent<FighterController>();
            observer = new FighterAudioObserver(fighterId);
        }

        private void OnEnable()
        {
            fighter.StrikeStarted += OnStrike;
            fighter.HitReceived += OnHit;
            fighter.UltimateLanded += OnUltimateLanded;
        }

        private void OnDisable()
        {
            fighter.StrikeStarted -= OnStrike;
            fighter.HitReceived -= OnHit;
            fighter.UltimateLanded -= OnUltimateLanded;
        }

        private void LateUpdate()
        {
            var combat = fighter.Combat;
            if (combat == null) return;
            var snapshot = new FighterSnapshot
            {
                State = combat.State,
                HealthFraction = combat.Health / combat.MaxHealth,
                Drinking = combat.IsDrinking,
                HasRisen = combat.HasRisen
            };
            // luta nova: o estado inicial não faz som
            if (observed != combat)
            {
                observed = combat;
                observer.Reset(snapshot);
                return;
            }
            // a arena desliga o controlador ao terminar: o coração para junto
            observer.Observe(snapshot, Time.deltaTime, playerControlled && fighter.enabled, cues);
            Flush();
        }

        private void OnStrike(ComboStrike strike)
        {
            CombatAudioCues.Strike(strike, bladed, cues);
            Flush();
        }

        private void OnUltimateLanded()
        {
            cues.Add("ultimate.impact");
            Flush();
        }

        private void OnHit(HitResult result, float damage, bool guardBroken)
        {
            CombatAudioCues.Hit(result, damage, guardBroken, struckByBlade, cues);
            if (result == HitResult.PerfectParry && AudioManager.Instance != null)
                AudioManager.Instance.Ducker.Pulse(DuckReason.Parry, 0.35f);
            Flush();
        }

        private void Flush()
        {
            var audioManager = AudioManager.Instance;
            if (audioManager != null)
                foreach (var cue in cues)
                {
                    audioManager.Play(cue, transform.position);
                    if (cue != "ultimate.cast") continue;
                    audioManager.Ducker.Pulse(DuckReason.Ultimate, 2);
                }
            cues.Clear();
        }
    }
}
