using System.Collections.Generic;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.Vfx;

namespace VAT.Runtime.Vfx
{
    [DisallowMultipleComponent]
    public sealed class VfxInstance3D : MonoBehaviour
    {
        [SerializeField] private VfxId templateEffect;
        [SerializeField] private Material[] templateMaterials;

        private static readonly int BaseColor = Shader.PropertyToID("_BaseColor");
        private static readonly int CoreColor = Shader.PropertyToID("_CoreColor");
        private static readonly int RimColor = Shader.PropertyToID("_RimColor");
        private static readonly int CoreStrength = Shader.PropertyToID("_CoreStrength");
        private static readonly int RimStrength = Shader.PropertyToID("_RimStrength");
        private static readonly int Dissolve = Shader.PropertyToID("_Dissolve");
        private static readonly int Scroll = Shader.PropertyToID("_Scroll");
        private static readonly int ScrollSpeed = Shader.PropertyToID("_ScrollSpeed");
        private static readonly int ScrollOffset = Shader.PropertyToID("_ScrollOffset");
        private static readonly int Density = Shader.PropertyToID("_Density");
        private static readonly int Shape = Shader.PropertyToID("_Shape");

        private readonly List<Layer> layers = new List<Layer>();
        private MaterialPropertyBlock block;
        private VfxMeshFactory ownedMeshes;
        private VfxManager3D owner;
        private VfxDefinition effect;
        private VfxPalette palette;
        private float duration;
        private float age;

        public void ConfigureTemplate(VfxId id, Material ribbon, Material volume, Material lightning, Material particle)
        {
            templateEffect = id;
            templateMaterials = new[] { ribbon, volume, lightning, particle };
        }

        private void Start()
        {
            if (effect != null) return;
            if (!VfxManager3D.HasMaterials(templateMaterials))
            {
                Destroy(gameObject);
                return;
            }
            ownedMeshes = new VfxMeshFactory();
            Initialize(VfxCatalog.Get(templateEffect), ownedMeshes, templateMaterials, VfxTonePreset.SemiRealistic, null);
        }

        internal void Initialize(VfxDefinition definition, VfxMeshFactory meshes, Material[] materials,
            VfxTonePreset tone, VfxManager3D manager)
        {
            effect = definition;
            owner = manager;
            block = new MaterialPropertyBlock();
            duration = Duration(definition.Id);
            Compose(meshes, materials);
            ApplyTone(tone);
        }

        internal void ApplyTone(VfxTonePreset tone)
        {
            palette = VfxColorPalette.Resolve(effect.Id, tone);
            Animate();
        }

        private void Update()
        {
            if (effect == null) return;
            age += Time.deltaTime;
            if (age >= duration)
            {
                Destroy(gameObject);
                return;
            }
            Animate();
        }

        private void OnDestroy()
        {
            if (owner != null) owner.Release(this);
            ownedMeshes?.Dispose();
        }

