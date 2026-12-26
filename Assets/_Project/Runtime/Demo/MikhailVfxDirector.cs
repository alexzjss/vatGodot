using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Demo
{
    public sealed class MikhailVfxDirector : MonoBehaviour
    {
        private sealed class Effect
        {
            public GameObject Root;
            public MikhailVfxKind Kind;
            public LineRenderer[] Lines;
            public Vector3 Origin, Forward;
            public float Age, Duration, Range;
        }

        private readonly List<Effect> effects = new List<Effect>();
        private readonly List<Vector3> edge = new List<Vector3>();
        private Material wind;
        private MikhailHumanoidRig rig;
        private LineRenderer blade;
        private float bladeTime;

        public void Bind(Shader shader, MikhailHumanoidRig source)
        {
            rig = source;
            wind = new Material(shader) { name = "Vento • material da demo" };
            wind.SetColor("_BaseColor", Color.white);
            wind.SetColor("_CoreColor", new Color(.56f, .90f, .83f));
            wind.SetFloat("_CoreStrength", .55f);
            wind.SetFloat("_EndFade", .08f);
            blade = Line(transform, .15f, new Color(.43f, .92f, .77f, .9f));
        }

        public void Dispatch(MikhailAnimationEvent impact, Vector3 origin, Vector3 forward)
        {
            if (impact.Vfx == MikhailVfxKind.BladeRibbon)
            {
                bladeTime = .23f;
                return;
            }

            if (impact.Vfx == MikhailVfxKind.SilverAura)
                origin = rig.transform.position + Vector3.up * .65f;

            float duration;
            int strands;
            float width;
            switch (impact.Vfx)
            {
                case MikhailVfxKind.AuraBeam: duration = MikhailDemoCatalog.CameraCutSeconds; strands = 7; width = .11f; break;
                case MikhailVfxKind.KineticTornado: duration = 1.2f; strands = 8; width = .19f; break;
                case MikhailVfxKind.WakazeSphere: duration = .64f; strands = 6; width = .085f; break;
                case MikhailVfxKind.SilverAura: duration = MikhailDemoCatalog.SilverSeconds; strands = 3; width = .047f; break;
                case MikhailVfxKind.WindBlade: duration = .52f; strands = 4; width = .13f; break;
                default: duration = .42f; strands = 5; width = .085f; break;
            }
            var root = MikhailHumanoidRig.Anchor(impact.Vfx.ToString(), transform, Vector3.zero);
            Color color = impact.Vfx == MikhailVfxKind.SilverAura ? new Color(.82f, .92f, 1, .44f)
                : new Color(.39f, .91f, .71f, .70f);
            var effect = new Effect
            {
                Root = root.gameObject, Kind = impact.Vfx, Origin = origin, Forward = forward,
                Range = impact.Range, Duration = duration, Lines = new LineRenderer[strands]
            };
            for (int i = 0; i < strands; i++)
                effect.Lines[i] = Line(root, width * (i == 0 && impact.Vfx == MikhailVfxKind.AuraBeam ? 4 : 1), color);
            effects.Add(effect);
            Draw(effect);
        }

        public void Clear()
        {
            foreach (var effect in effects) Destroy(effect.Root);
            effects.Clear();
            if (blade) blade.positionCount = 0;
            bladeTime = 0;
            edge.Clear();
        }

        private LineRenderer Line(Transform parent, float width, Color color)
        {
            var line = MikhailHumanoidRig.Anchor("Fita de vento", parent, Vector3.zero).gameObject.AddComponent<LineRenderer>();
            line.sharedMaterial = wind;
            line.useWorldSpace = true;
            line.widthCurve = AnimationCurve.Linear(0, 1, 1, .09f);
            line.widthMultiplier = width;
            line.startColor = color;
            line.endColor = new Color(color.r, color.g, color.b, color.a * .15f);
            line.shadowCastingMode = UnityEngine.Rendering.ShadowCastingMode.Off;
            line.receiveShadows = false;
            line.positionCount = 0;
            return line;
        }

        private void LateUpdate()
        {
            if (!rig) return;
            float dt = Time.unscaledDeltaTime;
            edge.Insert(0, Vector3.Lerp(rig.BladeRoot, rig.BladeTip, .86f));
            if (edge.Count > 13) edge.RemoveAt(13);
            bladeTime -= dt;
            blade.positionCount = bladeTime > 0 ? edge.Count : 0;
            if (bladeTime > 0)
            {
                blade.widthMultiplier = .18f * Mathf.Clamp01(bladeTime * 9);
                for (int i = 0; i < edge.Count; i++) blade.SetPosition(i, edge[i]);
            }
            for (int i = effects.Count - 1; i >= 0; i--)
            {
                var effect = effects[i];
                effect.Age += dt;
                if (effect.Age >= effect.Duration)
                {
                    Destroy(effect.Root);
                    effects.RemoveAt(i);
                }
                else Draw(effect);
            }
        }

        private void Draw(Effect effect)
        {
            const int count = 35;
            float f = effect.Age / effect.Duration;
            var up = Vector3.up;
            var side = Vector3.Cross(up, effect.Forward).normalized;
            float life = Mathf.Clamp01((1 - f) * 3);
            for (int i = 0; i < effect.Lines.Length; i++)
            {
                var line = effect.Lines[i];
                line.positionCount = count;
                var color = line.startColor;
                color.a = life * (effect.Kind == MikhailVfxKind.SilverAura ? .48f : .83f);
                line.startColor = color;
                line.endColor = new Color(color.r, color.g, color.b, color.a * .30f);
                for (int j = 0; j < count; j++)
                {
                    float t = j / (float)(count - 1);
                    float spin = t * Mathf.PI * 2 + i * 1.77f - effect.Age * 11;
                    Vector3 pos;
                    switch (effect.Kind)
                    {
                        case MikhailVfxKind.AuraBeam:
                            float radius = i == 0 ? 0 : .18f + f * .2f + i * .027f;
                            pos = effect.Origin + effect.Forward * (t * effect.Range * Mathf.Clamp01(.35f + f * 7))
                                + (side * Mathf.Cos(spin * 3) + up * Mathf.Sin(spin * 3)) * radius * Mathf.Sin(t * Mathf.PI);
                            break;
                        case MikhailVfxKind.KineticTornado:
                            float h = t * MikhailDemoHitGeometry.TornadoHeight;
                            float cone = MikhailDemoHitGeometry.TornadoRadius(h, f);
                            pos = effect.Origin + effect.Forward * MikhailDemoHitGeometry.TornadoForwardOffset
                                + up * (h + MikhailDemoHitGeometry.TornadoBaseHeight)
                                + (side * Mathf.Cos(spin * 2) + effect.Forward * Mathf.Sin(spin * 2)) * cone;
                            break;
                        case MikhailVfxKind.WakazeSphere:
                            var tilt = Quaternion.AngleAxis(i * 31 + effect.Age * 180, effect.Forward);
                            pos = effect.Origin + effect.Forward * (effect.Range * f)
                                + tilt * (side * Mathf.Cos(spin) + up * Mathf.Sin(spin)) * (.30f + f * .32f);
                            break;
                        case MikhailVfxKind.WindBlade:
                            pos = effect.Origin + effect.Forward * (effect.Range * f + Mathf.Sin(t * Mathf.PI) * .70f)
                                + side * ((2 * t - 1) * (1 + f * 2.25f)) + up * ((t - .5f) * .8f + .06f * i);
                            break;
                        case MikhailVfxKind.SilverAura:
                            pos = rig.transform.position + up * (.25f + t * 1.53f)
                                + (side * Mathf.Cos(spin) + effect.Forward * Mathf.Sin(spin)) * (.45f + .09f * i);
                            break;
                        default:
                            pos = effect.Origin - effect.Forward * (2.9f * t)
                                + side * ((i - 2) * .24f + Mathf.Sin(spin) * .13f)
                                + up * ((i % 2) * .23f + Mathf.Cos(spin) * .13f);
                            break;
                    }
                    line.SetPosition(j, pos);
                }
            }
        }

        private void OnDestroy()
        {
            if (wind) Destroy(wind);
        }
    }
}
