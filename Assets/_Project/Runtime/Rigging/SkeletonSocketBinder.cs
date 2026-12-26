using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Rigging;

namespace VAT.Runtime.Rigging
{
    /// <summary>
    /// Acopla armas, equipamentos e roupas a um personagem. Vai na raiz do modelo (+Z frente),
    /// e deve despertar com o personagem em pose de bind.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class SkeletonSocketBinder : MonoBehaviour
    {
        private const float AxisTolerance = 5f;

        [SerializeField] private bool createMissingSockets = true;

        private readonly Dictionary<string, Transform> _sockets = new Dictionary<string, Transform>(StringComparer.Ordinal);
        private readonly Dictionary<string, Transform> _equipped = new Dictionary<string, Transform>(StringComparer.Ordinal);
        private Dictionary<string, Transform> _bones;

        private void Awake() => Refresh();

        public void Refresh()
        {
            _bones = RigBones.Collect(transform);
            _sockets.Clear();
            foreach (var child in transform.GetComponentsInChildren<Transform>(true))
                if (child.name.StartsWith("Socket_", StringComparison.Ordinal) && !RigBones.IsEquipment(child, transform))
                    _sockets[child.name] = child;

            var height = MeasureHeight();
            foreach (var definition in HumanoidSkeletonSpec.Sockets)
            {
                var align = SocketAlignment(_bones, transform, definition);
                if (_sockets.TryGetValue(definition.Id, out var socket))
                {
                    var error = AxisError(transform, socket, definition, align);
                    if (error > AxisTolerance)
                        Debug.LogWarning($"{name}: {definition.Id} está {error:0}° fora dos eixos canônicos.", socket);
                }
                else if (createMissingSockets && height > 0 && _bones.TryGetValue(definition.Parent, out var bone))
                {
                    socket = new GameObject(definition.Id).transform;
                    var offset = align * RigBones.ToUnity(definition.Offset) * height;
                    socket.position = transform.TransformPoint(RigBones.RootPosition(transform, bone) + offset);
                    socket.rotation = transform.rotation * align * CanonicalRotation(definition);
                    socket.SetParent(bone, true);
                    _sockets.Add(definition.Id, socket);
                }
            }
        }

        public bool TryGetSocket(string id, out Transform socket) => _sockets.TryGetValue(id, out socket);

        /// <summary>
        /// Encaixa uma instância no socket do catálogo, preservando a rotação e a escala de importação.
        /// O que já estiver no socket é devolvido à cena.
        /// </summary>
        public Transform Attach(GameObject item, EquipmentKind kind, string socketId = null)
        {
            var mount = EquipmentSocketCatalog.Mount(kind);
            socketId = socketId ?? mount.DefaultSocket;
            if (!EquipmentSocketCatalog.Accepts(kind, socketId))
                throw new ArgumentException($"{kind} não encaixa em {socketId}.");
            if (!TryGetSocket(socketId, out var socket))
                throw new InvalidOperationException($"{name}: socket ausente {socketId}.");
            if (!EquipmentSocketCatalog.IsSafeScale(RigBones.ToCore(item.transform.localScale)))
                throw new InvalidOperationException($"{item.name}: escala insegura {item.transform.localScale}.");
            var socketScale = socket.lossyScale;
            if (socketScale.x <= 0 || socketScale.y <= 0 || socketScale.z <= 0)
                throw new InvalidOperationException($"{name}: {socketId} tem escala espelhada ou nula {socketScale}.");

            Detach(socketId);
            // Compensa rigs importados em centímetros: o item mantém a escala do personagem.
            var factor = transform.lossyScale.x / socketScale.x;
            var container = new GameObject(RigBones.EquipmentPrefix + socketId).transform;
            container.SetParent(socket, false);
            container.localScale = Vector3.one * factor;
            container.localPosition = RigBones.ToUnity(mount.Position) * factor;
            container.localRotation = RigBones.ToUnity(mount.Rotation);
            item.transform.SetParent(container, false);
            item.transform.localPosition = Vector3.zero;
            _equipped[socketId] = item.transform;
            return container;
        }

        public Transform Detach(string socketId)
        {
            if (!_equipped.TryGetValue(socketId, out var item)) return null;
            _equipped.Remove(socketId);
            if (item == null) return null;
            var container = item.parent;
            item.SetParent(null, true);
            if (container != null) Destroy(container.gameObject);
            return item;
        }

        /// <summary>
        /// Liga roupa ou armadura com skin aos ossos do personagem. A malha deve ter sido feita
        /// sobre o mesmo preset de proporção.
        /// </summary>
        public bool BindSkinned(SkinnedMeshRenderer garment)
        {
            var source = garment.bones;
            var mapped = new Transform[source.Length];
            for (var i = 0; i < source.Length; i++)
            {
                var canonical = source[i] == null ? null : HumanoidSkeletonSpec.ResolveBoneName(source[i].name);
                if (canonical == null || !_bones.TryGetValue(canonical, out mapped[i]))
                {
                    Debug.LogError($"{garment.name}: osso sem correspondência ({source[i]?.name}).", garment);
                    return false;
                }
            }
            garment.bones = mapped;
            if (_bones.TryGetValue("Hips", out var hips)) garment.rootBone = hips;
            return true;
        }

        /// <summary>Rotação de repouso do socket: +Y eixo do item, +Z frente.</summary>
        public static Quaternion CanonicalRotation(SocketDefinition definition) =>
            Quaternion.LookRotation(RigBones.ToUnity(definition.Forward), RigBones.ToUnity(definition.Up));

        /// <summary>Sockets das mãos acompanham o braço em rigs que não estão em T-pose.</summary>
        public static Quaternion SocketAlignment(IReadOnlyDictionary<string, Transform> bones, Transform root,
            SocketDefinition definition)
        {
            if (!definition.Parent.StartsWith("Hand_", StringComparison.Ordinal) ||
                !bones.TryGetValue(definition.Parent, out var hand))
                return Quaternion.identity;
            var side = definition.Parent.Substring(5);
            var from = hand;
            if (!bones.TryGetValue("MiddleProximal_" + side, out var to))
            {
                if (!bones.TryGetValue("LowerArm_" + side, out from)) return Quaternion.identity;
                to = hand;
            }
            var direction = RigBones.RootPosition(root, to) - RigBones.RootPosition(root, from);
            var canonical = RigBones.ToUnity(AnatomicalJointLimits.Frame(definition.Parent).Direction);
            return Quaternion.FromToRotation(canonical, direction);
        }

        /// <summary>Maior desvio, em graus, dos eixos do socket em pose de bind.</summary>
        public static float AxisError(Transform root, Transform socket, SocketDefinition definition, Quaternion align)
        {
            var actual = RigBones.RootRotation(root, socket);
            var expected = align * CanonicalRotation(definition);
            return Mathf.Max(Vector3.Angle(actual * Vector3.up, expected * Vector3.up),
                Vector3.Angle(actual * Vector3.forward, expected * Vector3.forward));
        }

        private float MeasureHeight()
        {
            if (!_bones.TryGetValue("Head", out var head) ||
                !_bones.TryGetValue("Foot_L", out var foot) && !_bones.TryGetValue("Foot_R", out foot))
                return 0;
            var preset = HumanoidSkeletonSpec.Preset(HumanoidSkeletonSpec.DefaultPreset);
            var joints = HumanoidSkeletonSpec.JointPositions(preset);
            var measured = RigBones.RootPosition(transform, head).y - RigBones.RootPosition(transform, foot).y;
            return measured / (joints["Head"].Y - joints["Foot_L"].Y) * preset.Height;
        }
    }
}
