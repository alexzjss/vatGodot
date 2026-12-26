using System;
using System.Collections.Generic;
using System.Numerics;

namespace VAT.Core.Rigging
{
    public readonly struct AngleRange
    {
        public AngleRange(float min, float max)
        {
            Min = min;
            Max = max;
        }

        public float Min { get; }
        public float Max { get; }

        public bool Contains(float value, float tolerance = 0) =>
            value >= Min - tolerance && value <= Max + tolerance;

        /// <summary>Limite mais próximo no círculo; valores não finitos viram o repouso.</summary>
        public float Clamp(float value)
        {
            if (float.IsNaN(value) || float.IsInfinity(value)) value = 0;
            if (Contains(value)) return value;
            return Gap(value, Min) <= Gap(value, Max) ? Min : Max;
        }

        private static float Gap(float a, float b)
        {
            var difference = Math.Abs(a - b) % 360;
            return Math.Min(difference, 360 - difference);
        }
    }

    /// <summary>
    /// Ângulos em graus relativos à T-pose. Pitch: flexão(+)/extensão(−). Yaw: abdução/elevação(+)/adução(−).
    /// Roll: torção axial, rotação interna/pronação(+). O sentido é o mesmo dos dois lados.
    /// </summary>
    public readonly struct JointAngles
    {
        public JointAngles(float pitch, float yaw, float roll)
        {
            Pitch = pitch;
            Yaw = yaw;
            Roll = roll;
        }

        public float Pitch { get; }
        public float Yaw { get; }
        public float Roll { get; }

        public override string ToString() => $"pitch {Pitch:0.#}°, yaw {Yaw:0.#}°, roll {Roll:0.#}°";
    }

    public sealed class JointLimit
    {
        internal JointLimit(float pitchMin, float pitchMax, float yawMin, float yawMax, float rollMin, float rollMax)
        {
            Pitch = new AngleRange(pitchMin, pitchMax);
            Yaw = new AngleRange(yawMin, yawMax);
            Roll = new AngleRange(rollMin, rollMax);
        }

        public AngleRange Pitch { get; }
        public AngleRange Yaw { get; }
        public AngleRange Roll { get; }

        public bool Allows(JointAngles angles, float tolerance = .01f) =>
            Pitch.Contains(angles.Pitch, tolerance) && Yaw.Contains(angles.Yaw, tolerance) &&
            Roll.Contains(angles.Roll, tolerance);

        public JointAngles Clamp(JointAngles angles) =>
            new JointAngles(Pitch.Clamp(angles.Pitch), Yaw.Clamp(angles.Yaw), Roll.Clamp(angles.Roll));
    }

    /// <summary>Eixos de rotação no espaço do personagem em repouso.</summary>
    public readonly struct JointFrame
    {
        internal JointFrame(Vector3 direction, Vector3 flexTarget, Vector3 abductTarget, Vector3 twistFrom,
            Vector3 twistTo)
        {
            Direction = direction;
            PitchAxis = Vector3.Cross(direction, flexTarget);
            YawAxis = Vector3.Cross(direction, abductTarget);
            RollSign = Vector3.Dot(Vector3.Cross(twistFrom, twistTo), direction) > 0 ? 1 : -1;
        }

        public Vector3 Direction { get; }
        public Vector3 PitchAxis { get; }
        public Vector3 YawAxis { get; }
        public float RollSign { get; }
        public Vector3 RollAxis => Direction * RollSign;
    }

    public static class AnatomicalJointLimits
    {
        private const float Degrees = (float)(180 / Math.PI);
        private static readonly Dictionary<string, JointLimit> Limits = BuildLimits();
        private static readonly Dictionary<string, JointFrame> Frames = BuildFrames();

        /// <summary>False para raiz, quadril (movimento livre) e nomes desconhecidos.</summary>
        public static bool TryGet(string bone, out JointLimit limit) => Limits.TryGetValue(bone ?? "", out limit);

        public static JointLimit Limit(string bone) =>
            TryGet(bone, out var limit) ? limit : throw new ArgumentException($"Articulação sem limite: {bone}");

        public static JointFrame Frame(string bone) =>
            Frames.TryGetValue(bone, out var frame) ? frame : throw new ArgumentException($"Articulação sem eixos: {bone}");

        /// <summary>Rotação delta (swing * torção) no espaço do personagem.</summary>
        public static Quaternion Compose(string bone, JointAngles angles)
        {
            var frame = Frame(bone);
            var swing = frame.PitchAxis * angles.Pitch + frame.YawAxis * angles.Yaw;
            var size = swing.Length();
            var rotation = size > 1e-6f
                ? Quaternion.CreateFromAxisAngle(swing / size, size / Degrees)
                : Quaternion.Identity;
            return rotation * Quaternion.CreateFromAxisAngle(frame.RollAxis, angles.Roll / Degrees);
        }

