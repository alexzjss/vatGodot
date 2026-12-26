using System;
using System.Collections.Generic;
using System.Linq;
using System.Numerics;

namespace VAT.Core.Combat
{
    public static class HumanoidBoneCatalog
    {
        public const string WeaponSocket = "Socket_Weapon_R";
        public const string WeaponHand = "Hand_R";
        public static readonly IReadOnlyList<string> Bones = Array.AsReadOnly(new[]
        {
            "Hips", "Spine", "Chest", "UpperChest", "Neck", "Head", "LeftEye", "RightEye",
            "LeftShoulder", "LeftUpperArm", "LeftLowerArm", "Hand_L",
            "RightShoulder", "RightUpperArm", "RightLowerArm", WeaponHand,
            "LeftUpperLeg", "LeftLowerLeg", "LeftFoot", "LeftToes",
            "RightUpperLeg", "RightLowerLeg", "RightFoot", "RightToes"
        }.Concat(from side in new[] { "Left", "Right" }
                 from finger in new[] { "Thumb", "Index", "Middle", "Ring", "Little" }
                 from joint in new[] { "Proximal", "Intermediate", "Distal" }
                 select side + finger + joint).ToArray());
    }

    public enum MikhailDemoSkillId { PassoDoCaoDeCaca, LaminaDeVento, Wakaze, CanhaoDeAura, TornadoCinetico, FormaPrateada }
    public enum MikhailVfxKind { BladeRibbon, WindDash, WindBlade, WakazeSphere, AuraBeam, KineticTornado, SilverAura }

    public static class MikhailDemoHitGeometry
    {
        private const float DashContactRadius = .45f;
        public const float TornadoForwardOffset = 1.35f;
        public const float TornadoBaseHeight = -.10f;
        public const float TornadoHeight = 4.5f;

        public static bool IsWithinDashSweep(Vector2 start, Vector2 end, Vector2 target)
        {
            var segment = end - start;
            float lengthSquared = segment.LengthSquared();
            float t = lengthSquared > 0 ? Math.Max(0, Math.Min(1, Vector2.Dot(target - start, segment) / lengthSquared)) : 0;
            return Vector2.DistanceSquared(target, start + segment * t) <= DashContactRadius * DashContactRadius;
        }

        public static float TornadoRadius(float heightAboveBase, float progress) =>
            (.32f + heightAboveBase * .61f) * (.75f + progress * .25f);

        public static bool IsInsideTornado(Vector2 targetOffset, Vector2 direction, float targetHeight, float targetRadius = 0)
        {
            float height = targetHeight - TornadoBaseHeight;
            if (height < -targetRadius || height > TornadoHeight + targetRadius) return false;
            float distance = Vector2.Distance(targetOffset, direction * TornadoForwardOffset);
            if (height >= 0 && height <= TornadoHeight && distance <= TornadoRadius(height, 0)) return true;
            if (targetRadius <= 0) return false;

            var point = new Vector2(distance, height);
            var baseEdge = new Vector2(TornadoRadius(0, 0), 0);
            var topEdge = new Vector2(TornadoRadius(TornadoHeight, 0), TornadoHeight);
            var wall = topEdge - baseEdge;
            float along = Math.Max(0, Math.Min(1, Vector2.Dot(point - baseEdge, wall) / wall.LengthSquared()));
            var nearest = baseEdge + wall * along;
            if (height < 0 && distance < baseEdge.X) nearest = new Vector2(distance, 0);
            if (height > TornadoHeight && distance < topEdge.X) nearest = new Vector2(distance, TornadoHeight);
            return Vector2.DistanceSquared(point, nearest) <= targetRadius * targetRadius;
        }
    }

    public sealed class MikhailAnimationEvent
    {
        public string Name { get; }
        public int Frame { get; }
        public MikhailVfxKind Vfx { get; }
        public float Damage { get; }
        public float Posture { get; }
        public float Range { get; }
        public float Impulse { get; }
        public float HitStop { get; }

