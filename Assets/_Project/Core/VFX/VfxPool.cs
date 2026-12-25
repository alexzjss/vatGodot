using System;
using System.Collections.Generic;
using System.Runtime.CompilerServices;

namespace VAT.Core.VFX
{
    public sealed class VfxPool<T> where T : class
    {
        private sealed class IdentityComparer : IEqualityComparer<T>
        {
            public bool Equals(T x, T y) => ReferenceEquals(x, y);
            public int GetHashCode(T value) => RuntimeHelpers.GetHashCode(value);
        }

        private readonly Func<T> create;
        private readonly Action<T> destroy;
        private readonly Stack<T> idle = new Stack<T>();
        private readonly HashSet<T> active = new HashSet<T>(new IdentityComparer());
        private readonly HashSet<T> owned = new HashSet<T>(new IdentityComparer());

        public VfxPool(Func<T> create, int maxCount, int prewarm = 0, Action<T> destroy = null)
        {
            this.create = create ?? throw new ArgumentNullException(nameof(create));
            this.destroy = destroy;
            if (maxCount < 1) throw new ArgumentOutOfRangeException(nameof(maxCount));
            if (prewarm < 0 || prewarm > maxCount) throw new ArgumentOutOfRangeException(nameof(prewarm));
            MaxCount = maxCount;
            for (var i = 0; i < prewarm; i++) idle.Push(Create());
        }

        public int MaxCount { get; }
        public int ActiveCount => active.Count;
        public int PooledCount => idle.Count;

        public T Rent()
        {
            if (active.Count == MaxCount) return null;
            var item = idle.Count > 0 ? idle.Pop() : Create();
            active.Add(item);
            return item;
        }

        public bool Release(T item)
        {
            if (item == null || !active.Remove(item)) return false;
            idle.Push(item);
            return true;
        }

        public bool Discard(T item)
        {
            if (item == null || !active.Remove(item)) return false;
            owned.Remove(item);
            destroy?.Invoke(item);
            return true;
        }

        public void Clear()
        {
            var items = new List<T>(owned);
            idle.Clear();
            active.Clear();
            owned.Clear();
            foreach (var item in items) destroy?.Invoke(item);
        }

        private T Create()
        {
            var item = create();
            if (item == null || !owned.Add(item))
                throw new InvalidOperationException("The pool factory must return a new instance.");
            return item;
        }
    }
}