        public static JointAngles Decompose(string bone, Quaternion delta)
        {
            var frame = Frame(bone);
            Split(Quaternion.Normalize(delta), frame.Direction, out var swing, out var twist);
            var vector = new Vector3(swing.X, swing.Y, swing.Z);
            var size = vector.Length();
            if (size > 1e-7f) vector *= 2 * (float)Math.Atan2(size, swing.W) * Degrees / size;
            var roll = 2 * (float)Math.Atan2(Vector3.Dot(new Vector3(twist.X, twist.Y, twist.Z), frame.Direction),
                twist.W) * Degrees;
            if (roll > 180) roll -= 360;
            else if (roll < -180) roll += 360;
            return new JointAngles(Vector3.Dot(vector, frame.PitchAxis), Vector3.Dot(vector, frame.YawAxis),
                roll * frame.RollSign);
        }

        /// <summary>Limita a rotação; retorna true se ela era impossível (ou não finita).</summary>
        public static bool ClampRotation(string bone, Quaternion delta, out Quaternion result)
        {
            result = delta;
            if (!IsFinite(delta))
            {
                result = Quaternion.Identity;
                return true;
            }
            if (!TryGet(bone, out var limit)) return false;
            var angles = Decompose(bone, delta);
            if (limit.Allows(angles, .05f)) return false;
            result = Compose(bone, limit.Clamp(angles));
            return true;
        }

        /// <summary>
        /// O punho não gira sobre o próprio eixo: a torção pedida na mão passa para o antebraço
        /// (pronação/supinação), mantendo a orientação da mão enquanto couber no limite.
        /// </summary>
        public static void TransferHandTwist(string side, ref Quaternion lowerArm, ref Quaternion hand)
        {
            if (!IsFinite(lowerArm) || !IsFinite(hand)) return;
            Split(Quaternion.Normalize(hand), Frame("Hand_" + side).Direction, out var swing, out var twist);
            lowerArm = Quaternion.Normalize(lowerArm * twist);
            hand = Quaternion.Normalize(Quaternion.Conjugate(twist) * swing * twist);
        }

        /// <summary>Articulações fora do limite em uma pose dada por ângulos.</summary>
        public static IReadOnlyList<string> Violations(IReadOnlyDictionary<string, JointAngles> pose)
        {
            var result = new List<string>();
            foreach (var entry in pose)
                if (TryGet(entry.Key, out var limit) && !limit.Allows(entry.Value))
                    result.Add(entry.Key);
            return result;
        }

        public static Dictionary<string, JointAngles> ClampPose(IReadOnlyDictionary<string, JointAngles> pose)
        {
            var result = new Dictionary<string, JointAngles>();
            foreach (var entry in pose)
                result[entry.Key] = TryGet(entry.Key, out var limit) ? limit.Clamp(entry.Value) : entry.Value;
            return result;
        }

        /// <summary>Menor rotação que leva a direção <paramref name="from"/> até <paramref name="to"/>.</summary>
        public static Quaternion FromToRotation(Vector3 from, Vector3 to)
        {
            from = Vector3.Normalize(from);
            to = Vector3.Normalize(to);
            var dot = Vector3.Dot(from, to);
            if (dot < -.99999f)
            {
                var axis = Vector3.Cross(Math.Abs(from.X) < .9f ? Vector3.UnitX : Vector3.UnitY, from);
                return Quaternion.CreateFromAxisAngle(Vector3.Normalize(axis), (float)Math.PI);
            }
            var cross = Vector3.Cross(from, to);
            return Quaternion.Normalize(new Quaternion(cross, 1 + dot));
        }

        public static bool IsFinite(Quaternion q)
        {
            var sum = q.X * q.X + q.Y * q.Y + q.Z * q.Z + q.W * q.W;
            return !float.IsNaN(sum) && !float.IsInfinity(sum) && sum > 1e-8f;
        }

        private static void Split(Quaternion q, Vector3 axis, out Quaternion swing, out Quaternion twist)
        {
            var projection = Vector3.Dot(new Vector3(q.X, q.Y, q.Z), axis);
            var norm = (float)Math.Sqrt(projection * projection + q.W * q.W);
            twist = norm < 1e-6f
                ? Quaternion.Identity
                : new Quaternion(axis * (projection / norm), q.W / norm);
            swing = q * Quaternion.Conjugate(twist);
            if (swing.W < 0) swing = Quaternion.Negate(swing);
        }