        public MikhailAnimationEvent(string clip, int frame, MikhailVfxKind vfx, float damage, float posture,
            float range, float impulse, float hitStop)
        {
            Name = clip;
            Frame = frame;
            Vfx = vfx;
            Damage = damage;
            Posture = posture;
            Range = range;
            Impulse = impulse;
            HitStop = hitStop;
        }
    }

    public sealed class MikhailDemoClip
    {
        public const int SampleRate = 60;
        public string Name { get; }
        public int Frames { get; }
        public float Duration => Frames / (float)SampleRate;
        public bool Loop { get; }
        public MikhailAnimationEvent Impact { get; }
        public MikhailDemoSkillId? Skill { get; }
        public string Title { get; }
        public float Cost { get; }
        public float Cooldown { get; }

        internal MikhailDemoClip(string name, int frames, bool loop = false, MikhailAnimationEvent impact = null,
            MikhailDemoSkillId? skill = null, string title = null, float cost = 0, float cooldown = 0)
        {
            Name = name;
            Frames = frames;
            Loop = loop;
            Impact = impact;
            Skill = skill;
            Title = title ?? name;
            Cost = cost;
            Cooldown = cooldown;
        }
    }

    public static class MikhailDemoCatalog
    {
        public const float CameraCutSeconds = 1.2f;
        public const float SilverSeconds = 10f;
        public static readonly IReadOnlyList<MikhailDemoClip> Clips = Array.AsReadOnly(new[]
        {
            new MikhailDemoClip("Idle", 120, true), new MikhailDemoClip("Walk", 54, true),
            new MikhailDemoClip("Run", 42, true), new MikhailDemoClip("Jump", 45),
            Action("Dash_Wind", 24, 4, MikhailVfxKind.WindDash, 0, 0, 0, 0, 0),
            Action("Attack_Light_1", 30, 12, MikhailVfxKind.BladeRibbon, 38, 14, 2.45f, .7f, .045f),
            Action("Attack_Light_2", 30, 11, MikhailVfxKind.BladeRibbon, 42, 16, 2.55f, .8f, .045f),
            Action("Attack_Light_3", 34, 15, MikhailVfxKind.BladeRibbon, 48, 19, 2.6f, 1, .055f),
            Action("Attack_Light_4", 40, 17, MikhailVfxKind.BladeRibbon, 65, 25, 2.8f, 2.4f, .07f),
            Action("Attack_Heavy", 52, 24, MikhailVfxKind.BladeRibbon, 92, 37, 2.8f, 3.5f, .1f),
            Action("Attack_Air", 38, 13, MikhailVfxKind.BladeRibbon, 62, 25, 2.8f, 1.6f, .075f),
            Action("Skill_PassoDoCaoDeCaca", 32, 6, MikhailVfxKind.WindDash, 45, 16, 2.8f, 1, .055f,
                MikhailDemoSkillId.PassoDoCaoDeCaca, "Passo do Cão-de-Caça", 10, 3),
            Action("Skill_LaminaDeVento", 45, 19, MikhailVfxKind.WindBlade, 80, 25, 9, 1.8f, .065f,
                MikhailDemoSkillId.LaminaDeVento, "Lâmina de Vento", 15, 4),
            Action("Skill_Wakaze", 50, 24, MikhailVfxKind.WakazeSphere, 108, 31, 10, 2.4f, .075f,
                MikhailDemoSkillId.Wakaze, "Wakaze", 17, 6),
            Action("Skill_CanhaoDeAura", 111, 27, MikhailVfxKind.AuraBeam, 180, 55, 16, 3.5f, .09f,
                MikhailDemoSkillId.CanhaoDeAura, "Canhão de Aura", 24, 9),
            Action("Skill_TornadoCinetico", 67, 30, MikhailVfxKind.KineticTornado, 145, 45, 5, 1.75f, .085f,
                MikhailDemoSkillId.TornadoCinetico, "Tornado Cinético", 20, 8),
            Action("Skill_FormaPrateada", 54, 26, MikhailVfxKind.SilverAura, 0, 0, 0, 0, 0,
                MikhailDemoSkillId.FormaPrateada, "Forma Prateada", 14, 18)
        });

