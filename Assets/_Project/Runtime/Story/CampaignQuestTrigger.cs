using UnityEngine;
using UnityEngine.Events;
using UnityEngine.InputSystem;
using VAT.Runtime.World;

namespace VAT.Runtime.Story
{
    [RequireComponent(typeof(Collider))]
    public sealed class CampaignQuestTrigger : MonoBehaviour
    {
        [SerializeField] private CampaignRuntimeController campaign;
        [SerializeField] private string worldAnchorId;
        [SerializeField] private string targetId;
        [SerializeField] private bool completeOnArrival;
        [SerializeField] private InputActionReference interaction;
        [SerializeField] private UnityEvent<string> promptChanged = new UnityEvent<string>();

        private OpenWorldPlayerController playerInside;
        private string currentPrompt;
        private bool ownsActionEnable;

        private void OnEnable()
        {
            if (interaction?.action != null && !interaction.action.enabled)
            {
                interaction.action.Enable();
                ownsActionEnable = true;
            }
        }

        private void OnTriggerStay(Collider other)
        {
            var player = other.GetComponentInParent<OpenWorldPlayerController>();
            if (player == null || campaign == null) return;
            if (playerInside == null) playerInside = player;
            if (playerInside != player) return;
            campaign.TryArrive(worldAnchorId);
            if (completeOnArrival) Interact();
        }

        private void OnTriggerExit(Collider other)
        {
            if (playerInside == null || other.GetComponentInParent<OpenWorldPlayerController>() != playerInside) return;
            playerInside = null;
            SetPrompt(string.Empty);
        }

        private void Update()
        {
            var available = !completeOnArrival && playerInside != null && campaign != null &&
                campaign.CanInteract(targetId, worldAnchorId);
            SetPrompt(available ? campaign.ActiveObjective.Description : string.Empty);
            if (available && (interaction != null ? interaction.action?.WasPressedThisFrame() == true :
                    Keyboard.current?.eKey.wasPressedThisFrame == true))
                Interact();
        }

        public void Interact()
        {
            if (playerInside != null && campaign != null) campaign.TryInteract(targetId, worldAnchorId);
        }

        private void OnDisable()
        {
            if (ownsActionEnable)
            {
                interaction?.action?.Disable();
                ownsActionEnable = false;
            }
            playerInside = null;
            SetPrompt(string.Empty);
        }

        private void SetPrompt(string text)
        {
            if ((currentPrompt ?? string.Empty) == text) return;
            currentPrompt = text;
            promptChanged.Invoke(text);
        }
    }
}
