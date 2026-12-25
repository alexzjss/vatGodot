using System;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;

namespace VAT.Runtime.UI
{
    public sealed class MenuButtonFocus : MonoBehaviour, IPointerEnterHandler, ISelectHandler
    {
        private Button button;
        private Action focus;

        internal void Configure(Button target, Action onFocus)
        {
            button = target;
            focus = onFocus;
        }

        public void OnPointerEnter(PointerEventData eventData)
        {
            if (button != null && button.interactable) EventSystem.current?.SetSelectedGameObject(gameObject);
        }

        public void OnSelect(BaseEventData eventData)
        {
            if (button == null || !button.interactable) return;
            var scroll = GetComponentInParent<ScrollRect>();
            if (scroll != null && scroll.vertical)
            {
                Canvas.ForceUpdateCanvases();
                var bounds = RectTransformUtility.CalculateRelativeRectTransformBounds(scroll.viewport, transform);
                var view = scroll.viewport.rect;
                var span = scroll.content.rect.height - view.height;
                if (span > 0 && bounds.min.y < view.yMin)
                    scroll.verticalNormalizedPosition = Mathf.Clamp01(scroll.verticalNormalizedPosition - (view.yMin - bounds.min.y) / span);
                else if (span > 0 && bounds.max.y > view.yMax)
                    scroll.verticalNormalizedPosition = Mathf.Clamp01(scroll.verticalNormalizedPosition + (bounds.max.y - view.yMax) / span);
            }
            focus?.Invoke();
        }
    }
}
