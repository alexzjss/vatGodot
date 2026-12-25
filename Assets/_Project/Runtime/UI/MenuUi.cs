using System;
using UnityEngine;
using UnityEngine.EventSystems;
using UnityEngine.UI;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    internal sealed class MenuUi
    {
        internal static readonly Color Slate = Hex(MenuCatalog.Slate);
        internal static readonly Color Ivory = Hex(MenuCatalog.Ivory);
        internal static readonly Color Gold = Hex(MenuCatalog.Gold);
        internal static readonly Color Muted = Hex("#B7C3D3");
        internal static readonly Color CardColor = Hex("#253650");
        private readonly Font font;

        internal MenuUi(Font font) => this.font = font;
        internal Button FirstButton { get; private set; }
        internal void ResetFocus() => FirstButton = null;
        internal static Color Hex(string hex) => ColorUtility.TryParseHtmlString(hex, out var color) ? color : Color.white;

        internal static RectTransform Rect(Transform parent, string name, float left, float bottom, float right, float top)
        {
            var rect = new GameObject(name, typeof(RectTransform)).GetComponent<RectTransform>();
            rect.SetParent(parent, false);
            rect.anchorMin = new Vector2(left, bottom);
            rect.anchorMax = new Vector2(right, top);
            rect.offsetMin = rect.offsetMax = Vector2.zero;
            return rect;
        }

        internal static Image Surface(Transform parent, string name, Color color, float l, float b, float r, float t)
        {
            var image = Rect(parent, name, l, b, r, t).gameObject.AddComponent<Image>();
            image.color = color;
            image.raycastTarget = false;
            return image;
        }

        internal RawImage Art(Transform parent, Texture texture, float l, float b, float r, float t, bool fit = true)
        {
            var slot = Rect(parent, "Arte", l, b, r, t);
            var area = fit ? Rect(slot, "Proporção original", 0, 0, 1, 1) : slot;
            var image = area.gameObject.AddComponent<RawImage>();
            image.texture = texture;
            image.raycastTarget = false;
            image.enabled = texture != null;
            if (texture != null && fit)
            {
                var fitter = area.gameObject.AddComponent<AspectRatioFitter>();
                fitter.aspectMode = AspectRatioFitter.AspectMode.FitInParent;
                fitter.aspectRatio = (float)texture.width / texture.height;
            }
            return image;
        }

        internal Text Label(Transform parent, string value, int size, Color color, float l, float b, float r, float t,
            TextAnchor alignment = TextAnchor.MiddleLeft, FontStyle style = FontStyle.Normal)
        {
            var label = Rect(parent, "Texto", l, b, r, t).gameObject.AddComponent<Text>();
            label.font = font;
            label.text = value;
            label.fontSize = size;
            label.color = color;
            label.alignment = alignment;
            label.fontStyle = style;
            label.raycastTarget = false;
            label.resizeTextForBestFit = true;
            label.resizeTextMinSize = Mathf.Max(12, size - 8);
            label.resizeTextMaxSize = size;
            label.supportRichText = false;
            return label;
        }

        internal Button Button(Transform parent, string value, Action action, float l, float b, float r, float t,
            bool selected = false, bool enabled = true, Action focus = null, bool ink = false)
        {
            var button = Rect(parent, value, l, b, r, t).gameObject.AddComponent<Button>();
            var image = button.gameObject.AddComponent<Image>();
            if (ink) image.sprite = MenuArtwork.Ink;
            button.targetGraphic = image;
            button.interactable = enabled;
            button.colors = new ColorBlock
            {
                normalColor = selected ? Gold : CardColor,
                highlightedColor = selected ? Gold : Hex("#415675"),
                selectedColor = selected ? Gold : Hex("#415675"),
                pressedColor = Hex("#A2895F"),
                disabledColor = Hex("#283044"), colorMultiplier = 1, fadeDuration = .11f
            };
            var label = Label(button.transform, value, 23, selected ? Slate : Ivory, .05f, .02f, .95f, .98f, TextAnchor.MiddleCenter);
            if (!enabled) label.color = Muted;
            button.onClick.AddListener(() => action?.Invoke());
            button.gameObject.AddComponent<MenuButtonFocus>().Configure(button, focus);
            if (enabled && FirstButton == null) FirstButton = button;
            return button;
        }

        internal void Header(Transform root, string section, string title)
        {
            Label(root, section, 17, Gold, .055f, .89f, .9f, .94f, style: FontStyle.Bold);
            Label(root, title, 42, Ivory, .055f, .815f, .94f, .89f, style: FontStyle.Bold);
            Surface(root, "Filete dourado", Gold, .055f, .806f, .945f, .808f);
        }

        internal RectTransform Scroll(Transform parent, int rows, int visible, float l, float b, float r, float t)
        {
            var box = Rect(parent, "Lista rolável", l, b, r, t);
            var scroll = box.gameObject.AddComponent<ScrollRect>();
            box.gameObject.AddComponent<Image>().color = Slate;
            box.gameObject.AddComponent<RectMask2D>();
            float factor = Mathf.Max(1, (float)rows / visible);
            var content = Rect(box, "Itens", 0, 1 - factor, 1, 1);
            scroll.viewport = box;
            scroll.content = content;
            scroll.horizontal = false;
            scroll.vertical = factor > 1;
            scroll.movementType = ScrollRect.MovementType.Clamped;
            scroll.scrollSensitivity = 42;
            return content;
        }

        internal static void Clear(Transform root)
        {
            for (int index = root.childCount - 1; index >= 0; index--)
            {
                var child = root.GetChild(index);
                child.gameObject.SetActive(false);
                UnityEngine.Object.Destroy(child.gameObject);
            }
        }
    }
}
