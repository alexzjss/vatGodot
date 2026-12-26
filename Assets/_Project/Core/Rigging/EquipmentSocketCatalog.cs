using System;
using System.Collections.Generic;
using System.Numerics;

namespace VAT.Core.Rigging
{
    public enum EquipmentKind
    {
        Katana,
        Sword,
        SheathedKatana,
        SheathedSword,
        HeadAccessory,
        Cape,
        ChestArmor,
        BeltPouch,
        ChestEffect,
        FootEffect,
    }

    /// <summary>
    /// Encaixe de um item cuja origem é o ponto de fixação, +Y o eixo principal e +Z a frente.
    /// Offset e rotação são relativos ao socket, no espaço do Unity.
    /// </summary>
    public sealed class EquipmentMount
    {
        internal EquipmentMount(EquipmentKind kind, Vector3 position, Quaternion rotation, params string[] sockets)
        {
            Kind = kind;
            Position = position;
            Rotation = rotation;
            Sockets = Array.AsReadOnly(sockets);
        }

        public EquipmentKind Kind { get; }
        public Vector3 Position { get; }
        public Quaternion Rotation { get; }
        /// <summary>Sockets aceitos; o primeiro é o padrão.</summary>
        public IReadOnlyList<string> Sockets { get; }
        public string DefaultSocket => Sockets[0];
    }

    public static class EquipmentSocketCatalog
    {
        public const float MaxOffset = .15f;
        public const float MinScale = .5f;
        public const float MaxScale = 2f;

        // Os FBXs de katana do VAT têm o fio em +X; 90° em torno de Y leva o fio para +Z.
        private static readonly Quaternion EdgeForward =
            Quaternion.CreateFromAxisAngle(Vector3.UnitY, (float)(-Math.PI / 2));
        private static readonly Vector3 Grip = new Vector3(0, .06f, 0);

        private static readonly Dictionary<EquipmentKind, EquipmentMount> Mounts = Build();

        public static IEnumerable<EquipmentMount> All => Mounts.Values;

        public static EquipmentMount Mount(EquipmentKind kind) =>
            Mounts.TryGetValue(kind, out var mount) ? mount : throw new ArgumentException($"Equipamento desconhecido: {kind}");

        public static bool Accepts(EquipmentKind kind, string socket)
        {
            foreach (var id in Mount(kind).Sockets)
                if (id == socket) return true;
            return false;
        }

        public static bool IsSafeOffset(Vector3 offset) => offset.Length() <= MaxOffset;

        /// <summary>Escala uniforme dentro da faixa segura; escala negativa, deformada ou NaN é rejeitada.</summary>
        public static bool IsSafeScale(Vector3 scale)
        {
            if (!(scale.X >= MinScale && scale.X <= MaxScale)) return false;
            return Math.Abs(scale.Y - scale.X) <= scale.X * .01f && Math.Abs(scale.Z - scale.X) <= scale.X * .01f;
        }

        private static Dictionary<EquipmentKind, EquipmentMount> Build()
        {
            var map = new Dictionary<EquipmentKind, EquipmentMount>();
            void Add(EquipmentKind kind, Vector3 position, Quaternion rotation, params string[] sockets) =>
                map.Add(kind, new EquipmentMount(kind, position, rotation, sockets));

            var identity = Quaternion.Identity;
            foreach (var kind in new[] { EquipmentKind.Katana, EquipmentKind.Sword })
                Add(kind, Grip, EdgeForward, "Socket_Weapon_R", "Socket_Weapon_L");
            foreach (var kind in new[] { EquipmentKind.SheathedKatana, EquipmentKind.SheathedSword })
                Add(kind, Vector3.Zero, EdgeForward, "Socket_Sheath_Hip_L", "Socket_Sheath_Back");
            Add(EquipmentKind.HeadAccessory, Vector3.Zero, identity, "Socket_Head_Accessory");
            Add(EquipmentKind.Cape, Vector3.Zero, identity, "Socket_Cape_Collar");
            Add(EquipmentKind.ChestArmor, Vector3.Zero, identity, "Socket_VFX_Chest");
            Add(EquipmentKind.BeltPouch, Vector3.Zero, identity, "Socket_Belt_Left", "Socket_Belt_Right");
            Add(EquipmentKind.ChestEffect, Vector3.Zero, identity, "Socket_VFX_Chest");
            Add(EquipmentKind.FootEffect, Vector3.Zero, identity, "Socket_VFX_Feet");
            return map;
        }
    }
}
