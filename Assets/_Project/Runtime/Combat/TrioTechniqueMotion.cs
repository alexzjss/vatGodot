using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    public sealed class TrioTechniqueMotion : MonoBehaviour
    {
        [SerializeField] private TrioKit kit;
        [SerializeField] private Material material;
        [SerializeField] private Transform hips, chest, bladeBase, bladeTip, indexTip, knuckles, leftPalm, rightPalm;
        [SerializeField] private Transform leftSole, rightSole, rightHeel;
        [SerializeField] private Transform[] limbs;
        private Quaternion[] rest;
        private Quaternion hipsRest, chestRest;
        private readonly float[] ready = new float[12];
        private FighterController fighter, held;
        private TrioTechnique action;
        private float elapsed, indraUntil, raijinUntil, armorUntil, avoidUntil, absorbUntil, hazeUntil, poisonNext;
        private Vector3 haze, travel;
        private int stage, charge, sickness;
        private bool acting;
        private LineRenderer bladeAura, leftAura, rightAura, poisonPool;
        private bool captureFx;
        private float stepDistance;
        private bool crossed;

        public int SlotCount => TrioTechniques.Count(kit);
        internal float Duration => TrioTechniques.Timing(action).Duration;
        internal bool Acting => acting;
        internal float RunScale => Time.time < raijinUntil ? 1.35f : 1;
        internal bool Armored => Time.time < armorUntil;
        internal bool Avoiding => Time.time < avoidUntil;

        public void Configure(TrioKit character, Material fx, Transform bodyHips, Transform bodyChest,
            Transform[] chains, Transform guard, Transform tip, Transform finger, Transform fist,
            Transform palmL, Transform palmR, Transform soleL, Transform soleR, Transform heel)
        {
            kit = character;
            material = fx;
            hips = bodyHips;
            chest = bodyChest;
            limbs = chains;
            bladeBase = guard;
            bladeTip = tip;
            indexTip = finger;
            knuckles = fist;
            leftPalm = palmL;
            rightPalm = palmR;
            leftSole = soleL;
            rightSole = soleR;
            rightHeel = heel;
        }

        private void Awake()
        {
            fighter = GetComponent<FighterController>();
            hipsRest = hips.localRotation;
            chestRest = chest.localRotation;
            rest = System.Array.ConvertAll(limbs, bone => bone.localRotation);
        }

        internal bool TrySlot(int slot, Vector3 movement)
        {
            if (!TrioTechniques.TryPick(kit, slot, charge, out var next)) return false;
            var timing = TrioTechniques.Timing(next);
            if ((next != TrioTechnique.Discharge && Time.time < ready[(int)next]) ||
                !fighter.Combat.CanStartAction(CombatState.Skill) || !fighter.Combo.TrySpendEnergy(timing.Cost)) return false;
            ready[(int)next] = Time.time + timing.Cooldown;
            if (next == TrioTechnique.Discharge) ready[(int)TrioTechnique.Absorb] = ready[(int)next];
            StartAction(next, movement);
            return true;
        }

        internal float StartUltimate() => StartAction(TrioTechniques.Ultimate(kit), transform.forward);

        private float StartAction(TrioTechnique technique, Vector3 movement)
        {
            action = technique;
            elapsed = 0;
            stage = 0;
            crossed = false;
            stepDistance = 0;
            acting = true;
            travel = movement.sqrMagnitude > .01f ? movement.normalized : transform.forward;
            return TrioTechniques.Timing(action).Duration;
        }

        internal bool TryAbsorb()
        {
            if (!acting || action != TrioTechnique.Absorb || Time.time > absorbUntil || charge >= 3) return false;
            charge++;
            captureFx = true;
            return true;
        }

        internal void EmpowerHit(ref float damage)
        {
            if (Armored) damage *= 1.3f;
            if (Time.time >= indraUntil) return;
            damage *= 1.25f;
        }

        internal void IndraContact(FighterController target)
        {
            if (Time.time < indraUntil)
                Bolt(target.transform.position + Vector3.up * 6, target.transform.position + Vector3.up, .15f);
        }

        internal void ResetFight()
        {
            Cancel();
            System.Array.Clear(ready, 0, ready.Length);
            indraUntil = raijinUntil = armorUntil = hazeUntil = 0;
            charge = sickness = 0;
            if (bladeAura != null) bladeAura.enabled = false;
            if (leftAura != null) leftAura.enabled = rightAura.enabled = false;
            if (poisonPool != null) Destroy(poisonPool.gameObject);
        }

        internal void Cancel()
        {
            acting = captureFx = false;
            absorbUntil = avoidUntil = 0;
            if (held != null) held.ReleaseSkillHold();
            held = null;
            if (rest == null) return;
            RestorePose();
        }

        private void OnDisable() => Cancel();

        private void LateUpdate()
        {
            if (!fighter.enabled) return;
            if (captureFx)
            {
                captureFx = false;
                var clash = Vector3.Lerp(bladeBase.position, bladeTip.position, .45f);
                Bolt(clash, limbs[4].position, .13f);
            }
            if (kit == TrioKit.Shinkai && Time.time < indraUntil)
            {
                if (bladeAura == null) bladeAura = Line(3, .055f, 0);
                bladeAura.enabled = true;
                bladeAura.SetPositions(new[] { bladeBase.position, Vector3.Lerp(bladeBase.position, bladeTip.position, .52f), bladeTip.position });
            }
            else if (bladeAura != null) bladeAura.enabled = false;
            if (Armored)
            {
                if (leftAura == null)
                {
                    leftAura = Line(2, .035f, 0);
                    rightAura = Line(2, .035f, 0);
                }
                leftAura.enabled = rightAura.enabled = true;
                leftAura.SetPositions(new[] { Vector3.Lerp(limbs[1].position, leftPalm.position, .35f), leftPalm.position });
                rightAura.SetPositions(new[] { Vector3.Lerp(limbs[4].position, knuckles.position, .35f), knuckles.position });
            }
            else if (leftAura != null) leftAura.enabled = rightAura.enabled = false;
            var target = fighter.SkillOpponent;
            if (Time.time < hazeUntil && Time.time >= poisonNext && target != null &&
                Vector3.Distance(target.transform.position, haze) < 1.65f)
            {
                poisonNext = Time.time + .65f;
                target.ReceiveHit(4, 0);
            }
            if (!acting) return;
            var timing = TrioTechniques.Timing(action);
            elapsed = Mathf.Min(elapsed + Time.deltaTime, timing.Duration);
            Pose(timing.Duration, timing.Impact);
            bool finished = elapsed >= timing.Duration;
            if (action != TrioTechnique.ThousandThunders && stage == 0 && elapsed >= timing.Impact) Impact(target);
            if (action == TrioTechnique.Suplex && stage == 0 && elapsed >= .28f && held == null &&
                fighter.TargetInReach(1.95f) && target.TrySkillHold(.65f)) held = target;
            if (held != null && stage == 0)
            {
                var lift = Mathf.InverseLerp(.28f, .66f, elapsed);
                held.PlaceAt(transform.TransformPoint(new Vector3(0, Mathf.Sin(lift * Mathf.PI) * .77f, .85f)));
                held.PoseSkillHold(Quaternion.Euler(lift * 105, 0, 0));
            }
            if ((action == TrioTechnique.Thunderstep || action == TrioTechnique.SickStep) && stage == 1)
            {
                float distance = (action == TrioTechnique.Thunderstep ? 5.6f : 6.4f) *
                    Mathf.SmoothStep(0, 1, Mathf.InverseLerp(timing.Impact, timing.Duration - .065f, elapsed));
                crossed |= fighter.ShiftSkill(travel * (distance - stepDistance), !crossed);
                stepDistance = distance;
                if (elapsed >= timing.Duration - .065f)
                {
                    stage++;
                    if (action == TrioTechnique.SickStep)
                    {
                        var support = leftSole.position;
                        haze = new Vector3(support.x, fighter.transform.position.y + .035f, support.z);
                        if (poisonPool != null) Destroy(poisonPool.gameObject);
                        poisonPool = Line(25, .085f, 3);
                        Ring(poisonPool, haze, 1.45f);
                        hazeUntil = Time.time + 3;
                        poisonNext = Time.time;
                    }
                }
            }
            if (!acting) return;
            if (action == TrioTechnique.ThousandThunders)
            {
                int cut = Mathf.Clamp(Mathf.FloorToInt((elapsed - .23f) / .13f), -1, 5);
                while (acting && stage <= cut && stage < 6)
                {
                    Slash();
                    fighter.StrikeTechnique(5, 3.1f);
                    stage++;
                }
                if (acting && elapsed >= timing.Impact && stage < 7) Impact(target);
            }
            else if (action == TrioTechnique.Raijin && stage == 1 && elapsed >= .52f)
            {
                stage++;
                fighter.MoveTowardOpponent(2.2f, 1.35f);
                Slash();
                fighter.StrikeTechnique(10, 2.9f);
            }
            if (finished && acting) fighter.EndRecovery();
        }

        private void Impact(FighterController target)
        {
            stage++;
            switch (action)
            {
                case TrioTechnique.Indra:
                    indraUntil = Time.time + 16;
                    Bolt(bladeBase.position, bladeTip.position, .25f);
                    break;
                case TrioTechnique.Raijin:
                    raijinUntil = Time.time + 10;
                    Bolt(rightSole.position, rightSole.position - travel * 1.4f, .18f);
                    Bolt(leftSole.position, leftSole.position - travel * .65f, .13f);
                    fighter.MoveAcrossOpponent(5.5f);
                    Slash();
                    fighter.StrikeTechnique(21 + SpendCharge(), 3.2f);
                    break;
                case TrioTechnique.Thunderstep:
                    avoidUntil = Time.time + TrioTechniques.Timing(action).Duration - elapsed;
                    var foot = Vector3.Dot(travel, transform.right) > .1f ? leftSole : rightSole;
                    Bolt(foot.position, foot.position - travel * 1.65f, .18f);
                    break;
                case TrioTechnique.Absorb:
                    absorbUntil = Time.time + .29f;
                    break;
                case TrioTechnique.Discharge:
                    charge = 0;
                    for (int i = 0; i < 8; i++)
                    {
                        var palm = i % 2 == 0 ? leftPalm.position : rightPalm.position;
                        var radial = Quaternion.AngleAxis(i * 45, transform.up) * transform.forward;
                        Bolt(palm, palm + radial * 4.5f - transform.up * .65f, .24f);
                    }
                    fighter.StrikeTechnique(38, 5.6f, false);
                    break;
                case TrioTechnique.ThousandThunders:
                    stage = 7;
                    Slash();
                    if (fighter.StrikeTechnique(35 + SpendCharge(), 3.8f))
                    {
                        var contact = target.transform.position + Vector3.up * 1.05f;
                        Bolt(contact + Vector3.up * 9, contact, .28f);
                    }
                    break;
                case TrioTechnique.SickKick:
                    sickness = Mathf.Min(5, sickness + 1);
                    Bolt(rightHeel.position, rightSole.position, .21f);
                    fighter.StrikeTechnique(20 + sickness * 2, 2.75f);
                    break;
                case TrioTechnique.SickStep:
                    sickness = Mathf.Min(5, sickness + 1);
                    avoidUntil = Time.time + TrioTechniques.Timing(action).Duration - elapsed;
                    Mist(rightHeel.position);
                    break;
                case TrioTechnique.Unconsciousness:
                    armorUntil = Time.time + 12;
                    Bolt(limbs[1].position, leftPalm.position, .32f);
                    Bolt(limbs[4].position, knuckles.position, .32f);
                    break;
                case TrioTechnique.Suplex:
                    if (held == null) break;
                    held.PlaceAt(transform.position + transform.forward * .95f);
                    held.ReleaseSkillHold();
                    Ring(Line(23, .12f, .29f), held.transform.position + Vector3.up * .05f, 1.4f);
                    held = null;
                    sickness = Mathf.Min(5, sickness + 1);
                    fighter.StrikeTechnique(26 + sickness, 2.15f);
                    break;
                case TrioTechnique.Shukoudan:
                    var direction = indexTip.forward;
                    Bolt(indexTip.position, indexTip.position + direction * 14, .16f);
                    fighter.StrikeTechniqueRay(indexTip.position, direction, 14, 33);
                    break;
                case TrioTechnique.SickPunch:
                    fighter.MoveTowardOpponent(1.7f, 1.12f);
                    var hit = fighter.StrikeTechnique(45 + sickness * 4, 2.4f);
                    sickness = 0;
                    var exit = hit ? target.transform.position + Vector3.up * 1.08f + transform.forward * .4f
                        : knuckles.position + transform.forward * .8f;
                    Bolt(knuckles.position, exit, .25f);
                    if (hit) Ring(Line(21, .115f, .25f), exit, .52f, transform.forward);
                    break;
            }
        }

        private int SpendCharge()
        {
            int power = charge * 5;
            charge = 0;
            return power;
        }

        private void RestorePose()
        {
            hips.localRotation = hipsRest;
            chest.localRotation = chestRest;
            for (int i = 0; i < limbs.Length; i++) limbs[i].localRotation = rest[i];
        }

        private void Pose(float duration, float impact)
        {
            RestorePose();
            float envelope = Mathf.SmoothStep(0, 1, Mathf.Min(elapsed / .12f, (duration - elapsed) / .19f));
            float strike = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(impact - .16f, impact, elapsed));
            float wind = 1 - strike;
            hips.localRotation *= Quaternion.Euler(8 * envelope, (wind * 22 - strike * 14) * envelope, 0);
            chest.localRotation *= Quaternion.Euler(7 * envelope, (wind * 14 - strike * 19) * envelope, 0);
            Vector3 left = new Vector3(-.35f, 1.16f, .20f), right = new Vector3(.37f, 1.14f, .17f);
            Vector3 footL = new Vector3(-.19f, .14f, .24f), footR = new Vector3(.20f, .15f, -.22f);
            switch (action)
            {
                case TrioTechnique.Indra:
                case TrioTechnique.Absorb:
                    right = Vector3.Lerp(new Vector3(.34f, 1.05f, .29f), new Vector3(.25f, 1.37f, .43f), strike);
                    left = new Vector3(-.18f, 1.24f, .43f);
                    break;
                case TrioTechnique.Raijin:
                case TrioTechnique.ThousandThunders:
                    var cut = action == TrioTechnique.Raijin ? strike : .5f + .5f * Mathf.Cos((elapsed - .23f) * 24);
                    right = Vector3.Lerp(new Vector3(.49f, 1.43f, .13f), new Vector3(.06f, 1.03f, .57f), cut);
                    left = new Vector3(-.50f, 1.18f, -.09f);
                    break;
                case TrioTechnique.Discharge:
                    left = Vector3.Lerp(new Vector3(-.13f, 1.22f, .25f), new Vector3(-.59f, 1.29f, .33f), strike);
                    right = Vector3.Lerp(new Vector3(.13f, 1.22f, .25f), new Vector3(.59f, 1.29f, .33f), strike);
                    break;
                case TrioTechnique.Thunderstep:
                case TrioTechnique.SickStep:
                    left = new Vector3(-.49f, 1.05f, -.16f);
                    right = new Vector3(.45f, 1.14f, .14f);
                    footR.y += strike * .22f;
                    break;
                case TrioTechnique.SickKick:
                    footR = Vector3.Lerp(new Vector3(.26f, .68f, .31f), new Vector3(.15f, 1.07f, .70f), strike);
                    break;
                case TrioTechnique.Unconsciousness:
                    left = new Vector3(-.24f, 1.30f, .35f);
                    right = new Vector3(.24f, 1.32f, .37f);
                    break;
                case TrioTechnique.Suplex:
                    var lift = Mathf.Sin(Mathf.InverseLerp(.28f, .66f, elapsed) * Mathf.PI);
                    left = new Vector3(-.24f, 1.00f + lift * .55f, .70f - lift * .26f);
                    right = new Vector3(.24f, 1.00f + lift * .55f, .70f - lift * .26f);
                    chest.localRotation *= Quaternion.Euler((strike * 31 - lift * 26) * envelope, 0, 0);
                    break;
                case TrioTechnique.Shukoudan:
                    right = Vector3.Lerp(new Vector3(.28f, 1.28f, .20f), new Vector3(.25f, 1.33f, .61f), strike);
                    left = right + new Vector3(-.10f, -.07f, -.05f);
                    break;
                case TrioTechnique.SickPunch:
                    right = Vector3.Lerp(new Vector3(.47f, 1.12f, -.13f), new Vector3(.20f, 1.34f, .65f), strike);
                    break;
            }
            Bend(0, left, new Vector3(-.7f, .95f, .05f), envelope);
            Bend(3, right, new Vector3(.74f, .91f, .07f), envelope);
            Bend(6, footL, new Vector3(-.27f, .66f, .64f), envelope);
            Bend(9, footR, new Vector3(.31f, .70f, .62f), envelope);
            if (action == TrioTechnique.Shukoudan) AimSocket(5, indexTip, transform.forward, envelope);
            if (action == TrioTechnique.Discharge)
            {
                AimSocket(2, leftPalm, transform.forward - transform.right, envelope);
                AimSocket(5, rightPalm, transform.forward + transform.right, envelope);
            }
            if (action == TrioTechnique.SickKick) AimSocket(11, rightSole, transform.forward, envelope * strike);
            else AimSocket(11, rightSole, -transform.up, envelope);
            AimSocket(8, leftSole, -transform.up, envelope);
            if (action == TrioTechnique.SickPunch) AimSocket(5, knuckles, transform.forward, envelope * strike);
            if (held != null)
            {
                AimSocket(2, leftPalm, transform.right, envelope);
                AimSocket(5, rightPalm, -transform.right, envelope);
            }
        }

        private void Bend(int i, Vector3 goal, Vector3 pole, float weight)
        {
            var a = limbs[i];
            var b = limbs[i + 1];
            var c = limbs[i + 2];
            var end = Vector3.Lerp(c.position, transform.TransformPoint(goal), weight);
            var direction = (end - a.position).normalized;
            if (direction.sqrMagnitude < .01f) return;
            float upper = Vector3.Distance(a.position, b.position), lower = Vector3.Distance(b.position, c.position);
            float minBend = Mathf.Sqrt(upper * upper + lower * lower + 2 * upper * lower * Mathf.Cos(145 * Mathf.Deg2Rad));
            float d = Mathf.Clamp(Vector3.Distance(a.position, end), minBend, upper + lower - .001f);
            float along = (upper * upper + d * d - lower * lower) / (2 * d);
            var bend = Vector3.ProjectOnPlane(transform.TransformPoint(pole) - a.position, direction).normalized;
            var joint = a.position + direction * along + bend * Mathf.Sqrt(Mathf.Max(0, upper * upper - along * along));
            a.rotation = Quaternion.FromToRotation(b.position - a.position, joint - a.position) * a.rotation;
            b.rotation = Quaternion.FromToRotation(c.position - b.position, a.position + direction * d - b.position) * b.rotation;
        }

        private void AimSocket(int joint, Transform socket, Vector3 direction, float weight)
        {
            var bone = limbs[joint];
            bone.rotation = Quaternion.Slerp(Quaternion.identity, Quaternion.FromToRotation(socket.forward, direction), weight) * bone.rotation;
        }

        private void Slash() => Bolt(bladeTip.position, bladeBase.position, .14f);

        private LineRenderer Line(int count, float width, float life)
        {
            var line = new GameObject(action.ToString()).AddComponent<LineRenderer>();
            line.transform.SetParent(transform, false);
            line.sharedMaterial = material;
            line.positionCount = count;
            line.startWidth = width * .45f;
            line.endWidth = width;
            line.startColor = Color.white;
            line.endColor = kit == TrioKit.Shinkai ? new Color(1, .73f, .19f, .86f) : new Color(.43f, .89f, .22f, .76f);
            if (life > 0) Destroy(line.gameObject, life);
            return line;
        }

        private void Bolt(Vector3 start, Vector3 end, float life)
        {
            var line = Line(6, .08f, life);
            for (int i = 0; i < line.positionCount; i++)
            {
                float t = i / (float)(line.positionCount - 1);
                line.SetPosition(i, Vector3.Lerp(start, end, t) +
                    transform.right * (Mathf.Sin(i * 3.8f) * Mathf.Sin(t * Mathf.PI) * .15f));
            }
        }

        private void Mist(Vector3 heel)
        {
            for (int i = 0; i < 5; i++)
            {
                var wisp = Line(7, .11f, .31f);
                wisp.startColor = new Color(.46f, .76f, .44f, .34f);
                wisp.endColor = new Color(.36f, .57f, .28f, .04f);
                for (int point = 0; point < wisp.positionCount; point++)
                {
                    float t = point / (float)(wisp.positionCount - 1);
                    wisp.SetPosition(point, heel - travel * (1.2f * t)
                        + (Vector3.up * (.13f + .12f * Mathf.Sin(t * 4 + i)) + transform.right * (i - 2) * .12f) * t);
                }
            }
        }

        private static void Ring(LineRenderer line, Vector3 center, float radius, Vector3 normal = default)
        {
            if (normal == default) normal = Vector3.up;
            var axis = Vector3.Cross(normal, Mathf.Abs(normal.y) > .9f ? Vector3.forward : Vector3.up).normalized;
            var cross = Vector3.Cross(normal, axis);
            for (int i = 0; i < line.positionCount; i++)
            {
                float angle = i * 2 * Mathf.PI / (line.positionCount - 1);
                line.SetPosition(i, center + (axis * Mathf.Cos(angle) + cross * Mathf.Sin(angle)) * radius);
            }
        }
    }
}
