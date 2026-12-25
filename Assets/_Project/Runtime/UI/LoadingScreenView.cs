using UnityEngine;
using UnityEngine.UI;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    public sealed class LoadingScreenView
    {
        private readonly MenuCanvasController controller;
        private Text status, tipTitle, tipText, progress, dots;
        private RectTransform bar;
        private Button dismiss;
        private MenuUi Ui => controller.Ui;

        internal LoadingScreenView(MenuCanvasController controller) => this.controller = controller;

        internal void Draw(Transform root)
        {
            MenuUi.Surface(root, "Horizonte claro", MenuUi.Ivory, 0, .49f, 1, 1);
            MenuUi.Surface(root, "Divisa dourada", MenuUi.Gold, 0, .487f, 1, .493f);
            Ui.Art(root, controller.Art("logo_mono"), .055f, .73f, .31f, .91f);
            status = Ui.Label(root, "", 22, MenuUi.Slate, .62f, .70f, .945f, .915f, TextAnchor.UpperRight);
            string[] weapons = { "denkirehai", "lancara", "kazerehai" };
            for (var i = 0; i < weapons.Length; i++)
            {
                float x = .35f + .10f * i;
                controller.Icon(root, weapons[i], false, x, .50f, x + .094f, .70f, silhouette: true);
            }
            tipTitle = Ui.Label(root, "", 38, MenuUi.Gold, .07f, .363f, .945f, .466f, style: FontStyle.Bold);
            tipText = Ui.Label(root, "", 24, MenuUi.Ivory, .07f, .165f, .85f, .365f, TextAnchor.UpperLeft);
            progress = Ui.Label(root, "", 19, MenuUi.Muted, .07f, .07f, .66f, .135f);
            MenuUi.Surface(root, "Trilho", MenuUi.CardColor, .07f, .064f, .66f, .073f);
            bar = MenuUi.Surface(root, "Progresso", MenuUi.Gold, .07f, .064f, .07f, .073f).rectTransform;
            dots = Ui.Label(root, "", 22, MenuUi.Gold, .665f, .056f, .77f, .13f, TextAnchor.MiddleCenter);
            Ui.Button(root, "Próxima dica", () => { controller.Loading.NextTip(); Refresh(); }, .78f, .056f, .945f, .13f);
            dismiss = Ui.Button(root, "Voltar", controller.DismissFailedLoading, .78f, .145f, .945f, .208f);
            Refresh();
        }

        internal void Refresh()
        {
            if (status == null) return;
            var model = controller.Loading;
            var party = model.Party;
            status.text = party == null ? "" :
                $"Frascos   {party.Flasks}/{party.FlaskCapacity}\nNível   {party.Level}\nPontos   {party.Points}\nAlmas   {party.Souls}";
            tipTitle.text = model.Failed ? "Não foi possível carregar" : model.Tip?.Title ?? "Carregando";
            tipText.text = model.Failed
                ? (model.Kind == LoadingKind.Boot ? string.Join("\n", model.VisibleBootLog) : model.Stage)
                : model.Tip?.Text ?? "";
            progress.text = model.Failed ? "" : $"{model.Stage ?? "Preparando"}    {model.Progress:P0}";
            bar.anchorMax = new Vector2(.07f + .59f * (float)model.Progress, .073f);
            dismiss.gameObject.SetActive(model.Failed);
            Animate();
        }

        internal void Animate()
        {
            if (dots == null) return;
            dots.text = controller.Loading.Failed ? "" : controller.ReducedMotion ? "•••" :
                new string('•', 1 + (int)(Time.unscaledTime * 4) % 3);
        }
    }
}
