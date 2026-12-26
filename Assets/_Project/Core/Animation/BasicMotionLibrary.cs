using System;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

namespace VAT.Core.Animation
{
    public readonly struct HeroStrideProfile
    {
        public HeroStrideProfile(float lean, float knee, float free, float blade) =>
            (Lean, Knee, Free, Blade) = (lean, knee, free, blade);

        public float Lean { get; }
        public float Knee { get; }
        public float Free { get; }
        public float Blade { get; }
    }

    public sealed class MotionFrame
    {
        public MotionFrame(float phase) => Phase = phase;
        public float Phase { get; }
        public float HipHeight { get; internal set; }
        public float HipForward { get; internal set; }
        public bool IsEmpty => Angles.Count == 0 && HipHeight == 0 && HipForward == 0;
        public Dictionary<string, (float Pitch, float Twist, float Roll)> Angles { get; } = new();
    }

    public sealed class BasicMotionClip
    {
        internal BasicMotionClip(string name, float duration, float impact, float speed, bool hang,
            IReadOnlyList<MotionFrame> frames) =>
            (Name, Duration, Impact, Speed, Hang, Frames) = (name, duration, impact, speed, hang, frames);

        public string Name { get; }
        public float Duration { get; }
        public float Impact { get; }
        public float Speed { get; }
        public bool Hang { get; }
        public IReadOnlyList<MotionFrame> Frames { get; }
        public bool IsLoop => Speed > 0 || Name is "Idle" or "Guard_Loop";
    }

    public static class BasicMotionLibrary
    {
        public static IReadOnlyList<string> RequiredClips { get; } = Array.AsReadOnly(new[]
        {
            "Idle", "Walk", "Run", "Sprint", "Jump_Start", "Jump_Air", "Land",
            "Dash_Forward", "Dash_Side", "Dash_Back", "Attack_Light_1", "Attack_Light_2",
            "Attack_Light_3", "Attack_Light_4", "Attack_Heavy", "Attack_Air",
            "Guard_Loop", "Parry", "Hit_React", "Stagger", "Knockdown_Getup"
        });

        public static HeroStrideProfile ProfileFor(string heroId) => heroId?.ToLowerInvariant() switch
        {
            "mikhail" => new HeroStrideProfile(2, 1, .95f, 1),
            "shinkai" => new HeroStrideProfile(5, 1, .80f, .70f),
            "thomas" => new HeroStrideProfile(-2, 1.10f, 1.10f, 1.10f),
            _ => new HeroStrideProfile(0, 1, 1, 1)
        };

        public static MotionFrame ApplyHeroProfile(MotionFrame source, HeroStrideProfile profile, float speed)
        {
            var frame = new MotionFrame(source.Phase) { HipHeight = source.HipHeight, HipForward = source.HipForward };
            foreach (var item in source.Angles) frame.Angles.Add(item.Key, item.Value);
            float cycle = source.Phase * 2 * (float)Math.PI;
            float run = RunShare(speed), fast = Unit((speed - 5) / 3.5f);
            float sway = (float)Math.Sin(cycle), swing = (float)Math.Cos(cycle - .25f);
            float bend = Mix(3, Mix(11, 17, fast) + profile.Lean, run);
            frame.HipHeight += Mix(-.06f + .014f * (float)Math.Cos(2 * cycle),
                -.10f - .022f * (float)Math.Cos(2 * cycle), run);
            frame.Angles["hips"] = (bend * .6f, -sway * Mix(4, 7, run), 0);
            frame.Angles["chest"] = (bend * .4f, sway * Mix(7, 12, run), 0);
            frame.Angles["head"] = (-bend * .5f, 0, 0);
            frame.Angles["upL"] = (Mix(-24 * swing, -6 - Mix(32, 44, fast) * swing, run) * profile.Free, 0, 0);
            frame.Angles["upR"] = (Mix(9 * swing, -16 + 10 * swing, run) * profile.Blade, 0, 0);
            frame.Angles["foL"] = (-Mix(8 + 16 * Math.Max(0, -swing), 76 - 12 * swing, run), 0, 0);
            frame.Angles["foR"] = (-Mix(8 + 5 * Math.Max(0, swing), 18 + 6 * Math.Max(0, swing), run), 0, 0);
            return frame;
        }

        public static float Duty(float cycleLength) => Math.Min(.62f, .85f / cycleLength);

        public static (float Forward, float Height, float Pitch, bool Planted) FootAt(float phase,
            float speed, float duration, float knee)
        {
            phase -= (float)Math.Floor(phase);
            float length = speed * duration;
            float duty = Duty(length);
            float span = duty * length;
            float run = RunShare(speed);
            float front = span * Mix(.5f, .42f, run);
            if (phase <= duty) return (front - length * phase, 0, 0, true);
            float swing = (phase - duty) / (1 - duty);
            float ease = swing * swing * (3 - 2 * swing);
            float arch = (float)Math.Sin(Math.PI * swing);
            return (front - span + span * ease,
                arch * Mix(.09f, Mix(.32f, .50f, Unit((speed - 5) / 3.5f)) * knee, run),
                arch * Mix(26, 41, run) * (1 - 2 * swing), false);
        }

