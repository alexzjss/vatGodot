using System;
using System.Collections.Generic;
using UnityEngine;
using VAT.Core.Audio;
using VAT.Runtime.World;

namespace VAT.Runtime.Audio
{
    /// <summary>
    /// Liga o jogo à trilha em camadas. No mundo aberto, ameaças próximas puxam a tensão e o estado de combate do
    /// jogador puxa a luta; em arenas, use SetBattle.
    /// </summary>
    [DisallowMultipleComponent]
    public sealed class DynamicMusicController : MonoBehaviour
    {
        [SerializeField] private AudioManager audioManager;
        [SerializeField] private OpenWorldPlayerController player;
        [SerializeField, Min(0)] private float tensionEnterRadius = 18;
        [SerializeField, Min(0)] private float tensionExitRadius = 23;

        private readonly List<Transform> threats = new List<Transform>();
        private MusicDirector director;
        private double lastTime;
        private bool battle;
        private bool bossFight;
        private bool near;
        private bool silenced;

        public MusicState State => director?.State ?? MusicState.Exploration;

        public void Configure(AudioManager manager, OpenWorldPlayerController worldPlayer = null)
        {
            audioManager = manager;
            player = worldPlayer;
        }

        public void AddThreat(Transform threat)
        {
            if (threat != null && !threats.Contains(threat)) threats.Add(threat);
        }

        public void RemoveThreat(Transform threat) => threats.Remove(threat);

        public void SetBattle(bool active, bool boss = false)
        {
            battle = active;
            bossFight = boss;
        }

        public void SetSilenced(bool value) => silenced = value;

        private void Start()
        {
            if (audioManager == null) audioManager = AudioManager.Instance;
            if (audioManager == null || audioManager.Catalog == null)
            {
                Debug.LogError("VAT: DynamicMusicController sem AudioManager.", this);
                enabled = false;
                return;
            }
            director = new MusicDirector(audioManager.Catalog.Music.Bpm);
            lastTime = audioManager.MusicStartTime;
        }

        private void Update()
        {
            // o relógio do diretor é o do áudio, para a entrada cair no tempo da música
            double now = Math.Max(lastTime, AudioSettings.dspTime);
            float delta = (float)(now - lastTime);
            lastTime = now;

            director.Tick(delta, new MusicContext
            {
                ThreatNearby = IsThreatNearby(),
                InCombat = battle || (player != null && player.State.InCombat),
                BossFight = bossFight,
                Silenced = silenced
            });
            foreach (MusicLayer layer in Enum.GetValues(typeof(MusicLayer)))
                audioManager.SetLayerGain(layer, director.Gain(layer));
        }

        private bool IsThreatNearby()
        {
            var origin = player != null ? player.transform.position : transform.position;
            float radius = near ? tensionExitRadius : tensionEnterRadius;
            near = false;
            for (int i = threats.Count - 1; i >= 0; i--)
            {
                if (threats[i] == null) threats.RemoveAt(i);
                else if (threats[i].gameObject.activeInHierarchy &&
                         (threats[i].position - origin).sqrMagnitude <= radius * radius) near = true;
            }
            return near;
        }
    }
}