        public static readonly IReadOnlyList<MikhailDemoClip> Skills =
            Array.AsReadOnly(Clips.Where(clip => clip.Skill.HasValue).ToArray());
        private static readonly Dictionary<string, MikhailDemoClip> ByName = Clips.ToDictionary(clip => clip.Name);
        public static MikhailDemoClip Find(string name) => ByName.TryGetValue(name, out var clip) ? clip : null;

        private static MikhailDemoClip Action(string name, int frames, int impact, MikhailVfxKind vfx,
            float damage, float posture, float range, float impulse, float hitStop,
            MikhailDemoSkillId? skill = null, string title = null, float cost = 0, float cooldown = 0) =>
            new MikhailDemoClip(name, frames, false,
                new MikhailAnimationEvent(name, impact, vfx, damage, posture, range, impulse, hitStop),
                skill, title, cost, cooldown);
    }

    public sealed class TrainingDamage
    {
        public float Amount { get; }
        public float Age { get; internal set; }
        internal TrainingDamage(float amount) => Amount = amount;
    }

    public sealed class TrainingDummyModel
    {
        public const float MaxHealth = 1000;
        public const float MaxPosture = 100;
        public const float DamageLabelSeconds = 1;
        private const float DpsWindow = 5;
        private const float ComboWindow = 2.5f;
        private readonly List<TrainingDamage> damage = new List<TrainingDamage>();
        private float comboTime;
        private float impulse;
        public IReadOnlyList<TrainingDamage> Damage => damage;
        public float Health { get; private set; } = MaxHealth;
        public float Posture { get; private set; } = MaxPosture;
        public float StaggerRemaining { get; private set; }
        public float HitStopRemaining { get; private set; }
        public int Combo { get; private set; }
        public float Dps => damage.Sum(hit => hit.Amount) / DpsWindow;
        public bool IsStaggered => StaggerRemaining > 0;

        public bool Hit(float amount, float posture, float knockback, float stop)
        {
            DifficultyTuning.CheckAmount(amount, nameof(amount));
            DifficultyTuning.CheckAmount(posture, nameof(posture));
            DifficultyTuning.CheckAmount(knockback, nameof(knockback));
            DifficultyTuning.CheckAmount(stop, nameof(stop));
            if (Health <= 0 || amount <= 0) return false;
            float dealt = Math.Min(amount, Health);
            Health -= dealt;
            if (!IsStaggered)
            {
                Posture = Math.Max(0, Posture - posture);
                if (Posture == 0) StaggerRemaining = 2;
            }
            HitStopRemaining = Math.Max(HitStopRemaining, stop);
            impulse += knockback;
            damage.Add(new TrainingDamage(dealt));
            Combo++;
            comboTime = ComboWindow;
            return true;
        }

        public float TakeKnockback()
        {
            float result = impulse;
            impulse = 0;
            return result;
        }

        public void Tick(float dt)
        {
            DifficultyTuning.CheckAmount(dt, nameof(dt));
            HitStopRemaining = Math.Max(0, HitStopRemaining - dt);
            if (IsStaggered)
            {
                StaggerRemaining = Math.Max(0, StaggerRemaining - dt);
                if (!IsStaggered) Posture = MaxPosture;
            }
            comboTime = Math.Max(0, comboTime - dt);
            if (comboTime == 0) Combo = 0;
            foreach (var hit in damage) hit.Age += dt;
            damage.RemoveAll(hit => hit.Age >= DpsWindow);
        }

        public void Reset()
        {
            Health = MaxHealth;
            Posture = MaxPosture;
            StaggerRemaining = HitStopRemaining = comboTime = impulse = 0;
            Combo = 0;
            damage.Clear();
        }
    }

