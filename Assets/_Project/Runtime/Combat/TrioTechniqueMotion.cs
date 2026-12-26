using System;
using System.Collections;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Combat
{
    public sealed class TrioTechniqueMotion : MonoBehaviour
    {
        private const float PoisonRadius = 1.65f;

        [SerializeField] private TrioKit kit;
        [SerializeField] private Material material;
        [SerializeField] private Material inkMaterial;
        [SerializeField] private Transform hips, chest, bladeBase, bladeTip, indexTip, knuckles, leftPalm, rightPalm;
        [SerializeField] private Transform leftSole, rightSole, rightHeel;
        [SerializeField] private Transform[] limbs;
        private Quaternion[] rest;
        private Quaternion[] entry;
        private Quaternion hipsRest, chestRest;
        private Quaternion hipsEntry, chestEntry;
        private Vector3 hipsPosition;
        private Vector3 hipsEntryPosition;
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
        private float impactStarted, impactUntil, impactRoll;
        private Light arenaSun, accentLight;
        private float arenaIntensity;
        private readonly List<(Renderer Renderer, int Slot, MaterialPropertyBlock Original)> rimSlots = new();
        private MaterialPropertyBlock rimBlock;
        private static readonly int RimColor = Shader.PropertyToID("_RimColor");
        private static readonly int RimStrength = Shader.PropertyToID("_RimStrength");
        private Material runtimeInk;
        private readonly HashSet<InkEnergy> liveInk = new();
        private InkEnergy fingerCharge, bladeInk;
        private readonly List<(GameObject Actor, Mesh Mesh)> silhouettes = new();
        private Color InkBody => kit == TrioKit.Shinkai ? new Color(.86f, .51f, .095f) : new Color(.068f, .46f, .27f);
        private Color InkRim => kit == TrioKit.Shinkai ? new Color(.61f, .97f, 1) : new Color(.67f, .96f, .37f);

        public int SlotCount => TrioTechniques.Count(kit);
        internal float Duration => TrioTechniques.Timing(action).Duration;
        internal bool Acting => acting;
        internal float RunScale => Time.time < raijinUntil ? 1.35f : 1;
        internal bool Armored => Time.time < armorUntil;
        internal bool Avoiding => Time.time < avoidUntil;
        internal float ImpactWeight => impactUntil > Time.unscaledTime
            ? 1 - Mathf.InverseLerp(impactStarted, impactUntil, Time.unscaledTime) : 0;
        internal float ImpactRoll => impactRoll * ImpactWeight;
        internal bool IsPreparingPunch => acting && action == TrioTechnique.SickPunch && stage == 0;
        internal Transform CinematicAnchor => IsPreparingPunch ? knuckles : chest;
        internal float TechniqueRoll => acting && action is (TrioTechnique.Raijin or TrioTechnique.SickKick)
            ? (action == TrioTechnique.Raijin ? -7 : 6) * Mathf.Sin(Mathf.PI * elapsed / Duration) : 0;

        public void Configure(TrioKit character, Material fx, Transform bodyHips, Transform bodyChest,
            Transform[] chains, Transform guard, Transform tip, Transform finger, Transform fist,
            Transform palmL, Transform palmR, Transform soleL, Transform soleR, Transform heel, Material ink)
        {
            kit = character;
            material = fx;
            inkMaterial = ink;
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
            rimBlock = new MaterialPropertyBlock();
            fighter = GetComponent<FighterController>();
            if (inkMaterial == null && Shader.Find("VAT/Ink Energy") is { } shader)
                inkMaterial = runtimeInk = new Material(shader);
            hipsRest = hips.localRotation;
            hipsPosition = hips.localPosition;
            chestRest = chest.localRotation;
            rest = System.Array.ConvertAll(limbs, bone => bone.localRotation);
            entry = new Quaternion[limbs.Length];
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
            hipsEntry = hips.localRotation;
            hipsEntryPosition = hips.localPosition;
            chestEntry = chest.localRotation;
            for (int i = 0; i < limbs.Length; i++) entry[i] = limbs[i].localRotation;
            action = technique;
            elapsed = 0;
            stage = 0;
            crossed = false;
            stepDistance = 0;
            acting = true;
            travel = movement.sqrMagnitude > .01f ? movement.normalized : transform.forward;
            if (action is TrioTechnique.ThousandThunders or TrioTechnique.SickPunch)
            {
                arenaSun = RenderSettings.sun;
                if (arenaSun != null) arenaIntensity = arenaSun.intensity;
                accentLight = new GameObject("Luz do supremo").AddComponent<Light>();
                accentLight.transform.SetParent(transform, false);
                accentLight.type = LightType.Point;
                accentLight.color = InkRim;
                accentLight.range = 3.5f;
                accentLight.intensity = 0;
                foreach (var renderer in GetComponentsInChildren<SkinnedMeshRenderer>())
                {
                    var materials = renderer.sharedMaterials;
                    for (int i = 0; i < materials.Length; i++)
                    {
                        if (materials[i] == null || !materials[i].HasProperty(RimStrength)) continue;
                        var original = new MaterialPropertyBlock();
                        renderer.GetPropertyBlock(original, i);
                        rimSlots.Add((renderer, i, original));
                    }
                }
            }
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
                Pillar(target.transform.position + Vector3.up, 6, .18f);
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
            ClearTransientInk();
        }

        internal void Cancel()
        {
            bool restore = acting;
            acting = captureFx = false;
            impactUntil = 0;
            if (arenaSun != null) arenaSun.intensity = arenaIntensity;
            arenaSun = null;
            if (accentLight != null)
            {
                accentLight.enabled = false;
                Destroy(accentLight.gameObject);
                accentLight = null;
            }
            foreach (var slot in rimSlots)
                if (slot.Renderer != null)
                    slot.Renderer.SetPropertyBlock(slot.Original.isEmpty ? null : slot.Original, slot.Slot);
            rimSlots.Clear();
            absorbUntil = avoidUntil = 0;
            if (held != null) held.ReleaseSkillHold();
            held = null;
            RemoveInk(fingerCharge);
            fingerCharge = null;
            if (!restore || rest == null) return;
            RestorePose();
        }

        private void OnDisable()
        {
            Cancel();
            ClearTransientInk();
        }

        private void OnDestroy()
        {
            if (runtimeInk != null) Destroy(runtimeInk);
        }

        private void LateUpdate()
        {
            if (!fighter.enabled) return;
            if (captureFx)
            {
                captureFx = false;
                var clash = Vector3.Lerp(bladeBase.position, bladeTip.position, .45f);
                Bolt(clash, limbs[4].position, .13f);
                Wave(clash, bladeTip.position - bladeBase.position, .82f, .18f);
            }
            if (kit == TrioKit.Shinkai && Time.time < indraUntil)
            {
                bladeInk ??= NewInk(34);
                Vector3 ArcOnBlade(float f) => Vector3.Lerp(bladeBase.position, bladeTip.position, f) +
                    transform.right * (.069f * Mathf.Sin(f * Mathf.PI) * Tooth(f, 11, Time.time * 26));
                if (bladeInk != null)
                    bladeInk.Paint(ArcOnBlade, f => .056f * (.4f + .6f * Mathf.Sin(f * Mathf.PI)), Time.time, .92f);
                else
                {
                    if (bladeAura == null) bladeAura = Line(13, .055f, 0);
                    bladeAura.enabled = true;
                    for (int i = 0; i < bladeAura.positionCount; i++)
                        bladeAura.SetPosition(i, ArcOnBlade(i / (float)(bladeAura.positionCount - 1)));
                }
            }
            else
            {
                if (bladeAura != null) bladeAura.enabled = false;
                RemoveInk(bladeInk);
                bladeInk = null;
            }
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
                Vector3.Distance(target.transform.position, haze) < PoisonRadius)
            {
                poisonNext = Time.time + .65f;
                target.ReceiveHit(4, 0);
            }
            if (!acting) return;
            var timing = TrioTechniques.Timing(action);
            var dim = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0, timing.Impact * .65f, elapsed)) *
                (1 - Mathf.SmoothStep(0, 1, Mathf.InverseLerp(timing.Impact, timing.Duration, elapsed)));
            if (arenaSun != null) arenaSun.intensity = arenaIntensity * (1 - dim * .74f);
            if (accentLight != null)
            {
                accentLight.transform.position = (action == TrioTechnique.SickPunch ? knuckles : bladeTip).position;
                accentLight.intensity = 4 * dim + 5 * ImpactWeight;
            }
            foreach (var slot in rimSlots)
            {
                if (slot.Renderer == null) continue;
                slot.Renderer.GetPropertyBlock(rimBlock, slot.Slot);
                rimBlock.SetColor(RimColor, InkRim);
                rimBlock.SetFloat(RimStrength, .23f + 1.18f * dim + .55f * ImpactWeight);
                slot.Renderer.SetPropertyBlock(rimBlock, slot.Slot);
            }
            if (ImpactWeight > 0)
            {
                Pose(timing.Duration, timing.Impact);
                return;
            }
            elapsed = Mathf.Min(elapsed + Time.deltaTime, timing.Duration);
            Pose(timing.Duration, timing.Impact);
            UpdateFingerCharge(timing.Impact);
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
                bool crossedNow = fighter.ShiftSkill(travel * (distance - stepDistance), !crossed);
                if (crossedNow && !crossed && action == TrioTechnique.Thunderstep) Slash(0);
                crossed |= crossedNow;
                stepDistance = distance;
                if (elapsed >= timing.Duration - .065f)
                {
                    stage++;
                    if (action == TrioTechnique.SickStep)
                    {
                        var support = leftSole.position;
                        haze = new Vector3(support.x, fighter.transform.position.y + .035f, support.z);
                        var surface = fighter.TryFindGround(support, out var ground) ? ground + Vector3.up * .035f : haze;
                        if (poisonPool != null) Destroy(poisonPool.gameObject);
                        if (inkMaterial == null)
                        {
                            poisonPool = Line(25, .085f, 3);
                            Ring(poisonPool, surface, PoisonRadius);
                        }
                        hazeUntil = Time.time + 3;
                        poisonNext = Time.time;
                        StartCoroutine(InkPool(surface, hazeUntil));
                    }
                }
            }
            if (!acting) return;
            if (action == TrioTechnique.ThousandThunders)
            {
                int cut = Mathf.Clamp(Mathf.FloorToInt((elapsed - .23f) / .13f), -1, 5);
                while (acting && stage <= cut && stage < 6)
                {
                    Slash(stage);
                    fighter.StrikeTechnique(5, 3.1f);
                    stage++;
                }
                if (acting && elapsed >= timing.Impact && stage < 7) Impact(target);
            }
            else if (action == TrioTechnique.Raijin && stage == 1 && elapsed >= .52f)
            {
                stage++;
                fighter.MoveTowardOpponent(2.2f, 1.35f);
                Slash(2);
                Slash(3);
                fighter.StrikeTechnique(10, 2.9f);
            }
            if (finished && acting && ImpactWeight <= 0) fighter.EndRecovery();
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
                    LeaveSilhouette();
                    fighter.MoveAcrossOpponent(5.5f);
                    Slash(0);
                    Slash(1);
                    fighter.StrikeTechnique(21 + SpendCharge(), 3.2f);
                    break;
                case TrioTechnique.Thunderstep:
                    avoidUntil = Time.time + TrioTechniques.Timing(action).Duration - elapsed;
                    var foot = Vector3.Dot(travel, transform.right) > .1f ? leftSole : rightSole;
                    Bolt(foot.position, foot.position - travel * 1.65f, .18f);
                    Wave(foot.position, Vector3.up, .85f, .19f);
                    LeaveSilhouette();
                    break;
                case TrioTechnique.Absorb:
                    absorbUntil = Time.time + .29f;
                    Wave(Vector3.Lerp(bladeBase.position, bladeTip.position, .30f), transform.forward, .71f, .20f);
                    break;
                case TrioTechnique.Discharge:
                    charge = 0;
                    for (int i = 0; i < 8; i++)
                    {
                        var palm = i % 2 == 0 ? leftPalm.position : rightPalm.position;
                        var radial = Quaternion.AngleAxis(i * 45, transform.up) * transform.forward;
                        Bolt(palm, palm + radial * 4.5f - transform.up * .65f, .24f);
                    }
                    Wave(leftPalm.position, leftPalm.forward, 1.28f, .24f);
                    Wave(rightPalm.position, rightPalm.forward, 1.28f, .24f);
                    fighter.StrikeTechnique(38, 5.6f, false);
                    break;
                case TrioTechnique.ThousandThunders:
                    stage = 7;
                    Slash(6);
                    if (fighter.StrikeTechnique(35 + SpendCharge(), 3.8f))
                    {
                        var contact = target.transform.position + Vector3.up * 1.05f;
                        Pillar(contact, 9, .28f);
                        ImpactInk(contact, .26f);
                        HoldImpact();
                    }
                    break;
                case TrioTechnique.SickKick:
                    sickness = Mathf.Min(5, sickness + 1);
                    Bolt(rightHeel.position, rightSole.position, .21f);
                    Arc(rightHeel.position, rightSole.position - rightHeel.position, transform.up + transform.forward, .87f, .24f);
                    Wave(rightSole.position, rightSole.forward, 1.15f, .25f);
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
                    Wave(leftSole.position, Vector3.up, 1.45f, .38f);
                    Wave(rightSole.position, Vector3.up, 1.45f, .38f);
                    StartCoroutine(ForearmFlames());
                    break;
                case TrioTechnique.Suplex:
                    if (held == null) break;
                    held.PlaceAt(transform.position + transform.forward * .95f);
                    held.ReleaseSkillHold();
                    var slam = held.transform.position;
                    if (fighter.TryFindGround(slam, out var floor)) slam = floor;
                    slam += Vector3.up * .05f;
                    Wave(slam, Vector3.up, 1.65f, .33f);
                    ImpactInk(slam, .24f);
                    GroundFracture(slam);
                    HoldImpact();
                    held = null;
                    sickness = Mathf.Min(5, sickness + 1);
                    fighter.StrikeTechnique(26 + sickness, 2.15f);
                    break;
                case TrioTechnique.Shukoudan:
                    var direction = indexTip.forward;
                    Shot(indexTip.position, direction);
                    fighter.StrikeTechniqueRay(indexTip.position, direction, 14, 33);
                    break;
                case TrioTechnique.SickPunch:
                    fighter.MoveTowardOpponent(1.7f, 1.12f);
                    var hit = fighter.StrikeTechnique(45 + sickness * 4, 2.4f);
                    sickness = 0;
                    var exit = hit ? target.transform.position + Vector3.up * 1.08f + transform.forward * .4f
                        : knuckles.position + transform.forward * .8f;
                    Bolt(knuckles.position, exit, .25f);
                    if (hit)
                    {
                        Wave(exit, transform.forward, 1.4f, .28f);
                        ImpactInk(exit, .25f);
                        Shot(exit, transform.forward, 4.6f);
                        HoldImpact();
                    }
                    break;
            }
        }

        private int SpendCharge()
        {
            int power = charge * 5;
            charge = 0;
            return power;
        }

        private void HoldImpact()
        {
            var framing = TrioTechniques.ImpactFraming(action, true);
            impactStarted = Time.unscaledTime;
            impactUntil = impactStarted + framing.Hold;
            impactRoll = framing.Roll;
        }

        private void RestorePose()
        {
            hips.localRotation = hipsRest;
            hips.localPosition = hipsPosition;
            chest.localRotation = chestRest;
            for (int i = 0; i < limbs.Length; i++) limbs[i].localRotation = rest[i];
        }

        private void Pose(float duration, float impact)
        {
            float release = action == TrioTechnique.ThousandThunders && elapsed < .88f ? .23f : impact;
            float entryWeight = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0, Mathf.Min(.10f, release * .65f), elapsed));
            hips.localRotation = Quaternion.Slerp(hipsEntry, hipsRest, entryWeight);
            hips.localPosition = Vector3.Lerp(hipsEntryPosition, hipsPosition, entryWeight);
            chest.localRotation = Quaternion.Slerp(chestEntry, chestRest, entryWeight);
            for (int i = 0; i < limbs.Length; i++)
                limbs[i].localRotation = Quaternion.Slerp(entry[i], rest[i], entryWeight);

            float recoveryStart = Mathf.Lerp(impact, duration, .42f);
            float envelope = entryWeight * (1 - Mathf.SmoothStep(0, 1, Mathf.InverseLerp(recoveryStart, duration, elapsed)));
            float strike = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(release * .55f, release, elapsed));
            float gather = Mathf.SmoothStep(0, 1, Mathf.InverseLerp(0, release * .55f, elapsed)) * (1 - strike);
            float recoil = Mathf.Sin(Mathf.PI * Mathf.InverseLerp(impact, Mathf.Min(duration, impact + .20f), elapsed));
            hips.localRotation *= Quaternion.Euler(8 * envelope, (gather * 22 - strike * 14) * envelope, 0);
            chest.localRotation *= Quaternion.Euler(7 * envelope, (gather * 14 - strike * 19) * envelope, 0);
            Vector3 left = new Vector3(-.35f, 1.16f, .20f), right = new Vector3(.37f, 1.14f, .17f);
            Vector3 footL = new Vector3(-.19f, .14f, .24f), footR = new Vector3(.20f, .15f, -.22f);
            switch (action)
            {
                case TrioTechnique.Indra:
                    right = Vector3.Lerp(new Vector3(.47f, .93f, -.13f), new Vector3(.30f, 1.55f, .39f), strike);
                    left = Vector3.Lerp(new Vector3(-.33f, .98f, .36f), new Vector3(-.20f, 1.15f, .28f), strike);
                    chest.localRotation *= Quaternion.Euler(0, 0, 14 * envelope * (gather - strike));
                    break;
                case TrioTechnique.Absorb:
                    right = Vector3.Lerp(new Vector3(.33f, .98f, .27f), new Vector3(.15f, 1.36f, .49f), strike);
                    left = new Vector3(-.18f, 1.24f, .43f);
                    break;
                case TrioTechnique.Raijin:
                case TrioTechnique.ThousandThunders:
                    var cut = action == TrioTechnique.Raijin ? strike *
                        (.5f + .5f * Mathf.Cos((elapsed - impact) * Mathf.PI / .24f)) :
                        elapsed < .23f ? strike : .5f + .5f * Mathf.Cos((elapsed - .23f) * Mathf.PI / .13f);
                    right = Vector3.Lerp(new Vector3(.51f, 1.51f, .06f), new Vector3(-.12f, .96f, .60f), cut);
                    left = new Vector3(-.50f, 1.18f, -.09f);
                    chest.localRotation *= Quaternion.Euler(14 * envelope, (1 - cut * 2) * 38 * envelope, 9 * envelope);
                    footL.z += strike * .17f;
                    break;
                case TrioTechnique.Discharge:
                    left = Vector3.Lerp(new Vector3(-.13f, 1.22f, .25f), new Vector3(-.59f, 1.29f, .33f), strike);
                    right = Vector3.Lerp(new Vector3(.13f, 1.22f, .25f), new Vector3(.59f, 1.29f, .33f), strike);
                    break;
                case TrioTechnique.Thunderstep:
                    left = new Vector3(-.49f, 1.05f, -.16f);
                    right = Vector3.Lerp(new Vector3(.52f, .93f, -.26f), new Vector3(.34f, 1.13f, .38f), strike);
                    footR.y += strike * .14f;
                    chest.localRotation *= Quaternion.Euler((19 + 16 * recoil) * envelope, -12 * strike * envelope, 0);
                    break;
                case TrioTechnique.SickStep:
                    left = new Vector3(-.51f, .98f, .28f);
                    right = new Vector3(.46f, .97f, -.21f);
                    footR.y += strike * .22f;
                    chest.localRotation *= Quaternion.Euler(22 * envelope, 19 * recoil * envelope, -12 * envelope);
                    break;
                case TrioTechnique.SickKick:
                    footR = Vector3.Lerp(new Vector3(.26f, .68f, .31f), new Vector3(.15f, 1.07f, .70f), strike);
                    footR = Vector3.Lerp(footR, new Vector3(.37f, .48f, .53f), recoil * .66f);
                    hips.localRotation *= Quaternion.Euler(-12 * strike * envelope, (24 * gather - 48 * strike) * envelope, 0);
                    left = new Vector3(-.53f, 1.13f, -.19f);
                    break;
                case TrioTechnique.Unconsciousness:
                    left = Vector3.Lerp(new Vector3(-.16f, .97f, .40f), new Vector3(-.43f, 1.30f, .38f), strike);
                    right = Vector3.Lerp(new Vector3(.13f, .99f, .40f), new Vector3(.43f, 1.32f, .38f), strike);
                    hips.localRotation *= Quaternion.Euler((15 * gather - 12 * strike) * envelope, 0, 0);
                    break;
                case TrioTechnique.Suplex:
                    var lift = Mathf.Sin(Mathf.InverseLerp(.28f, .66f, elapsed) * Mathf.PI);
                    left = new Vector3(-.24f, 1.00f + lift * .55f, .70f - lift * .26f);
                    right = new Vector3(.24f, 1.00f + lift * .55f, .70f - lift * .26f);
                    chest.localRotation *= Quaternion.Euler((strike * 31 - lift * 26) * envelope, 0, 0);
                    break;
                case TrioTechnique.Shukoudan:
                    right = Vector3.Lerp(new Vector3(.36f, 1.35f, .12f), new Vector3(.25f, 1.33f, .61f), strike);
                    right -= Vector3.forward * (.18f * recoil);
                    left = Vector3.Lerp(right + new Vector3(-.10f, -.07f, -.05f), new Vector3(-.34f, 1.05f, .11f), strike);
                    chest.localRotation *= Quaternion.Euler(-15 * recoil * envelope, 17 * recoil * envelope, 0);
                    break;
                case TrioTechnique.SickPunch:
                    right = Vector3.Lerp(new Vector3(.54f, 1.04f, -.24f), new Vector3(.16f, 1.34f, .72f), strike);
                    left = Vector3.Lerp(new Vector3(-.29f, 1.30f, .42f), new Vector3(-.40f, .94f, -.04f), strike);
                    footL.z += .24f * strike;
                    hips.localRotation *= Quaternion.Euler(13 * strike * envelope, (37 * gather - 28 * strike) * envelope, 0);
                    chest.localRotation *= Quaternion.Euler(-11 * recoil * envelope, (25 * gather - 33 * strike) * envelope, 0);
                    break;
            }
            hips.localPosition += hips.parent.InverseTransformVector(envelope *
                (transform.forward * (strike * .065f - gather * .035f) -
                    transform.up * (gather * .13f + recoil * .065f)));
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

        private void Slash(int cut)
        {
            var edge = bladeTip.position - bladeBase.position;
            var sweep = transform.right * (cut % 2 == 0 ? 1 : -1) +
                Vector3.up * (cut % 4 < 2 ? .74f : -.74f);
            Arc(bladeBase.position, edge, sweep, 1.2f, .21f);
            Bolt(bladeTip.position, bladeTip.position + sweep.normalized * 1.25f, .13f);
        }

        private InkEnergy NewInk(int points)
        {
            if (inkMaterial == null) return null;
            var ink = new InkEnergy(transform, inkMaterial, points, action.ToString(), InkBody, InkRim);
            liveInk.Add(ink);
            return ink;
        }

        private void RemoveInk(InkEnergy ink)
        {
            if (ink != null && liveInk.Remove(ink)) ink.Dispose();
        }

        private void ClearTransientInk()
        {
            StopAllCoroutines();
            foreach (var ink in liveInk) ink.Dispose();
            liveInk.Clear();
            bladeInk = null;
            foreach (var ghost in silhouettes)
            {
                Destroy(ghost.Actor);
                Destroy(ghost.Mesh);
            }
            silhouettes.Clear();
        }

        private IEnumerator Paint(int points, float life, Func<float, float, Vector3> path,
            Func<float, float, float> width, bool amber = false, bool black = false, Vector3? plane = null)
        {
            var ink = NewInk(points);
            if (ink == null) yield break;
            for (float age = 0; age < life; age += Time.deltaTime)
            {
                var phase = age / life;
                ink.Paint(f => path(phase, f), f => width(phase, f), age, 1 - phase, amber, black, plane);
                yield return null;
            }
            RemoveInk(ink);
        }

        private void Arc(Vector3 origin, Vector3 edge, Vector3 sweep, float reach, float life)
        {
            var tangent = Vector3.ProjectOnPlane(sweep, edge).normalized;
            if (tangent.sqrMagnitude < .001f) tangent = Vector3.Cross(edge, transform.forward).normalized;
            var radial = edge.sqrMagnitude < .05f ? transform.forward * .5f : edge;
            StartCoroutine(Paint(43, life, (age, f) =>
            {
                float angle = f * Mathf.Lerp(1.9f, 3.95f, age);
                return origin + radial * (Mathf.Cos(angle) + age * .9f) +
                    tangent * (Mathf.Sin(angle) * reach + age * .30f);
            }, (age, f) => .21f * Mathf.Sin(f * Mathf.PI) * (1 - age)));
        }

        private void Wave(Vector3 center, Vector3 normal, float radius, float life)
        {
            normal = normal.normalized;
            var side = Vector3.Cross(normal, Mathf.Abs(normal.y) > .85f ? transform.forward : Vector3.up).normalized;
            var up = Vector3.Cross(normal, side);
            for (int i = 0; i < 2; i++)
            {
                float lag = i * .18f;
                StartCoroutine(Paint(62, life, (age, f) =>
                {
                    float angle = f * Mathf.PI * 2;
                    float diameter = Mathf.Lerp(.09f, radius, Mathf.Sqrt(Mathf.Max(0, age - lag)));
                    return center + (side * Mathf.Cos(angle) + up * Mathf.Sin(angle)) * diameter *
                        (1 + .075f * Mathf.Sin(angle * 9 + age * 12));
                }, (age, f) => age < lag ? 0 : .062f * (1 - age) * (.65f + .35f * Mathf.Sin(f * Mathf.PI * 7))));
            }
        }

        private void Pillar(Vector3 contact, float height, float life)
        {
            var direction = transform.right;
            StartCoroutine(Paint(33, life, (age, f) => contact + Vector3.up * (f * height) +
                direction * ((.19f + f * .45f) * Tooth(f, 13, age)), (age, f) =>
                (.23f - f * .13f) * (1 - age), true));
            for (int i = 0; i < 4; i++)
            {
                var outward = Quaternion.AngleAxis(i * 90, Vector3.up) * transform.forward;
                Bolt(contact, contact + outward * 1.43f + Vector3.up * 1.7f, life * .8f);
            }
        }

        private static float Tooth(float f, int count, float seed)
        {
            int tooth = Mathf.FloorToInt(f * count);
            return Mathf.Lerp(Mathf.Sin(tooth * 19.7f + seed), Mathf.Sin((tooth + 1) * 19.7f + seed),
                f * count - tooth);
        }

        private IEnumerator InkPool(Vector3 center, float expires)
        {
            var ink = NewInk(69);
            if (ink == null) yield break;
            var boundary = NewInk(97);
            const float edgeWidth = .045f;
            for (float age = 0; age < 3 && hazeUntil == expires && Time.time < expires; age += Time.deltaTime)
            {
                float opacity = Mathf.Clamp01((expires - Time.time) * 3);
                ink.Paint(f => center + Vector3.right * ((2 * f - 1) * PoisonRadius),
                    f => Mathf.Sin(f * Mathf.PI) * (.68f + .12f * Tooth(f, 17, age * 3)), age,
                    opacity, planeNormal: Vector3.up);
                boundary.Paint(f => GroundRingPoint(center, PoisonRadius - edgeWidth, f),
                    f => edgeWidth, age, opacity, planeNormal: Vector3.up);
                yield return null;
            }
            RemoveInk(ink);
            RemoveInk(boundary);
        }

        private void UpdateFingerCharge(float impact)
        {
            if (action != TrioTechnique.Shukoudan || elapsed >= impact)
            {
                RemoveInk(fingerCharge);
                fingerCharge = null;
                return;
            }
            fingerCharge ??= NewInk(31);
            if (fingerCharge == null) return;
            float progress = Mathf.InverseLerp(.10f, impact, elapsed);
            float radius = .032f + .11f * progress;
            var center = indexTip.position + indexTip.forward * .045f;
            var up = Camera.main != null ? Camera.main.transform.up : Vector3.up;
            fingerCharge.Paint(f => center + up * (radius * (2 * f - 1)),
                f => Mathf.Sin(f * Mathf.PI) * radius, elapsed * 2, progress);
        }

        private void Shot(Vector3 muzzle, Vector3 forward, float range = 14)
        {
            var right = Vector3.Cross(Vector3.up, forward).normalized;
            StartCoroutine(Paint(42, .22f, (age, f) => muzzle + forward * (f * range * Mathf.Min(1, .23f + 3 * age)) +
                right * (.058f * Tooth(f, 14, age) * f), (age, f) => (.09f + .31f * Mathf.Sin(f * Mathf.PI)) * (1 - age)));
            for (int i = 0; i < 6; i++)
            {
                float angle = i * Mathf.PI / 3;
                var ray = right * Mathf.Cos(angle) + Vector3.up * Mathf.Sin(angle);
                StartCoroutine(Paint(12, .16f, (age, f) => muzzle + forward * (range * (.17f + age * .45f + f * .30f)) +
                    ray * (.31f + f * .45f), (age, f) => .043f * Mathf.Sin(f * Mathf.PI) * (1 - age), i % 3 == 0));
            }
        }

        private IEnumerator ForearmFlames()
        {
            var tongues = new InkEnergy[10];
            for (int i = 0; i < tongues.Length; i++) tongues[i] = NewInk(21);
            if (tongues[0] == null) yield break;
            for (float age = 0; age < .86f && Armored; age += Time.deltaTime)
            {
                for (int i = 0; i < tongues.Length; i++)
                {
                    var hand = i < 5 ? leftPalm.position : knuckles.position;
                    Vector3 start = Vector3.Lerp(limbs[i < 5 ? 1 : 4].position, hand, (i % 5 + 1) / 6f);
                    float wave = i * 1.7f + age * 20;
                    tongues[i].Paint(f => start + Vector3.up * (f * (.33f + .21f * Mathf.Abs(Mathf.Sin(wave)))) +
                        transform.right * (.13f * f * Mathf.Sin(wave + f * 9)),
                        f => .10f * Mathf.Sin(f * Mathf.PI) * (1 - f), age, 1 - age / .86f);
                }
                yield return null;
            }
            foreach (var tongue in tongues) RemoveInk(tongue);
        }

        private void ImpactInk(Vector3 contact, float life)
        {
            var cam = Camera.main;
            var up = cam == null ? Vector3.up : cam.transform.up;
            var side = cam == null ? transform.right : cam.transform.right;
            for (int i = 0; i < 10; i++)
            {
                bool black = i >= 2;
                float a = black ? i * 2.39996f : i == 0 ? -.63f : .67f;
                var axis = side * Mathf.Cos(a) + up * Mathf.Sin(a);
                var extent = axis * (black ? .65f + (i % 3) * .28f : 1.55f);
                StartCoroutine(Paint(22, life, (age, f) => contact + extent * ((black ? .35f + f : 2 * f - 1) *
                    (.38f + Mathf.Sqrt(age) * 1.7f)) + up * (.08f * Tooth(f, 6, a)),
                    (age, f) => Mathf.Sin(f * Mathf.PI) * (black ? .087f : .22f) * (1 - age), false, black));
            }
        }

        private void GroundFracture(Vector3 contact)
        {
            for (int i = 0; i < 7; i++)
            {
                var split = Quaternion.AngleAxis(i * 51f, Vector3.up) * transform.forward;
                var side = Vector3.Cross(Vector3.up, split);
                float length = .63f + i % 3 * .34f;
                StartCoroutine(Paint(13, .41f, (age, f) => contact + split * (length * f) +
                    side * (.15f * Tooth(f, 7, length)), (age, f) => .058f * (1 - f),
                    black: true, plane: Vector3.up));
                StartCoroutine(Paint(15, .29f, (age, f) => contact + split * (f * (length + age * .6f)) +
                    Vector3.up * (Mathf.Sin(f * Mathf.PI) * age * .36f),
                    (age, f) => .082f * Mathf.Sin(f * Mathf.PI), true));
            }
        }

        private void LeaveSilhouette()
        {
            if (material == null) return;
            var images = new List<(GameObject Actor, Mesh Mesh)>();
            foreach (var skin in GetComponentsInChildren<SkinnedMeshRenderer>())
            {
                if (!skin.enabled || skin.sharedMesh == null) continue;
                var mesh = new Mesh();
                skin.BakeMesh(mesh);
                var copy = new GameObject("Silhueta de raio");
                copy.transform.SetPositionAndRotation(skin.transform.position, skin.transform.rotation);
                copy.transform.localScale = skin.transform.lossyScale;
                copy.AddComponent<MeshFilter>().sharedMesh = mesh;
                var render = copy.AddComponent<MeshRenderer>();
                var materials = new Material[mesh.subMeshCount];
                for (int i = 0; i < materials.Length; i++) materials[i] = material;
                render.sharedMaterials = materials;
                render.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
                images.Add((copy, mesh));
                silhouettes.Add((copy, mesh));
            }
            if (images.Count > 0) StartCoroutine(FadeSilhouettes(images));
        }

        private IEnumerator FadeSilhouettes(List<(GameObject Actor, Mesh Mesh)> images)
        {
            const float duration = .20f;
            var block = new MaterialPropertyBlock();
            for (float time = 0; time < duration; time += Time.deltaTime)
            {
                var color = InkRim;
                color.a = .38f * (1 - time / duration);
                block.SetColor("_BaseColor", color);
                foreach (var copy in images) copy.Actor.GetComponent<Renderer>().SetPropertyBlock(block);
                yield return null;
            }
            foreach (var copy in images)
            {
                silhouettes.Remove(copy);
                Destroy(copy.Actor);
                Destroy(copy.Mesh);
            }
        }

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
            if (inkMaterial != null)
            {
                float reach = Vector3.Distance(start, end);
                var axis = Vector3.Cross(end - start, Vector3.up).normalized;
                if (axis.sqrMagnitude < .01f) axis = transform.right;
                StartCoroutine(Paint(23, life, (age, f) => Vector3.Lerp(start, end, f) +
                    axis * (Mathf.Min(.25f, reach * .24f) * Mathf.Sin(f * Mathf.PI) * Tooth(f, 8, age * 6)),
                    (age, f) => .065f * (1 - age) * (1 - .67f * f)));
                return;
            }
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
            if (inkMaterial != null)
            {
                for (int i = 0; i < 5; i++)
                {
                    float spread = (i - 2) * .14f;
                    StartCoroutine(Paint(31, .33f, (age, f) => heel - travel * (f * (1.35f + age * .65f)) +
                        (Vector3.up * (.10f + .19f * Mathf.Abs(Tooth(f, 6, age))) +
                            transform.right * spread) * f, (age, f) => .13f * f * (1 - age)));
                }
                return;
            }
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

        private static Vector3 GroundRingPoint(Vector3 center, float radius, float fraction)
        {
            float angle = fraction * 2 * Mathf.PI;
            return center + new Vector3(Mathf.Cos(angle), 0, Mathf.Sin(angle)) * radius;
        }

        private static void Ring(LineRenderer line, Vector3 center, float radius)
        {
            for (int i = 0; i < line.positionCount; i++)
                line.SetPosition(i, GroundRingPoint(center, radius, i / (float)(line.positionCount - 1)));
        }
    }
}
