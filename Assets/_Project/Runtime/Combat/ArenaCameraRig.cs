using UnityEngine;

namespace VAT.Runtime.Combat
{
    [RequireComponent(typeof(Camera))]
    public sealed class ArenaCameraRig : MonoBehaviour
    {
        [SerializeField] private FighterController fighter;
        [SerializeField] private Transform target;
        [SerializeField, Min(1)] private float distance = 6;
        [SerializeField, Min(0)] private float height = 3;
        [SerializeField, Min(1)] private float smoothing = 10;
        [SerializeField, Range(20, 100)] private float arenaFov = 58;
        [SerializeField, Range(20, 100)] private float ultimateFov = 37;
        [SerializeField, Range(0, 1)] private float arenaDarkening = .55f;

        private Camera view;
        private Vector3 axis = Vector3.forward;
        private bool framed;
        private float focusHeight = 0.45f;
        private float phaseDarkening;
        private float impactShake;
        private Light darkenedSun;
        private float sunIntensity;
        private Color ambientLight;
        private FighterController watchedOpponent;

        private void Awake() => view = GetComponent<Camera>();

        public void SetTargets(FighterController player, Transform lockTarget, float actorFocusHeight = 0.45f)
        {
            Unsubscribe();
            fighter = player;
            target = lockTarget;
            watchedOpponent = target == null ? null : target.GetComponent<FighterController>();
            if (fighter != null) fighter.Impact += OnImpact;
            if (watchedOpponent != null && watchedOpponent != fighter) watchedOpponent.Impact += OnImpact;
            focusHeight = actorFocusHeight;
            framed = false;
            if (fighter == null)
            {
                phaseDarkening = impactShake = 0;
                RestoreLighting();
            }
        }

        public void SkipUltimateCloseUp() => fighter?.SkipUltimateCloseUp();

        public void DarkenForPhase(float seconds) => phaseDarkening = Mathf.Max(phaseDarkening, seconds);

        private void OnImpact(FighterController targetFighter, VAT.Core.Combat.CombatFeedbackEvent feedback)
        {
            impactShake = Mathf.Max(impactShake, feedback.ImpactIntensity);
            if (feedback.Element != VAT.Core.Combat.ElementType.None || feedback.Reaction != VAT.Core.Combat.ElementalReaction.None)
                ReactionImpact.Emit(targetFighter.transform.position + Vector3.up * focusHeight, feedback);
        }

        private void Unsubscribe()
        {
            if (fighter != null) fighter.Impact -= OnImpact;
            if (watchedOpponent != null) watchedOpponent.Impact -= OnImpact;
        }

        private void OnDisable()
        {
            Unsubscribe();
            RestoreLighting();
        }

        private void UpdateLighting(bool dark)
        {
            if (!dark) { RestoreLighting(); return; }
            if (darkenedSun != null || RenderSettings.sun == null) return;
            darkenedSun = RenderSettings.sun;
            sunIntensity = darkenedSun.intensity;
            ambientLight = RenderSettings.ambientLight;
            darkenedSun.intensity *= 1 - arenaDarkening;
            RenderSettings.ambientLight *= 1 - arenaDarkening;
        }

        private void RestoreLighting()
        {
            if (darkenedSun == null) return;
            darkenedSun.intensity = sunIntensity;
            RenderSettings.ambientLight = ambientLight;
            darkenedSun = null;
        }

        private void LateUpdate()
        {
            if (fighter == null) return;
            var source = fighter.transform;
            var separation = target == null ? source.forward : target.position - source.position;
            var flat = Vector3.ProjectOnPlane(separation, Vector3.up);
            if (flat.sqrMagnitude > 0.001f) axis = flat.normalized;

            bool close = fighter.IsInUltimate && fighter.Loadout.ActiveUltimate.UsesCloseUp;
            UpdateLighting(fighter.IsInUltimate || phaseDarkening > 0);
            phaseDarkening = Mathf.Max(0, phaseDarkening - Time.unscaledDeltaTime);
            var chest = source.position + Vector3.up * focusHeight;
            var focus = close || target == null ? chest :
                Vector3.Lerp(chest, target.position + Vector3.up * (focusHeight + 0.10f), 0.4f);
            var right = Vector3.Cross(Vector3.up, axis);
            var position = close
                ? chest + axis * 2.2f + right * 1.2f + Vector3.up * 0.35f
                : focus - axis * (distance + Mathf.Min(flat.magnitude * 0.25f, 3f)) + right * 0.8f + Vector3.up * height;
            if (impactShake > 0)
            {
                position += (right * Mathf.Sin(Time.unscaledTime * 103) + Vector3.up * Mathf.Sin(Time.unscaledTime * 131)) *
                    (.12f * impactShake);
                impactShake = Mathf.MoveTowards(impactShake, 0, Time.unscaledDeltaTime * 5);
            }

            var blend = framed ? 1 - Mathf.Exp(-smoothing * Time.deltaTime) : 1;
            var point = Vector3.Lerp(transform.position, position, blend);
            var look = Quaternion.LookRotation(focus - point, Vector3.up);
            transform.SetPositionAndRotation(point, Quaternion.Slerp(transform.rotation, look, blend));
            view.fieldOfView = Mathf.Lerp(view.fieldOfView, close ? ultimateFov : arenaFov, blend);
            framed = true;
        }
    }
}