        public static IReadOnlyDictionary<string, BasicMotionClip> ParseMotionText(string text)
        {
            if (text == null) throw new ArgumentNullException(nameof(text));
            var result = new Dictionary<string, BasicMotionClip>(StringComparer.Ordinal);
            string name = null;
            float duration = 0, impact = -1, speed = 0;
            bool hang = false;
            var frames = new List<MotionFrame>();
            void Finish()
            {
                if (name == null) return;
                if (frames.Count < 2 || frames[0].Phase != 0 || frames[frames.Count - 1].Phase != 1 ||
                    result.ContainsKey(name)) throw new FormatException($"Quadros ou nome inválidos: {name}.");
                result.Add(name, new BasicMotionClip(name, duration, impact, speed, hang, frames.AsReadOnly()));
                frames = new List<MotionFrame>();
            }

            foreach (string raw in text.Split('\n'))
            {
                var line = raw.Split('#')[0].Trim();
                if (line.Length == 0) continue;
                var words = line.Split(new[] { ' ', '\t' }, StringSplitOptions.RemoveEmptyEntries);
                if (words[0] == "@")
                {
                    Finish();
                    if (words.Length < 4) throw new FormatException($"Cabeçalho inválido: {line}.");
                    name = words[1];
                    duration = Number(words[2]);
                    impact = words[3] == "-" ? -1 : Number(words[3]);
                    speed = 0;
                    hang = false;
                    if (duration <= 0 || (words[3] != "-" && (impact < 0 || impact > duration)))
                        throw new FormatException($"Duração ou impacto inválido: {name}.");
                    foreach (var option in words.Skip(4))
                    {
                        if (option == "hang" && !hang) hang = true;
                        else if (option.StartsWith("stride:", StringComparison.Ordinal) && speed == 0)
                        {
                            speed = Number(option.Substring(7));
                            if (speed <= 0) throw new FormatException($"Velocidade inválida: {name}.");
                        }
                        else throw new FormatException($"Opção inválida: {option}.");
                    }
                    continue;
                }
                float phase = Number(words[0]);
                if (name == null || phase < 0 || phase > 1 ||
                    (frames.Count > 0 && phase <= frames[frames.Count - 1].Phase))
                    throw new FormatException($"Tempo de quadro inválido: {line}.");
                var frame = new MotionFrame(phase);
                bool height = false, forward = false;
                foreach (var field in words.Skip(1))
                {
                    var pair = field.Split(':');
                    if (pair.Length != 2 || pair[0].Length == 0) throw new FormatException($"Pose inválida: {field}.");
                    if (pair[0] == "height" && !height)
                    {
                        frame.HipHeight = Number(pair[1]);
                        height = true;
                        continue;
                    }
                    if (pair[0] == "forward" && !forward)
                    {
                        frame.HipForward = Number(pair[1]);
                        forward = true;
                        continue;
                    }
                    var values = pair[1].Split(',');
                    if (values.Length != 3 || frame.Angles.ContainsKey(pair[0]) || pair[0] is "height" or "forward")
                        throw new FormatException($"Pose inválida: {field}.");
                    frame.Angles.Add(pair[0], (Number(values[0]), Number(values[1]), Number(values[2])));
                }
                frames.Add(frame);
            }
            Finish();
            return result;
        }

        public static IReadOnlyList<string> ValidateLibrary(IReadOnlyDictionary<string, BasicMotionClip> clips)
        {
            var errors = new List<string>();
            foreach (string name in RequiredClips)
            {
                if (!clips.TryGetValue(name, out var clip))
                {
                    errors.Add($"Clipe ausente: {name}.");
                    continue;
                }
                if (name == "Idle" && (clip.Hang || clip.Frames.Any(frame =>
                    frame.HipHeight >= 0 || !HasBentElbow(frame, "foR") || !HasBentElbow(frame, "foL"))))
                    errors.Add("Idle precisa manter a base baixa e os cotovelos flexionados.");
                if (name is "Walk" or "Run" or "Sprint")
                {
                    float duty = Duty(clip.Speed * clip.Duration);
                    var start = FootAt(0, clip.Speed, clip.Duration, 1);
                    var end = FootAt(duty, clip.Speed, clip.Duration, 1);
                    if (clip.Speed <= 0 || !start.Planted || !end.Planted ||
                        !HumanoidJointLimits.ValidateFootPlant(start.Forward, end.Forward, end.Height,
                            clip.Speed, duty * clip.Duration))
                        errors.Add($"Apoio dos pés inválido: {name}.");
                }
                foreach (var frame in clip.Frames)
                foreach (var wrist in frame.Angles.Where(item => item.Key is "haL" or "haR"))
                    if (!HumanoidJointLimits.ValidateWristAndGrip(wrist.Value.Pitch, wrist.Value.Twist, wrist.Value.Roll))
                        errors.Add($"Punho fora do limite: {name}, {frame.Phase}, {wrist.Key}.");
            }
            return errors;
        }

        private static bool HasBentElbow(MotionFrame frame, string joint) =>
            frame.Angles.TryGetValue(joint, out var angle) && angle.Pitch is <= -10 and >= -90;

        private static float Number(string text)
        {
            if (!float.TryParse(text, NumberStyles.Float, CultureInfo.InvariantCulture, out float value) ||
                float.IsNaN(value) || float.IsInfinity(value)) throw new FormatException($"Número inválido: {text}.");
            return value;
        }

        private static float Mix(float a, float b, float t) => a + (b - a) * t;
        private static float Unit(float value) => HumanoidJointLimits.Clamp(value, 0, 1);
        private static float RunShare(float speed) => Unit((speed - 2.4f) / 1.4f);
    }
}