        private static Dictionary<string, JointLimit> BuildLimits()
        {
            var table = new Dictionary<string, JointLimit>
            {
                ["Spine"] = new JointLimit(-10, 35, -20, 20, -15, 15),
                ["Chest"] = new JointLimit(-10, 20, -15, 15, -20, 20),
                ["UpperChest"] = new JointLimit(-10, 15, -10, 10, -15, 15),
                ["Neck"] = new JointLimit(-35, 35, -25, 25, -40, 40),
                ["Head"] = new JointLimit(-25, 25, -20, 20, -35, 35),
                ["Jaw"] = new JointLimit(0, 30, -8, 8, 0, 0),
                ["Eye"] = new JointLimit(-30, 30, -35, 35, 0, 0),
                ["Shoulder"] = new JointLimit(-20, 25, -10, 35, -10, 10),
                ["UpperArm"] = new JointLimit(-50, 135, -100, 95, -90, 90),
                ["UpperArmTwist"] = new JointLimit(0, 0, 0, 0, -90, 90),
                ["LowerArm"] = new JointLimit(0, 145, 0, 0, -85, 85),
                ["LowerArmTwist"] = new JointLimit(0, 0, 0, 0, -85, 85),
                ["Hand"] = new JointLimit(-70, 80, -35, 20, 0, 0),
                ["ThumbProximal"] = new JointLimit(-15, 50, -20, 50, -15, 15),
                ["ThumbIntermediate"] = new JointLimit(-5, 60, 0, 0, 0, 0),
                ["ThumbDistal"] = new JointLimit(-10, 80, 0, 0, 0, 0),
                ["UpperLeg"] = new JointLimit(-20, 125, -30, 45, -45, 45),
                ["LowerLeg"] = new JointLimit(0, 150, 0, 0, 0, 0),
                ["Foot"] = new JointLimit(-50, 25, -20, 20, -20, 35),
                ["Toes"] = new JointLimit(-30, 65, 0, 0, 0, 0),
            };
            foreach (var finger in new[] { "Index", "Middle", "Ring", "Little" })
            {
                table[finger + "Proximal"] = new JointLimit(-20, 90, -15, 15, 0, 0);
                table[finger + "Intermediate"] = new JointLimit(0, 105, 0, 0, 0, 0);
                table[finger + "Distal"] = new JointLimit(-5, 80, 0, 0, 0, 0);
            }
            var byBone = new Dictionary<string, JointLimit>(StringComparer.Ordinal);
            foreach (var bone in HumanoidSkeletonSpec.Bones)
                if (table.TryGetValue(bone.Name.Split('_')[0], out var limit))
                    byBone.Add(bone.Name, limit);
            return byBone;
        }

        private static Dictionary<string, JointFrame> BuildFrames()
        {
            var map = new Dictionary<string, JointFrame>(StringComparer.Ordinal);
            foreach (var bone in HumanoidSkeletonSpec.Bones)
                if (Limits.ContainsKey(bone.Name))
                    map.Add(bone.Name, BuildFrame(bone.Name));
            return map;
        }

        // Escritos para o lado esquerdo (−X); o direito espelha X.
        private static JointFrame BuildFrame(string name)
        {
            var split = name.Split('_');
            var part = split[0];
            Vector3 x = Vector3.UnitX, y = Vector3.UnitY, z = Vector3.UnitZ;

            JointFrame F(Vector3 d, Vector3 t, Vector3 a, Vector3 from, Vector3 to)
            {
                Vector3 Side(Vector3 v) =>
                    split.Length > 1 && split[1] == "R" ? new Vector3(-v.X, v.Y, v.Z) : v;
                return new JointFrame(Side(d), Side(t), Side(a), Side(from), Side(to));
            }

            Vector3 Orthogonal(Vector3 v, params Vector3[] axes)
            {
                foreach (var axis in axes) v -= axis * Vector3.Dot(v, axis);
                return Vector3.Normalize(v);
            }

            if (part.StartsWith("Thumb", StringComparison.Ordinal))
            {
                var d = Vector3.Normalize(new Vector3(-.70f, -.20f, .69f));
                var t = Orthogonal(new Vector3(.6f, -.6f, -.4f), d);
                var a = Orthogonal(z, d, t);
                return F(d, t, a, t, a);
            }
            switch (part)
            {
                case "Spine":
                case "Chest":
                case "UpperChest":
                case "Neck":
                case "Head":
                    return F(y, z, -x, z, -x);
                case "Shoulder":
                case "UpperArm":
                case "UpperArmTwist":
                case "LowerArm":
                case "LowerArmTwist":
                    return F(-x, z, y, z, -y);
                case "UpperLeg":
                    return F(-y, z, -x, z, x);
                case "LowerLeg":
                    return F(-y, -z, -x, z, x);
                case "Foot":
                {
                    var d = Vector3.Normalize(new Vector3(0, -.35f, .94f));
                    return F(d, Orthogonal(y, d), -x, Orthogonal(-y, d), x);
                }
                case "Toes":
                    return F(z, y, -x, -y, x);
                case "Jaw":
                {
                    var d = Vector3.Normalize(new Vector3(0, -.54f, .84f));
                    return F(d, Orthogonal(-y, d), -x, Orthogonal(-y, d), -x);
                }
                case "Eye":
                    return F(z, y, -x, y, -x);
                default:
                    return F(-x, -y, z, z, -y);
            }
        }
    }
}
