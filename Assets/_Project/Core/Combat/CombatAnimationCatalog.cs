using System;
using System.Collections.Generic;

namespace VAT.Core.Combat
{
    public sealed class AnimationClipInfo
    {
        internal AnimationClipInfo(string name, int frames, int contactFrame = 0, bool loop = false)
        {
            Name = name;
            Length = frames / CombatAnimationCatalog.FrameRate;
            Contact = contactFrame / CombatAnimationCatalog.FrameRate;
            Loop = loop;
        }

        public string Name { get; }
        public float Length { get; }
        /// <summary>Instante do impacto em segundos; zero quando o clipe não atinge ninguém.</summary>
        public float Contact { get; }
        public bool Loop { get; }
    }

    /// <summary>Qual clipe do esqueleto mestre toca em cada situação do combate.</summary>
    public static class CombatAnimationCatalog
    {
        public const float FrameRate = 30f;
        public const string Locomotion = "Locomotion";
        /// <summary>Instante do salto em que o personagem já deixou o chão.</summary>
        public const float AirborneOffset = 16 / FrameRate;
        // Velocidade do chão de cada clipe, em m/s, para um personagem de 1,80 m.
        public const float WalkSpeed = .96f;
        public const float RunSpeed = 2.7f;
        public const float NinjaRunSpeed = 4.07f;

        public static readonly AnimationClipInfo Idle = new AnimationClipInfo("Idle", 96, loop: true);
        public static readonly AnimationClipInfo IdleBreathing = new AnimationClipInfo("Idle_Breathing", 90, loop: true);
        public static readonly AnimationClipInfo CombatIdle = new AnimationClipInfo("Combat_Idle", 40, loop: true);
        public static readonly AnimationClipInfo Walk = new AnimationClipInfo("Walk", 32, loop: true);
        public static readonly AnimationClipInfo Run = new AnimationClipInfo("Run", 20, loop: true);
        public static readonly AnimationClipInfo NinjaRun = new AnimationClipInfo("Ninja_Run", 16, loop: true);
        public static readonly AnimationClipInfo Dash = new AnimationClipInfo("Dash", 24);
        public static readonly AnimationClipInfo Jump = new AnimationClipInfo("Jump", 48);
        public static readonly AnimationClipInfo Jab = new AnimationClipInfo("Punch_Jab", 18, 7);
        public static readonly AnimationClipInfo Cross = new AnimationClipInfo("Punch_Cross", 22, 9);
        public static readonly AnimationClipInfo Uppercut = new AnimationClipInfo("Uppercut", 28, 10);
        public static readonly AnimationClipInfo PalmStrike = new AnimationClipInfo("Palm_Strike", 32, 12);
        public static readonly AnimationClipInfo Roundhouse = new AnimationClipInfo("Kick_Roundhouse", 30, 11);
        public static readonly AnimationClipInfo HandSeals = new AnimationClipInfo("Hand_Seals", 76, 54);

        public static IReadOnlyList<AnimationClipInfo> All { get; } = Array.AsReadOnly(new[]
        {
            Idle, IdleBreathing, CombatIdle, Walk, Run, NinjaRun, Dash, Jump, Jab, Cross, Uppercut, PalmStrike,
            Roundhouse, HandSeals
        });

        public static bool IsAction(CombatState state) =>
            state == CombatState.Dash || state == CombatState.Dodge || state == CombatState.GroundCombo ||
            state == CombatState.AirCombo || state == CombatState.Skill || state == CombatState.Ultimate;

        /// <summary>Clipe de uma ação recém-iniciada; nulo quando o estado não é uma ação.</summary>
        public static AnimationClipInfo ForAction(CombatState state, ComboStrike strike, int lightCount)
        {
            if (!IsAction(state)) return null;
            if (state == CombatState.Dash || state == CombatState.Dodge) return Dash;
            if (state == CombatState.Skill) return PalmStrike;
            if (state == CombatState.Ultimate) return HandSeals;
            switch (strike)
            {
                case ComboStrike.Light:
                case ComboStrike.AirLight:
                    return lightCount % 2 == 0 ? Cross : Jab;
                case ComboStrike.Heavy: return Cross;
                case ComboStrike.GuardBreak:
                case ComboStrike.Finisher:
                    return PalmStrike;
                case ComboStrike.Launcher: return Uppercut;
                case ComboStrike.Knockback:
                case ComboStrike.AirSlam:
                    return Roundhouse;
                default: return null;
            }
        }

        /// <summary>Postura parada ou no ar. Hitstun e queda não têm clipe próprio e ficam na guarda.</summary>
        public static AnimationClipInfo ForStance(CombatState state, bool airborne)
        {
            if (state == CombatState.Guard || state == CombatState.PerfectParry) return IdleBreathing;
            if (airborne && (state == CombatState.Idle || state == CombatState.Move)) return Jump;
            return CombatIdle;
        }

        /// <summary>Velocidade de reprodução para o clipe caber na janela de recuperação.</summary>
        public static float Rate(AnimationClipInfo clip, float window) =>
            window > 0 ? clip.Length / window : 1;
    }
}
