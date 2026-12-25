using UnityEngine;

namespace VAT.Runtime.World
{
    public sealed class WorldPartyPresentation : MonoBehaviour
    {
        private static readonly string[] Heroes = { "shinkai", "thomas", "mikhail" };
        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField] private Transform[] models;

        public void Configure(OpenWorldPlayerController controller, Transform[] visuals)
        {
            player = controller; models = visuals;
        }

        private void OnEnable()
        {
            if (player) player.HeroChanged += Place;
        }

        private void Start()
        {
            if (player) Place(player.State.ActiveHeroId);
        }

        private void OnDisable()
        {
            if (player) player.HeroChanged -= Place;
        }

        private void Place(string hero)
        {
            var side = -1;
            for (var i = 0; i < Heroes.Length && i < models.Length; i++)
            {
                if (!models[i]) continue;
                var active = Heroes[i] == hero;
                models[i].localPosition = active ? Vector3.zero : new Vector3(1.9f * side, 0, -2.1f);
                if (!active) side = 1;
            }
        }
    }
}
