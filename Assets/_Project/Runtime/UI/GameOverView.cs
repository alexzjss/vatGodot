using UnityEngine;
using UnityEngine.UI;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    public sealed class GameOverView
    {
        private readonly MenuCanvasController controller;
        internal GameOverView(MenuCanvasController controller) => this.controller = controller;

        internal void Draw(Transform root)
        {
            var ui = controller.Ui;
            var model = controller.GameOver;
            MenuUi.Surface(root, "Luz de derrota", MenuUi.Hex("#382330"), 0, 0, 1, 1);
            ui.Art(root, controller.Atmosphere("defeat"), 0, 0, 1, 1, false);
            Blade(root, .06f, .09f, .86f, .145f, 22, MenuUi.Hex("#181923"));
            Blade(root, .03f, .13f, .53f, .14f, 25, MenuUi.Gold);
            ui.Art(root, controller.Art(model.PortraitKey), .01f, .12f, .60f, .92f);
            Blade(root, -.05f, .23f, .69f, .28f, 16, MenuUi.Hex("#181923"));
            Blade(root, .48f, .74f, 1.03f, .79f, 13, MenuUi.Hex("#181923"));
            ui.Label(root, model.Opponent ?? "BATALHA", 22, MenuUi.Gold, .57f, .79f, .95f, .87f);
            var title = ui.Label(root, GameOverModel.Title, 61, MenuUi.Hex(GameOverModel.TitleColor),
                .56f, .63f, .95f, .78f, style: FontStyle.BoldAndItalic);
            title.rectTransform.localRotation = Quaternion.Euler(0, 0, GameOverModel.TitleTilt);
            ui.Label(root, "O Esquadrão caiu nesta tentativa.", 24, MenuUi.Ivory, .57f, .54f, .96f, .63f);
            var buttons = new Button[model.Options.Count];

            void Select(int index)
            {
                if (!model.Select(index)) return;
                for (int i = 0; i < buttons.Length; i++)
                {
                    var button = buttons[i];
                    if (button == null) continue;
                    var colors = button.colors;
                    colors.normalColor = colors.selectedColor = colors.highlightedColor = i == index ? MenuUi.Ivory : MenuUi.CardColor;
                    button.colors = colors;
                    button.GetComponentInChildren<Text>().color = i == index ? MenuUi.Slate : MenuUi.Ivory;
                }
            }

            for (int i = 0; i < model.Options.Count; i++)
            {
                int index = i;
                var option = model.Options[i];
                float top = .53f - .10f * i;
                buttons[i] = ui.Button(root, Caption(option), () => { Select(index); controller.ChooseDefeat(option); },
                    .565f, top - .085f, .94f, top, selected: i == model.SelectedIndex, focus: () => Select(index), ink: true);
            }
        }

        private static void Blade(Transform root, float l, float b, float r, float t, float tilt, Color color)
        {
            var strip = MenuUi.Surface(root, "Lâmina", color, l, b, r, t);
            strip.rectTransform.localRotation = Quaternion.Euler(0, 0, tilt);
        }

        private static string Caption(DefeatAction action) => action switch
        {
            DefeatAction.Retry => "Tentar de novo", DefeatAction.RetryPhase => "Retomar a fase",
            DefeatAction.ReturnToCamp => "Voltar ao acampamento", _ => "Menu principal"
        };
    }
}
