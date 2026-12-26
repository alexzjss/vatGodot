using UnityEngine;
using VAT.Core.Combat;

namespace VAT.Runtime.Demo
{
    public sealed class TrainingDummyController : MonoBehaviour
    {
        public TrainingDummyModel Model { get; private set; }
        public Vector3 Center => transform.position + Vector3.up;
        public Vector3 ChestCenter => torso.TransformPoint(ChestOffset);
        public Vector3 HeadCenter => torso.TransformPoint(HeadOffset);
        public const float ChestRadius = .32f;
        public const float HeadRadius = .155f;
        private static readonly Vector3 ChestOffset = new Vector3(0, .55f, 0);
        private static readonly Vector3 HeadOffset = new Vector3(0, 1.24f, 0);
        private Vector3 home, velocity;
        private Transform torso;
        private Renderer marker;
        private MaterialPropertyBlock tint;
        private float recoil;

        public void Build(TrainingDummyModel model, Material armor, Material target)
        {
            Model = model;
            home = transform.position;
            tint = new MaterialPropertyBlock();
            torso = MikhailHumanoidRig.Anchor("Alvo articulado", transform, Vector3.up * .43f);
            MikhailHumanoidRig.Piece("Base", PrimitiveType.Cylinder, transform,
                new Vector3(0, .10f, 0), new Vector3(.92f, .10f, .92f), armor);
            MikhailHumanoidRig.Piece("Tronco", PrimitiveType.Capsule, torso, ChestOffset,
                new Vector3(2 * ChestRadius, .45f, .33f), armor);
            MikhailHumanoidRig.Piece("Elmo", PrimitiveType.Sphere, torso, HeadOffset,
                new Vector3(2 * HeadRadius, .37f, .29f), armor);
            for (int side = -1; side <= 1; side += 2)
            {
                var arm = MikhailHumanoidRig.Piece("Ombreira", PrimitiveType.Capsule, torso,
                    new Vector3(.42f * side, .64f, 0), new Vector3(.23f, .37f, .24f), armor);
                arm.transform.localRotation = Quaternion.Euler(0, 0, -side * 18);
            }
            var bullseye = MikhailHumanoidRig.Piece("Marca de impacto", PrimitiveType.Cylinder, torso,
                new Vector3(0, .72f, -.184f), new Vector3(.32f, .028f, .32f), target);
            bullseye.transform.localRotation = Quaternion.Euler(90, 0, 0);
            marker = bullseye.GetComponent<Renderer>();
        }

        public void Impact(Vector3 source)
        {
            var direction = Vector3.ProjectOnPlane(transform.position - source, Vector3.up);
            velocity += direction.normalized * Model.TakeKnockback();
            recoil = .22f;
        }

        public void ResetTarget()
        {
            Model.Reset();
            transform.position = home;
            velocity = Vector3.zero;
            recoil = 0;
            torso.localRotation = Quaternion.identity;
            UpdateColor();
        }

        public void Step(float dt)
        {
            if (Model.HitStopRemaining > 0) return;
            var next = transform.position + velocity * dt;
            next.x = Mathf.Clamp(next.x, -6.3f, 6.3f);
            next.z = Mathf.Clamp(next.z, -6.3f, 6.3f);
            transform.position = next;
            velocity = Vector3.MoveTowards(velocity, Vector3.zero, 9 * dt);
            recoil = Mathf.Max(0, recoil - dt);
            float angle = Model.Health == 0 ? -78 : Model.IsStaggered ? -22 : -55 * recoil;
            torso.localRotation = Quaternion.Slerp(torso.localRotation, Quaternion.Euler(angle, 0, 0), 12 * dt);
            UpdateColor();
        }

        private void UpdateColor()
        {
            tint.SetColor("_BaseColor", Model.Health == 0 ? new Color(.28f, .31f, .29f)
                : Model.IsStaggered ? new Color(.96f, .67f, .29f) : new Color(.7f, .25f, .18f));
            marker.SetPropertyBlock(tint);
        }
    }
}
