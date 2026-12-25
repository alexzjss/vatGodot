using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public sealed class StencilIcon
    {
        public const int Size = 32;

        public StencilIcon(string key, IEnumerable<uint> rows)
        {
            if (string.IsNullOrWhiteSpace(key)) throw new ArgumentException("Chave de ícone vazia.", nameof(key));
            var data = (rows ?? throw new ArgumentNullException(nameof(rows))).ToArray();
            if (data.Length != Size || data.All(row => row == 0) || data.All(row => row == uint.MaxValue))
                throw new ArgumentException("O estêncil precisa conter um desenho de 32 × 32.", nameof(rows));
            Key = key;
            Rows = Array.AsReadOnly(data);
        }

        public string Key { get; }
        public IReadOnlyList<uint> Rows { get; }

        public bool IsBlack(int x, int y, bool selected = false)
        {
            if (x < 0 || x >= Size || y < 0 || y >= Size) throw new ArgumentOutOfRangeException(x < 0 || x >= Size ? nameof(x) : nameof(y));
            return ((Rows[y] & (1u << x)) != 0) ^ selected;
        }
    }

    public sealed class StencilIconRegistry
    {
        private readonly Dictionary<string, StencilIcon> icons = new Dictionary<string, StencilIcon>(StringComparer.Ordinal);

        public StencilIconRegistry(IEnumerable<StencilIcon> definitions)
        {
            foreach (var icon in definitions ?? throw new ArgumentNullException(nameof(definitions)))
            {
                if (icon == null || icons.ContainsKey(icon.Key) || icons.Values.Any(other => other.Rows.SequenceEqual(icon.Rows)))
                    throw new ArgumentException("Cada item requer chave e desenho próprios.", nameof(definitions));
                icons.Add(icon.Key, icon);
            }
        }

        public int Count => icons.Count;
        public StencilIcon Find(string key) => key != null && icons.TryGetValue(key, out var icon) ? icon : null;
        public bool Covers(IEnumerable<MenuItem> items) => items.All(item => Find(item.IconKey) != null);
        public static StencilIconRegistry CreateDefault() => new StencilIconRegistry(StencilDrawings.All());
    }
}