    public sealed class MikhailDemoSession
    {
        private readonly float[] cooldowns = new float[MikhailDemoCatalog.Skills.Count];
        private bool dispatched;
        private float chainGrace;
        public CombatStateMachine Fighter { get; } = new CombatStateMachine(100, 100);
        public ComboSystem Combos { get; } = new ComboSystem();
        public TrainingDummyModel Dummy { get; } = new TrainingDummyModel();
        public MikhailDemoClip Active { get; private set; }
        public float CameraCutRemaining { get; private set; }
        public bool DarkenArena => CameraCutRemaining > 0;
        public float SilverRemaining { get; private set; }

        public MikhailDemoSession() => Combos.GainEnergy(Combos.MaxEnergy);

        public float Cooldown(MikhailDemoSkillId skill) => cooldowns[(int)skill];

        public MikhailDemoClip Attack(ComboInput input, bool air)
        {
            if (Active != null || !Fighter.IsFree) return null;
            if (Combos.Attack(input, air) == ComboStrike.None)
            {
                Combos.ResetChain();
                Combos.Attack(input, air);
            }
            string name = air ? "Attack_Air" : input == ComboInput.Heavy
                ? "Attack_Heavy" : $"Attack_Light_{Combos.LightCount}";
            return Begin(MikhailDemoCatalog.Find(name), air ? CombatState.AirCombo : CombatState.GroundCombo);
        }

        public MikhailDemoClip Dash()
        {
            if (Active != null || !Fighter.IsFree) return null;
            Combos.TryDashCancel();
            return Begin(MikhailDemoCatalog.Find("Dash_Wind"), CombatState.Dash);
        }

        public MikhailDemoClip UseSkill(MikhailDemoSkillId skill)
        {
            if ((int)skill < 0 || (int)skill >= cooldowns.Length || Active != null || !Fighter.IsFree ||
                Cooldown(skill) > 0) return null;
            var clip = MikhailDemoCatalog.Skills[(int)skill];
            if (!Combos.TrySpendEnergy(clip.Cost)) return null;
            cooldowns[(int)skill] = clip.Cooldown;
            return Begin(clip, skill == MikhailDemoSkillId.CanhaoDeAura ? CombatState.Ultimate : CombatState.Skill);
        }

        public MikhailAnimationEvent TriggerAnimationEvent(string eventName, bool targetInRange, out bool hit)
        {
            hit = false;
            var impact = Active?.Impact;
            if (impact == null || dispatched || impact.Name != eventName) return null;
            dispatched = true;
            if (impact.Vfx == MikhailVfxKind.AuraBeam) CameraCutRemaining = MikhailDemoCatalog.CameraCutSeconds;
            if (impact.Vfx == MikhailVfxKind.SilverAura) SilverRemaining = MikhailDemoCatalog.SilverSeconds;
            if (targetInRange && impact.Damage > 0)
                hit = Dummy.Hit(impact.Damage * (SilverRemaining > 0 ? 1.3f : 1), impact.Posture,
                    impact.Impulse, impact.HitStop);
            return impact;
        }

        public void FinishAction()
        {
            if (Active == null) return;
            Active = null;
            chainGrace = .55f;
            Fighter.FinishAction();
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            Fighter.Tick(seconds);
            Dummy.Tick(seconds);
            Combos.GainEnergy(11 * seconds);
            CameraCutRemaining = Math.Max(0, CameraCutRemaining - seconds);
            SilverRemaining = Math.Max(0, SilverRemaining - seconds);
            for (int i = 0; i < cooldowns.Length; i++) cooldowns[i] = Math.Max(0, cooldowns[i] - seconds);
            if (Active == null && chainGrace > 0)
            {
                chainGrace = Math.Max(0, chainGrace - seconds);
                if (chainGrace == 0) Combos.ResetChain();
            }
        }

        private MikhailDemoClip Begin(MikhailDemoClip clip, CombatState state)
        {
            Fighter.TryStartAction(state);
            dispatched = false;
            Active = clip;
            return clip;
        }
    }
}
