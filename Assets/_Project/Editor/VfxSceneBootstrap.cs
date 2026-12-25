using System.Collections.Generic;
using System.Linq;
using UnityEditor;
using UnityEngine;
using UnityEngine.Rendering;
using VAT.Core.VFX;
using VAT.Runtime.Combat;
using VAT.Runtime.VFX;
using VAT.Runtime.VerticalSlice;

namespace VAT.Editor
{
    internal static class VfxSceneBootstrap
    {
        private const string MaterialPath = "Assets/_Project/Scenes";

        public static void Configure(Camera view, GameObject arena, PrologueVerticalSliceController.HeroActor[] heroes,
            FighterController enemy, Transform enemyVisual)
        {
            var slash = FindMaterial("Slash Trail");
            var aura = FindMaterial("Transformation Aura");
            var dim = FindMaterial("Arena Dimmer");
            if (slash == null || aura == null || dim == null) return;

            var effects = Child("VFX da arena", arena.transform, Vector3.zero).gameObject;
            var pool = effects.AddComponent<VfxPoolManager>();
            var freeze = effects.AddComponent<HitStopDriver>();
            var dimmer = view.gameObject.AddComponent<ArenaDimmerDriver>();
            dimmer.Configure(dim);
            var definitions = new List<VfxPoolManager.Entry>();
            AddEffect(definitions, effects.transform, VfxElement.Lightning, "Lightning", new Vector3(2.65f, .92f, 1), .38f);
            AddEffect(definitions, effects.transform, VfxElement.Fire, "Fire", new Vector3(1.5f, 1.85f, 1), .62f);
            AddEffect(definitions, effects.transform, VfxElement.Wind, "Wind", new Vector3(2.6f, .95f, 1), .53f);
            AddEffect(definitions, effects.transform, VfxElement.Water, "Water", new Vector3(2.15f, 1.25f, 1), .65f);
            AddEffect(definitions, effects.transform, VfxElement.Poison, "Poison", new Vector3(1.6f, 1.55f, 1), .8f);
            AddEffect(definitions, effects.transform, VfxElement.Smoke, "Lit Smoke", new Vector3(.92f, .83f, 1), .46f);
            pool.Configure(definitions.ToArray());

            foreach (var hero in heroes)
            {
                var element = hero.Id == "mikhail" ? VfxElement.Wind : hero.Id == "thomas" ? VfxElement.Fire : VfxElement.Lightning;
                ConfigureFighter(hero.Fighter, hero.Visual, element, pool, freeze, dimmer, slash, aura);
            }
            ConfigureFighter(enemy, enemyVisual, VfxElement.Fire, pool, freeze, dimmer, slash, aura);
        }

        private static void ConfigureFighter(FighterController fighter, Transform visual, VfxElement element,
            VfxPoolManager pool, HitStopDriver freeze, ArenaDimmerDriver dimmer, Material slash, Material aura)
        {
            var weapon = visual.GetComponentsInChildren<MeshFilter>(true)
                .FirstOrDefault(mesh => mesh.name.EndsWith("_Katana", System.StringComparison.Ordinal) && mesh.sharedMesh != null);
            Transform root;
            Transform tip;
            if (weapon != null)
            {
                var bounds = weapon.sharedMesh.bounds;
                var size = bounds.size;
                var axis = size.x >= size.y && size.x >= size.z ? 0 : size.y >= size.z ? 1 : 2;
                var near = bounds.min[axis];
                var far = bounds.max[axis];
                if (Mathf.Abs(near) > Mathf.Abs(far)) (near, far) = (far, near);
                var at = bounds.center;
                at[axis] = Mathf.Lerp(near, far, .22f);
                root = Child("Raiz da lâmina", weapon.transform, at);
                at[axis] = far;
                tip = Child("Ponta da lâmina", weapon.transform, at);
            }
            else
            {
                var hand = visual.GetComponentsInChildren<Transform>(true)
                    .FirstOrDefault(node => node.name == "Hand.R" || node.name == "Hand_R");
                if (hand != null)
                {
                    root = Child("Raiz do golpe", hand, Vector3.zero);
                    tip = Child("Ponta do golpe", hand, Vector3.zero);
                    var direction = (hand.position - hand.parent.position).normalized;
                    tip.position = hand.position + direction * .31f;
                }
                else
                {
                    root = Child("Raiz do golpe", visual, new Vector3(.37f, 1f, .1f));
                    tip = Child("Ponta do golpe", visual, new Vector3(.55f, 1f, .51f));
                }
            }

            var ribbon = Child("Trilha de golpe", fighter.transform, Vector3.zero).gameObject.AddComponent<SlashTrailRenderer>();
            ribbon.Configure(root, tip, slash);
            var shell = Surface("Casca de transformação", PrimitiveType.Sphere, fighter.transform, aura);
            shell.transform.localPosition = new Vector3(0, .91f, 0);
            shell.transform.localScale = new Vector3(1.48f, 2.52f, 1.35f);
            var auraDriver = shell.AddComponent<TransformationAuraDriver>();
            auraDriver.Configure(shell.GetComponent<Renderer>());
            shell.GetComponent<Renderer>().enabled = false;
            var origin = Child("Origem de poderes", fighter.transform, new Vector3(0, 1.05f, .6f));
            fighter.gameObject.AddComponent<SkillVfxDirector>().Configure(pool, ribbon, freeze, dimmer, auraDriver, origin, element);
        }

        private static void AddEffect(List<VfxPoolManager.Entry> definitions, Transform parent, VfxElement element,
            string shaderName, Vector3 size, float lifetime)
        {
            var material = FindMaterial(shaderName);
            if (material == null) return;
            var template = Child("Modelo VFX " + element, parent, Vector3.zero).gameObject;
            template.SetActive(false);
            var facing = Surface("Camada frontal", PrimitiveType.Quad, template.transform, material);
            facing.transform.localScale = size;
            var crossed = Surface("Camada cruzada", PrimitiveType.Quad, template.transform, material);
            crossed.transform.localScale = size * .87f;
            crossed.transform.localRotation = Quaternion.Euler(0, 62, 13);
            definitions.Add(new VfxPoolManager.Entry { Key = element.ToString(), Prefab = template, Lifetime = lifetime });
        }

        private static GameObject Surface(string name, PrimitiveType type, Transform parent, Material material)
        {
            var surface = GameObject.CreatePrimitive(type);
            surface.name = name;
            surface.transform.SetParent(parent, false);
            Object.DestroyImmediate(surface.GetComponent<Collider>());
            var renderer = surface.GetComponent<Renderer>();
            renderer.sharedMaterial = material;
            renderer.shadowCastingMode = ShadowCastingMode.Off;
            renderer.receiveShadows = false;
            return surface;
        }

        private static Transform Child(string name, Transform parent, Vector3 position)
        {
            var child = new GameObject(name).transform;
            child.SetParent(parent, false);
            child.localPosition = position;
            return child;
        }

        private static Material FindMaterial(string name)
        {
            var path = $"{MaterialPath}/VFX {name}.mat";
            var material = AssetDatabase.LoadAssetAtPath<Material>(path);
            if (material != null) return material;
            var shader = Shader.Find("VAT/VFX/" + name);
            if (shader == null)
            {
                Debug.LogWarning($"VAT: shader de VFX ausente ({name}).");
                return null;
            }
            material = new Material(shader) { name = $"VFX {name}" };
            AssetDatabase.CreateAsset(material, path);
            return material;
        }
    }
}
