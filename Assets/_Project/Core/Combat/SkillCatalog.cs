using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.Combat
{
    public enum SkillEffect { Strike, Lunge, Projectile, Burst, Launch, Mark, Disarm, Mobility, BreakGuard }

    public sealed class SkillDefinition
    {
        internal SkillDefinition(string id, string name, ElementType element, SkillEffect effect, float damage,
            float energy, float cooldown, float range, float recovery)
        {
            Id = id;
            Name = name;
            Element = element;
            Effect = effect;
            Damage = damage;
            EnergyCost = energy;
            CooldownSeconds = cooldown;
            Range = range;
            RecoverySeconds = recovery;
        }

        public string Id { get; }
        public string Name { get; }
        public ElementType Element { get; }
        public SkillEffect Effect { get; }
        public float Damage { get; }
        public float EnergyCost { get; }
        public float CooldownSeconds { get; }
        public float Range { get; }
        public float RecoverySeconds { get; }
    }

    public sealed class UltimateDefinition
    {
        internal UltimateDefinition(string id, string name, ElementType element, float damage,
            bool closeUp = false, bool team = false)
        {
            Id = id;
            Name = name;
            Element = element;
            Damage = damage;
            UsesCloseUp = closeUp;
            IsTeamResonance = team;
        }

        public string Id { get; }
        public string Name { get; }
        public ElementType Element { get; }
        public float Damage { get; }
        public float Range => 12;
        public float CutsceneSeconds => DifficultyTuning.UltimateCutsceneSeconds;
        public bool CanSkipCutscene => true;
        public bool UsesCloseUp { get; }
        public bool IsTeamResonance { get; }
    }

    public sealed class TransformationDefinition
    {
        internal TransformationDefinition(string id, string name, ElementType element, float damage,
            float speed, float duration, float drain)
        {
            Id = id;
            Name = name;
            Element = element;
            DamageMultiplier = damage;
            SpeedMultiplier = speed;
            DurationSeconds = duration;
            EnergyDrainPerSecond = drain;
        }

        public string Id { get; }
        public string Name { get; }
        public ElementType Element { get; }
        public float DamageMultiplier { get; }
        public float SpeedMultiplier { get; }
        public float DurationSeconds { get; }
        public float EnergyDrainPerSecond { get; }
        public float EnergyCost => 20;
    }

    public sealed class CharacterKit
    {
        internal CharacterKit(string id, SkillDefinition[] skills, UltimateDefinition[] ultimates,
            params TransformationDefinition[] forms)
        {
            Id = id;
            Skills = Array.AsReadOnly(skills);
            Ultimates = Array.AsReadOnly(ultimates);
            Transformations = Array.AsReadOnly(forms);
        }

        public string Id { get; }
        public IReadOnlyList<SkillDefinition> Skills { get; }
        public IReadOnlyList<UltimateDefinition> Ultimates { get; }
        public IReadOnlyList<TransformationDefinition> Transformations { get; }
    }

    public sealed class SkillCatalog
    {
        private readonly Dictionary<string, CharacterKit> byId;

        private SkillCatalog(params CharacterKit[] kits)
        {
            Kits = Array.AsReadOnly(kits);
            byId = kits.ToDictionary(kit => kit.Id, StringComparer.OrdinalIgnoreCase);
        }

        public IReadOnlyList<CharacterKit> Kits { get; }
        public CharacterKit FindKit(string id) => id != null && byId.TryGetValue(id, out var kit) ? kit : null;

        public static SkillCatalog CreateDefault()
        {
            const ElementType thunder = ElementType.Thunder, shadow = ElementType.Shadow,
                fire = ElementType.Fire, wind = ElementType.Wind, light = ElementType.Light;
            var team = new UltimateDefinition("cataclismo", "Cataclismo", ElementType.None, 90, team: true);
            return new SkillCatalog(
                new CharacterKit("shinkai", new[]
                {
                    new SkillDefinition("raijin", "Raijin", thunder, SkillEffect.Lunge, 24, 18, 2.5f, 7, .32f),
                    new SkillDefinition("indra", "Indra", thunder, SkillEffect.Burst, 33, 28, 5, 5, .5f),
                    new SkillDefinition("tsukuyomi", "Tsukuyomi", shadow, SkillEffect.Mark, 16, 22, 5, 8, .42f),
                    new SkillDefinition("punho-do-dragao", "Punho do Dragão", thunder, SkillEffect.Launch, 29, 25, 4, 3, .4f),
                    new SkillDefinition("kai", "Kai", shadow, SkillEffect.BreakGuard, 19, 20, 4, 3.5f, .38f),
                }, new[] { new UltimateDefinition("canhao-de-raios", "Canhão de raios", thunder, 65), team },
                    new TransformationDefinition("demonio", "Forma demoníaca", shadow, 1.35f, 1.12f, 14, 4),
                    new TransformationDefinition("dourada", "Forma dourada", thunder, 1.25f, 1.25f, 16, 3)),
                new CharacterKit("thomas", new[]
                {
                    new SkillDefinition("raijin-issen", "Raijin (Hekireki Issen)", thunder, SkillEffect.Lunge, 26, 18, 2.5f, 7.5f, .34f),
                    new SkillDefinition("enbu", "Enbu", fire, SkillEffect.Burst, 29, 24, 4, 4, .46f),
                    new SkillDefinition("exzeram", "Exzeram", thunder, SkillEffect.Projectile, 22, 17, 3, 9, .36f),
                    new SkillDefinition("disarmare", "Disarmare", thunder, SkillEffect.Disarm, 12, 20, 5, 8, .4f),
                    new SkillDefinition("clymutare", "Clymutare", fire, SkillEffect.Projectile, 31, 27, 5, 10, .48f),
                }, new[] { new UltimateDefinition("disparo-do-orgulho", "Disparo do Orgulho", thunder, 68, closeUp: true), team },
                    new TransformationDefinition("dourado", "Despertar dourado", thunder, 1.23f, 1.23f, 16, 3),
                    new TransformationDefinition("fornalha", "Fornalha humana", fire, 1.4f, 1.05f, 13, 5),
                    new TransformationDefinition("miguel", "Miguel no corpo de Thomas", thunder, 1.3f, 1.15f, 15, 4)),
                new CharacterKit("mikhail", new[]
                {
                    new SkillDefinition("eakatta", "Eakatta", light, SkillEffect.Projectile, 25, 19, 3, 10, .35f),
                    new SkillDefinition("fuhake", "Fūhaku: Lâmina de Vendaval", wind, SkillEffect.Projectile, 28, 23, 4, 8, .41f),
                    new SkillDefinition("kumoze", "Kumoze: Marca da Nuvem", wind, SkillEffect.Mark, 14, 20, 4.5f, 7, .35f),
                    new SkillDefinition("wakaze", "Wakaze", wind, SkillEffect.Launch, 23, 23, 4, 4.5f, .4f),
                    new SkillDefinition("andar-celeste", "Andar Celeste", wind, SkillEffect.Mobility, 0, 15, 3, 0, .3f),
                }, new[] { team },
                    new TransformationDefinition("armadura-prateada", "Forma de armadura de luz prateada", light, 1.25f, 1.12f, 16, 3),
                    new TransformationDefinition("campo-de-vento", "Despertar do campo de vento", wind, 1.2f, 1.32f, 15, 4)),
                new CharacterKit("kaiser", new[]
                {
                    new SkillDefinition("leao-de-fogo", "Leão de fogo", fire, SkillEffect.Projectile, 35, 26, 4.5f, 10, .47f),
                }, new[] { team },
                    new TransformationDefinition("chamas", "Despertar das chamas", fire, 1.38f, 1.12f, 16, 4)));
        }
    }

    public sealed class SkillLoadoutRuntime
    {
        private readonly Dictionary<string, float> readyAt = new Dictionary<string, float>(StringComparer.Ordinal);
        private float elapsed;
        private float formRemaining;

        public SkillLoadoutRuntime(CharacterKit kit, ComboSystem combo)
        {
            Kit = kit ?? throw new ArgumentNullException(nameof(kit));
            Combo = combo ?? throw new ArgumentNullException(nameof(combo));
        }

        public CharacterKit Kit { get; }
        internal ComboSystem Combo { get; }
        public UltimateDefinition ActiveUltimate { get; private set; }
        public TransformationDefinition ActiveTransformation { get; private set; }
        public float CutsceneRemaining { get; private set; }
        public float DamageMultiplier => ActiveTransformation?.DamageMultiplier ?? 1;
        public float SpeedMultiplier => ActiveTransformation?.SpeedMultiplier ?? 1;

        public float CooldownRemaining(string id) => id != null && readyAt.TryGetValue(id, out var time)
            ? Math.Max(0, time - elapsed) : 0;

        public bool CanUseSkill(string id) => FindSkill(id) is SkillDefinition skill &&
            ActiveUltimate == null && CooldownRemaining(id) == 0 && Combo.Energy >= skill.EnergyCost;

        public bool TryUseSkill(string id, out SkillDefinition skill)
        {
            skill = null;
            if (!CanUseSkill(id)) return false;
            skill = FindSkill(id);
            Combo.TrySpendEnergy(skill.EnergyCost);
            readyAt[id] = elapsed + skill.CooldownSeconds;
            return true;
        }

        public bool CanUseUltimate(string id) => FindUltimate(id) is UltimateDefinition ultimate &&
            !ultimate.IsTeamResonance && ActiveUltimate == null && Combo.CanUseUltimate;

        public bool TryUseUltimate(string id, out UltimateDefinition ultimate)
        {
            ultimate = null;
            if (!CanUseUltimate(id)) return false;
            Combo.TryUltimate();
            ultimate = StartUltimate(id);
            return true;
        }

        internal UltimateDefinition StartUltimate(string id)
        {
            ActiveUltimate = FindUltimate(id);
            CutsceneRemaining = ActiveUltimate.CutsceneSeconds;
            return ActiveUltimate;
        }

        public bool SkipUltimateCutscene()
        {
            if (ActiveUltimate?.CanSkipCutscene != true) return false;
            CancelUltimate();
            return true;
        }

        public void CancelUltimate()
        {
            ActiveUltimate = null;
            CutsceneRemaining = 0;
        }

        public bool TryTransform(string id)
        {
            if (ActiveTransformation != null || ActiveUltimate != null) return false;
            var form = Kit.Transformations.FirstOrDefault(item => item.Id == id);
            if (form == null || !Combo.TrySpendEnergy(form.EnergyCost)) return false;
            ActiveTransformation = form;
            formRemaining = form.DurationSeconds;
            return true;
        }

        public void Tick(float seconds)
        {
            DifficultyTuning.CheckAmount(seconds, nameof(seconds));
            elapsed += seconds;
            if (ActiveUltimate != null)
            {
                CutsceneRemaining = Math.Max(0, CutsceneRemaining - seconds);
                if (CutsceneRemaining == 0) CancelUltimate();
            }

            if (ActiveTransformation == null) return;
            var spent = Math.Min(seconds, formRemaining) * ActiveTransformation.EnergyDrainPerSecond;
            Combo.TryDrainEnergy(Math.Min(spent, Combo.Energy));
            formRemaining = Math.Max(0, formRemaining - seconds);
            if (formRemaining == 0 || Combo.Energy == 0) ActiveTransformation = null;
        }

        private SkillDefinition FindSkill(string id) => Kit.Skills.FirstOrDefault(item => item.Id == id);
        internal UltimateDefinition FindUltimate(string id) => Kit.Ultimates.FirstOrDefault(item => item.Id == id);
    }
}
