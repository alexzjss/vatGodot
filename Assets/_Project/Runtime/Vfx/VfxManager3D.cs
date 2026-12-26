using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Vfx;

namespace VAT.Runtime.Vfx
{
    internal enum VfxMaterialKind { Ribbon, Volume, Lightning, Particle }

    [DisallowMultipleComponent]
    public sealed class VfxManager3D : MonoBehaviour
    {
        [SerializeField] private VfxTonePreset tonePreset = VfxTonePreset.SemiRealistic;
        [SerializeField] private Material[] materials;
        private readonly VfxMeshFactory meshes = new VfxMeshFactory();
        private readonly HashSet<VfxInstance3D> active = new HashSet<VfxInstance3D>();

        public VfxTonePreset TonePreset => tonePreset;

        public void Configure(Material ribbon, Material volume, Material lightning, Material particle)
            => materials = new[] { ribbon, volume, lightning, particle };

        public VfxInstance3D SpawnById(VfxId id, Vector3 position, Quaternion rotation, float scale = 1)
        {
            var effect = VfxCatalog.Get(id);
            if (!isActiveAndEnabled) return null;
            if (!HasMaterials(materials))
            {
                Debug.LogError("VAT VFX 3D: atribua os quatro materiais ou use o prefab VFX Manager 3D gerado pelo menu VAT.", this);
                return null;
            }
            if (!(scale > 0) || float.IsInfinity(scale))
                throw new System.ArgumentOutOfRangeException(nameof(scale));
            var root = new GameObject(effect.Name);
            root.transform.SetParent(transform, false);
            root.transform.SetPositionAndRotation(position, rotation);
            root.transform.localScale = Vector3.one * scale;
            var instance = root.AddComponent<VfxInstance3D>();
            active.Add(instance);
            instance.Initialize(effect, meshes, materials, tonePreset, this);
            return instance;
        }

        public VfxInstance3D SpawnSlash(Vector3 bladePosition, Quaternion swing, bool heavy = false, float scale = 1)
            => SpawnById(heavy ? VfxId.HeavySlash : VfxId.BasicSlash, bladePosition, swing, scale);

        public VfxInstance3D SpawnImpact(Vector3 contactPoint, Vector3 direction, bool perfectParry = false, float scale = 1)
            => SpawnById(perfectParry ? VfxId.PerfectParry : VfxId.HitSparks, contactPoint,
                direction.sqrMagnitude > .0001f ? Quaternion.LookRotation(direction) : Quaternion.identity, scale);

        public void SetTonePreset(VfxTonePreset preset)
        {
            VfxToneSettings.For(preset);
            tonePreset = preset;
            foreach (var effect in active)
                if (effect != null) effect.ApplyTone(preset);
        }

        internal void Release(VfxInstance3D instance) => active.Remove(instance);

        internal static bool HasMaterials(Material[] source)
        {
            if (source == null || source.Length != 4) return false;
            foreach (var material in source)
                if (material == null) return false;
            return true;
        }

        private void OnDestroy()
        {
            foreach (var instance in active)
                if (instance != null) Destroy(instance.gameObject);
            active.Clear();
            meshes.Dispose();
        }
    }
}
