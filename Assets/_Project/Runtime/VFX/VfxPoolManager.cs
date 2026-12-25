using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.VFX;

namespace VAT.Runtime.VFX
{
    [DisallowMultipleComponent]
    public sealed class VfxPoolManager : MonoBehaviour
    {
        [Serializable]
        public sealed class Entry
        {
            public string Key;
            public GameObject Prefab;
            [Min(1)] public int MaxCount = 16;
            [Min(0)] public int Prewarm = 3;
            [Min(.01f)] public float Lifetime = .65f;
        }

        private sealed class Bucket
        {
            public Entry Entry;
            public VfxPool<GameObject> Pool;
        }

        private sealed class Lease
        {
            public GameObject Instance;
            public Bucket Bucket;
            public float Lifetime;
            public float Remaining;
            public Renderer[] Renderers;
            public bool Tint;
        }

        [SerializeField] private Entry[] entries = Array.Empty<Entry>();
        private readonly Dictionary<string, Bucket> buckets = new Dictionary<string, Bucket>(StringComparer.Ordinal);
        private readonly List<Lease> active = new List<Lease>();
        private readonly Stack<Lease> idleLeases = new Stack<Lease>();
        private MaterialPropertyBlock properties;
        private Transform storage;

        private static readonly int BodyColor = Shader.PropertyToID("_BaseColor");
        private static readonly int CoreColor = Shader.PropertyToID("_CoreColor");
        private static readonly int Intensity = Shader.PropertyToID("_Intensity");

        public void Configure(Entry[] definitions) => entries = definitions ?? Array.Empty<Entry>();

        private void Awake()
        {
            properties = new MaterialPropertyBlock();
            var root = new GameObject("VFX Pool Storage");
            root.SetActive(false);
            storage = root.transform;
            storage.SetParent(transform, false);
        }

        public GameObject Spawn(string key, Vector3 position, Quaternion rotation, float lifetime = 0,
            VfxElement element = VfxElement.None)
        {
            if (!isActiveAndEnabled || string.IsNullOrEmpty(key)) return null;
            var bucket = FindBucket(key);
            if (bucket == null) return null;
            var instance = bucket.Pool.Rent();
            while (!ReferenceEquals(instance, null) && instance == null)
            {
                bucket.Pool.Discard(instance);
                instance = bucket.Pool.Rent();
            }
            if (instance == null) return null;

            instance.transform.SetParent(transform, false);
            instance.transform.SetPositionAndRotation(position, rotation);
            var particles = instance.GetComponentsInChildren<ParticleSystem>(true);
            var lease = idleLeases.Count > 0 ? idleLeases.Pop() : new Lease();
            lease.Instance = instance;
            lease.Bucket = bucket;
            lease.Remaining = lease.Lifetime = lifetime > 0 && !float.IsInfinity(lifetime)
                ? lifetime : Mathf.Max(.01f, bucket.Entry.Lifetime);
            lease.Tint = element != VfxElement.None;
            if (!renderersByInstance.TryGetValue(instance, out lease.Renderers))
            {
                lease.Renderers = instance.GetComponentsInChildren<Renderer>(true);
                renderersByInstance.Add(instance, lease.Renderers);
            }
            if (lease.Tint)
            {
                var palette = VfxPresets.For(element);
                foreach (var renderer in lease.Renderers)
                {
                    renderer.GetPropertyBlock(properties);
                    properties.SetColor(BodyColor, ToUnity(palette.Body));
                    properties.SetColor(CoreColor, ToUnity(palette.Core));
                    renderer.SetPropertyBlock(properties);
                }
            }
            active.Add(lease);
            ApplyFade(lease);
            instance.SetActive(true);
            foreach (var particle in particles)
                if (particle.gameObject.activeInHierarchy)
                    particle.Play(false);
            return instance;
        }

        private readonly Dictionary<GameObject, Renderer[]> renderersByInstance = new Dictionary<GameObject, Renderer[]>();

        public bool Release(GameObject instance)
        {
            if (ReferenceEquals(instance, null)) return false;
            for (var i = active.Count - 1; i >= 0; i--)
                if (ReferenceEquals(active[i].Instance, instance))
                { ReleaseAt(i); return true; }
            return false;
        }

        private Bucket FindBucket(string key)
        {
            if (buckets.TryGetValue(key, out var bucket)) return bucket;
            var entry = Array.Find(entries, item => item != null && item.Key == key && item.Prefab != null);
            if (entry == null) return null;
            var capacity = Mathf.Max(1, entry.MaxCount);
            bucket = new Bucket { Entry = entry };
            bucket.Pool = new VfxPool<GameObject>(() =>
            {
                var instance = Instantiate(entry.Prefab, storage);
                instance.SetActive(false);
                return instance;
            }, capacity, Mathf.Clamp(entry.Prewarm, 0, capacity), item =>
            {
                renderersByInstance.Remove(item);
                if (item != null) Destroy(item);
            });
            buckets.Add(key, bucket);
            return bucket;
        }

        private void Update()
        {
            for (var i = active.Count - 1; i >= 0; i--)
            {
                var lease = active[i];
                lease.Remaining -= Time.unscaledDeltaTime;
                if (lease.Instance == null || lease.Remaining <= 0) ReleaseAt(i);
                else ApplyFade(lease);
            }
        }

        private void ApplyFade(Lease lease)
        {
            var elapsed = lease.Lifetime - lease.Remaining;
            var fade = Mathf.Min(Mathf.Clamp01(elapsed / .035f), lease.Remaining / Mathf.Min(.22f, lease.Lifetime * .48f));
            foreach (var renderer in lease.Renderers)
            {
                if (renderer == null || !renderer.enabled) continue;
                renderer.GetPropertyBlock(properties);
                properties.SetFloat(Intensity, Mathf.Max(0, fade));
                renderer.SetPropertyBlock(properties);
            }
        }

        private void ReleaseAt(int index)
        {
            var lease = active[index];
            var last = active.Count - 1;
            active[index] = active[last];
            active.RemoveAt(last);
            var instance = lease.Instance;
            if (instance == null) lease.Bucket.Pool.Discard(instance);
            else
            {
                foreach (var particle in instance.GetComponentsInChildren<ParticleSystem>(true))
                    particle.Stop(false, ParticleSystemStopBehavior.StopEmittingAndClear);
                foreach (var trail in instance.GetComponentsInChildren<TrailRenderer>(true)) trail.Clear();
                foreach (var renderer in lease.Renderers)
                    if (renderer != null) renderer.SetPropertyBlock(null);
                instance.SetActive(false);
                instance.transform.SetParent(storage, false);
                lease.Bucket.Pool.Release(instance);
            }
            lease.Instance = null;
            lease.Bucket = null;
            lease.Renderers = null;
            idleLeases.Push(lease);
        }

        private void OnEnable()
        {
            foreach (var entry in entries)
                if (entry != null && entry.Prewarm > 0 && !string.IsNullOrEmpty(entry.Key)) FindBucket(entry.Key);
        }

        private void OnDisable()
        {
            while (active.Count > 0) ReleaseAt(active.Count - 1);
        }

        private void OnDestroy()
        {
            foreach (var bucket in buckets.Values) bucket.Pool.Clear();
        }

        internal static Color ToUnity(VfxColor color) => new Color(color.R, color.G, color.B, 1);
    }
}