        private void Compose(VfxMeshFactory meshes, Material[] materials)
        {
            var id = effect.Id;
            var mask = effect.Layers;
            var random = new System.Random(973 + (int)id * 83);

            Layer Add(VfxMeshKind mesh, VfxMaterialKind material, Vector3 center, Vector3 size,
                Vector3 euler, float spin = 0f, float expansion = .25f, float opacity = .8f, int variant = 0)
            {
                var obj = new GameObject(mesh.ToString());
                obj.layer = gameObject.layer;
                obj.transform.SetParent(transform, false);
                obj.AddComponent<MeshFilter>().sharedMesh = meshes.Get(mesh, variant);
                var renderer = obj.AddComponent<MeshRenderer>();
                renderer.sharedMaterial = materials[(int)material];
                renderer.shadowCastingMode = ShadowCastingMode.Off;
                renderer.receiveShadows = false;
                renderer.lightProbeUsage = LightProbeUsage.Off;
                renderer.reflectionProbeUsage = ReflectionProbeUsage.Off;
                var layer = new Layer
                {
                    Renderer = renderer, Material = material, Center = center, Size = size,
                    Rotation = Quaternion.Euler(euler), Spin = spin, Expansion = expansion, Opacity = opacity
                };
                layers.Add(layer);
                return layer;
            }

            bool Has(VfxLayer layer) => (mask & layer) != 0;

            if (Has(VfxLayer.Ribbon))
            {
                bool simple = id == VfxId.BasicSlash;
                int count = simple ? 1 : id == VfxId.Cataclysm ? 5 : id == VfxId.HeavySlash ? 2 : 3;
                for (int i = 0; i < count; i++)
                    Add(simple ? VfxMeshKind.FineRibbon : VfxMeshKind.Ribbon, VfxMaterialKind.Ribbon,
                        Vector3.up * (i * .18f), Vector3.one * (1f + i * .15f),
                        new Vector3(12 - i * 19, i * 47 - 24, -22 + i * 24), 105 - i * 36, .23f, simple ? .5f : .74f);
            }
            if (Has(VfxLayer.Dome))
            {
                bool lunar = id == VfxId.Tsukuyomi;
                Add(VfxMeshKind.Dome, VfxMaterialKind.Volume, Vector3.zero, Vector3.one * (lunar ? 1.22f : .89f),
                    Vector3.zero, 24, .17f, lunar ? .67f : .42f);
                if (lunar)
                    Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume, new Vector3(.72f, 2.8f, 1.25f),
                        Vector3.one * .5f, Vector3.zero, 8, .02f, .95f).Glow = 1.55f;
            }
            if (Has(VfxLayer.Aura))
            {
                var shape = id == VfxId.FireLion ? new Vector3(.85f, .85f, 1.3f) :
                    id == VfxId.SilverLightArmor ? new Vector3(.48f, 1.04f, .42f) : new Vector3(.77f, 1.25f, .65f);
                for (int i = 0; i < 2; i++)
                    Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume, new Vector3(0, .63f, 0),
                        shape * (1f + i * .28f), Vector3.forward * (6 - i * 16), 46 - i * 69, .2f, i == 0 ? .65f : .39f);
                if (id == VfxId.FireLion)
                {
                    Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume, new Vector3(0, 1.04f, .89f),
                        new Vector3(.56f, .59f, .58f), Vector3.zero, 0, .1f, .88f);
                    Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume, new Vector3(0, .84f, 1.28f),
                        new Vector3(.41f, .27f, .55f), Vector3.zero, 0, .1f, .86f);
                    for (int i = -1; i <= 1; i += 2)
                        Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume, new Vector3(i * .34f, 1.47f, .93f),
                            new Vector3(.19f, .28f, .16f), Vector3.forward * (-i * 20), 0, .1f, .82f);
                }
            }
            if (Has(VfxLayer.Beam))
            {
                float size = id == VfxId.Exzeram ? .38f : id == VfxId.LightningCannon || id == VfxId.Cataclysm ? 1.1f : .72f;
                var shape = new Vector3(size, size, id == VfxId.Exzeram ? .52f : 1f);
                var euler = id == VfxId.SolarLight ? new Vector3(-62, 0, 0) : Vector3.zero;
                Add(VfxMeshKind.Beam, VfxMaterialKind.Volume, Vector3.up * .1f, shape, euler, 0, .10f, .84f).Glow = 1.6f;
                Add(VfxMeshKind.Beam, VfxMaterialKind.Volume, Vector3.up * .1f, shape * 1.29f, euler, 0, .14f, .44f);
            }
            if (Has(VfxLayer.Lightning))
            {
                float size = id == VfxId.BladeLock ? .26f : id == VfxId.LightningCannon ? 1.25f : .75f;
                for (int i = 0; i < 3; i++)
                {
                    int seed = (int)id * 5 + i + 1;
                    var direction = new Vector3(-32f + i * 32, -29f + i * 29, 15f + i * 28);
                    Add(VfxMeshKind.Lightning, VfxMaterialKind.Lightning, Vector3.zero, Vector3.one * size,
                        direction, 40 - i * 22, .12f, .85f, seed);
                    var halo = Add(VfxMeshKind.Lightning, VfxMaterialKind.Lightning, Vector3.zero,
                        new Vector3(size * 1.11f, size * 1.11f, size), direction, 40 - i * 22, .12f, .26f, seed);
                    halo.Glow = .22f;
                }
            }
            if (Has(VfxLayer.Crystal))
            {
                for (int i = 0; i < 7; i++)
                {
                    float angle = i * 360f / 7f;
                    var radial = Quaternion.Euler(0, angle, 0) * Vector3.forward;
                    var shard = Add(VfxMeshKind.Crystal, VfxMaterialKind.Particle, radial * .7f - Vector3.up * .32f,
                        Vector3.one * (.43f + (float)random.NextDouble() * .38f), new Vector3(18 + i * 7, angle, 0),
                        52, .35f, .89f, i + 1);
                    shard.ParticleShape = 5;
                    shard.Drift = radial * .9f + Vector3.up * .38f;
                }
            }
            if (Has(VfxLayer.Smoke))
            {
                bool poison = id == VfxId.PoisonAura;
                for (int i = 0; i < 7; i++)
                {
                    float angle = i * 360f / 7f;
                    var radial = Quaternion.Euler(0, angle, 0) * Vector3.forward;
                    var puff = Add(VfxMeshKind.Sphere, VfxMaterialKind.Volume,
                        radial * (poison ? .95f : .7f) + Vector3.up * (.16f + i % 3 * .30f),
                        new Vector3(.64f, .38f, .57f), Vector3.up * angle, 20f, .75f, .46f);
                    puff.Smoke = true;
                    puff.Drift = radial * .62f + Vector3.up * .4f;
                    puff.Glow = .24f;
                }
            }
            if (Has(VfxLayer.Particles))
            {
                bool embers = id == VfxId.Enbu || id == VfxId.CreationSpear || id == VfxId.FireLion ||
                    id == VfxId.HumanFurnace || id == VfxId.Amaterasu || id == VfxId.SolarLight;
                bool leaves = id == VfxId.Wakaze || id == VfxId.Fuhaku;
                int count = id == VfxId.HitSparks || id == VfxId.Cataclysm ? 22 : 12;
                for (int i = 0; i < count; i++)
                {
                    var ray = new Vector3((float)random.NextDouble() * 2f - 1f, (float)random.NextDouble() * 1.3f - .3f,
                        (float)random.NextDouble() * 2f - 1f).normalized;
                    var spark = Add(VfxMeshKind.Quad, VfxMaterialKind.Particle, ray * (.22f + i % 3 * .18f),
                        Vector3.one * (.11f + i % 5 * .055f), Vector3.zero, 70 + i * 21, -.72f, .9f);
                    spark.ParticleShape = embers && i % 3 != 0 ? 1 : leaves && i % 3 != 0 ? 3 : 0;
                    spark.Billboard = true;
                    spark.Drift = ray * (.58f + i % 5 * .38f) + (embers ? Vector3.up : Vector3.zero);
                }
            }
        }

        private void Animate()
        {
            float t = Mathf.Clamp01(age / duration);
            float alpha = Mathf.SmoothStep(0, 1, .22f + t * 12f) * (1 - Mathf.SmoothStep(0, 1, (t - .43f) / .57f));
            var camera = Camera.main;

            foreach (var layer in layers)
            {
                var node = layer.Renderer.transform;
                node.localPosition = layer.Center + layer.Drift * t;
                node.localScale = layer.Size * (1 + t * layer.Expansion);
                var turn = Quaternion.Euler(0, layer.Spin * t, layer.Spin * t * .25f);
                if (layer.Billboard && camera != null)
                    node.rotation = camera.transform.rotation * Quaternion.Euler(0, 0, layer.Spin * t);
                else
                    node.localRotation = layer.Rotation * turn;
                float pulse = (.83f + .17f * Mathf.Sin(age * 23f + layer.Spin)) * (1 - t * .22f) * layer.Glow;
                float coverage = alpha * layer.Opacity * (layer.Smoke ? palette.SmokeOpacity : 1);
                block.Clear();
                block.SetVector(BaseColor, LinearColor(palette.Accent, coverage));
                if (layer.Material == VfxMaterialKind.Volume)
                {
                    block.SetVector(RimColor, LinearColor(palette.Core, 1));
                    block.SetFloat(RimStrength, pulse);
                    block.SetFloat(Density, layer.Smoke ? .72f : .45f);
                }
                else
                {
                    block.SetVector(CoreColor, LinearColor(palette.Core, 1));
                    block.SetFloat(CoreStrength, pulse);
                    if (layer.Material == VfxMaterialKind.Ribbon)
                    {
                        var material = layer.Renderer.sharedMaterial;
                        var scroll = material.HasProperty(Scroll)
                            ? material.GetVector(Scroll) : new Vector4(-1f, 0, 0, 0);
                        float speed = material.HasProperty(ScrollSpeed) ? material.GetFloat(ScrollSpeed) : 1f;
                        block.SetFloat(Dissolve, Mathf.SmoothStep(0, 1, (t - .2f) / .8f));
                        block.SetVector(Scroll, Vector4.zero);
                        block.SetVector(ScrollOffset, scroll * (age * speed));
                    }
                    else if (layer.Material == VfxMaterialKind.Particle)
                        block.SetFloat(Shape, layer.ParticleShape);
                }
                layer.Renderer.SetPropertyBlock(block);
            }
        }

        private static Vector4 LinearColor(VfxColor color, float alpha) => new Vector4(color.R, color.G, color.B, alpha);

        private static float Duration(VfxId id)
        {
            switch (id)
            {
                case VfxId.BasicSlash: return .34f;
                case VfxId.HeavySlash: return .7f;
                case VfxId.HitSparks: return .48f;
                case VfxId.PerfectParry: return .59f;
                case VfxId.BladeLock: return .85f;
                case VfxId.Tsukuyomi:
                case VfxId.PoisonAura: return 2.9f;
                case VfxId.GoldenForm:
                case VfxId.DemonicForm:
                case VfxId.SilverLightArmor:
                case VfxId.HumanFurnace:
                case VfxId.FireLion:
                case VfxId.Amaterasu: return 2.35f;
                case VfxId.LightningCannon:
                case VfxId.SolarLight:
                case VfxId.Cataclysm: return 1.7f;
                default: return 1.12f;
            }
        }

        private sealed class Layer
        {
            public MeshRenderer Renderer;
            public VfxMaterialKind Material;
            public Vector3 Center, Size, Drift;
            public Quaternion Rotation;
            public float Spin, Expansion, Opacity;
            public float Glow = 1;
            public int ParticleShape;
            public bool Smoke, Billboard;
        }
    }
}
