using UnityEngine;
using VAT.Core.Audio;
using VAT.Core.Story;
using VAT.Runtime.VerticalSlice;

namespace VAT.Runtime.Audio
{
    /// <summary>Acompanha o fluxo da vertical slice: diálogo, batalha contra o chefe, troca de herói e desfecho.</summary>
    [DisallowMultipleComponent]
    public sealed class VerticalSliceAudio : MonoBehaviour
    {
        [SerializeField] private PrologueVerticalSliceController slice;
        [SerializeField] private DynamicMusicController music;

        private PrologueSliceState? state;
        private DialogueNode line;
        private int hero;

        public void Configure(PrologueVerticalSliceController controller, DynamicMusicController musicController)
        {
            slice = controller;
            music = musicController;
        }

        private void LateUpdate()
        {
            var flow = slice == null ? null : slice.Flow;
            var audioManager = AudioManager.Instance;
            if (flow == null || music == null || audioManager == null) return;

            if (flow.State != state)
            {
                Enter(flow.State, audioManager);
                state = flow.State;
                hero = flow.Party.ActiveIndex;
            }
            else if (flow.State == PrologueSliceState.IntroDialogue && flow.CurrentDialogue != line)
                audioManager.PlayUi("ui.page");
            else if (flow.State == PrologueSliceState.BattleActive && flow.Party.ActiveIndex != hero)
            {
                hero = flow.Party.ActiveIndex;
                audioManager.PlayUi("ui.swap");
            }
            line = flow.CurrentDialogue;
        }

        private void Enter(PrologueSliceState next, AudioManager audioManager)
        {
            bool fighting = next == PrologueSliceState.BattleActive;
            bool over = next == PrologueSliceState.Victory || next == PrologueSliceState.Defeat;
            if (next == PrologueSliceState.IntroDialogue) audioManager.Ducker.Hold(DuckReason.Dialogue);
            else audioManager.Ducker.Release(DuckReason.Dialogue);

            music.SetBattle(fighting, fighting);
            music.SetSilenced(over);
            if (over) audioManager.PlayStinger(next == PrologueSliceState.Victory ? "victory" : "defeat");
            else audioManager.StopStinger();
            if (!fighting) return;
            if (state != null) audioManager.PlayUi("ui.confirm");
            audioManager.Play("boss.roar", null, 0.4f);
        }
    }
}
