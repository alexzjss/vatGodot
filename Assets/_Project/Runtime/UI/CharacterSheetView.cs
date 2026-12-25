using System;
using System.Linq;
using UnityEngine;
using UnityEngine.UI;
using VAT.Core.UI;

namespace VAT.Runtime.UI
{
    public sealed class CharacterSheetView
    {
        private readonly MenuCanvasController controller;
        private MenuUi Ui => controller.Ui;
        private CharacterSheetModel Model => controller.Sheet;

        internal CharacterSheetView(MenuCanvasController controller) => this.controller = controller;

        internal void Draw(Transform root)
        {
            var accent = MenuUi.Hex(Model.Hero.GalaxyAccent);
            Ui.Art(root, controller.Atmosphere(Model.Hero.Id), 0, 0, 1, 1, false);
            controller.HeroArt(root, Model.Hero.Id, Model.Pose, .255f, .07f, .643f, .82f,
                Model.PreviewItemId ?? (Model.Tab == SheetTab.Weapon ? Model.Equipped(GearSlot.Weapon) : null));
            Ui.Header(root, "PERSONAGENS    /    NÍVEL " + Model.Level, Model.Hero.Name);
            for (var i = 0; i < Model.VisibleHeroes.Count; i++)
            {
                var id = Model.VisibleHeroes[i];
                string name = MenuCatalog.Heroes.First(hero => hero.Id == id).Name.Split(' ')[0];
                float right = .945f - (Model.VisibleHeroes.Count - 1 - i) * .105f;
                Ui.Button(root, name, () => { Model.SelectHero(id); controller.Render(); }, right - .1f, .865f, right, .923f, Model.Hero.Id == id);
            }
            foreach (SheetTab tab in Enum.GetValues(typeof(SheetTab)))
            {
                float top = .762f - (int)tab * .083f;
                Ui.Button(root, TabName(tab), () => { Model.SelectTab(tab); controller.Render(); },
                    .055f, top - .071f, .245f, top, tab == Model.Tab);
            }
            var card = MenuUi.Surface(root, "Ficha e comparação", MenuUi.Slate, .655f, .14f, .945f, .77f).rectTransform;
            Ui.Label(card, TabName(Model.Tab), 31, accent, .065f, .83f, .95f, .98f);
            if (Model.OpenSlot.HasValue) DrawChoices(card);
            else if (Model.Slots.Count > 0) DrawSlots(card);
            else if (Model.Tab == SheetTab.Attributes)
            {
                Ui.Label(card, $"Vitalidade  {Model.Vitality}\nAtaque        {Model.Attack}\n\nAlmas {Model.Souls}     Pontos {Model.Points}",
                    27, MenuUi.Ivory, .065f, .30f, .95f, .83f);
                Ui.Button(card, Model.CanSpend ? $"Subir de nível · {Model.LevelCost} almas" : "Evolução disponível na fogueira",
                    () => { if (Model.TryLevelUp()) controller.Render(); }, .065f, .10f, .935f, .255f,
                    enabled: Model.CanSpend && Model.Souls >= Model.LevelCost && Model.Level < 100);
            }
            else if (Model.Tab == SheetTab.SkillTree) DrawTree(card);
            else
                Ui.Label(card, Model.Hero.Biography, 25, MenuUi.Ivory, .065f, .20f, .93f, .83f);
            Ui.Label(root, Model.Access == SheetAccess.PauseViewOnly ? "CONSULTA • Ver e comparar" :
                Model.CanSpend ? $"FOGUEIRA • {Model.Souls} almas    {Model.Points} pontos" : "EQUIPE • Equipamento e talentos",
                18, MenuUi.Ivory, .06f, .045f, .57f, .10f);
            Ui.Button(root, Model.OpenSlot.HasValue ? "Fechar lista" : "Voltar", controller.Back, .67f, .045f, .80f, .105f);
            if (Model.Access == SheetAccess.PreBattle && !Model.OpenSlot.HasValue)
                Ui.Button(root, "Continuar", controller.LaunchSelection, .815f, .045f, .945f, .105f, true);
        }

        private void DrawSlots(Transform card)
        {
            for (var i = 0; i < Model.Slots.Count; i++)
            {
                var slot = Model.Slots[i];
                var current = MenuCatalog.Find(Model.Equipped(slot));
                float top = .81f - i * .19f;
                var row = Ui.Button(card, $"{SlotName(slot)}\n{current?.Name ?? "Vazio"}",
                    () => { Model.OpenChoices(slot); controller.Render(); }, .065f, top - .158f, .935f, top);
                if (current != null)
                {
                    controller.Icon(row.transform, current.IconKey, false, .035f, .14f, .19f, .86f);
                    AlignItemLabel(row);
                }
            }
        }

        private void DrawChoices(Transform card)
        {
            var items = Model.Choices.ToArray();
            var list = Ui.Scroll(card, items.Length, 4, .06f, .42f, .94f, .83f);
            var details = Ui.Label(card, "", 19, MenuUi.Ivory, .065f, .14f, .94f, .41f);
            var confirm = Ui.Button(card, "Equipar", () => { if (Model.ConfirmEquip()) controller.Render(); },
                .06f, .035f, .94f, .14f, true, Model.CanEquip);
            var previewMark = Ui.Art(card, null, .72f, .23f, .94f, .40f);
            var equipped = MenuCatalog.Find(Model.Equipped(Model.OpenSlot.Value));
            details.rectTransform.anchorMax = new Vector2(.72f, .41f);
            RawImage[] marks = new RawImage[items.Length];

            void Focus(string id)
            {
                if (!Model.FocusItem(id)) return;
                var item = MenuCatalog.Find(id);
                details.text = $"{item.Description}\nEm uso: {equipped?.Name ?? "nenhum"}";
                if (item.Kind == ItemKind.Weapon)
                    details.text += $"\nGrau: +{Math.Max(0, controller.Inventory.WeaponGrade(id))}";
                controller.Icons.Show(previewMark, id, true);
                for (int i = 0; i < items.Length; i++)
                    if (marks[i] != null) controller.Icons.Show(marks[i], items[i].IconKey, items[i].Id == id);
                confirm.interactable = Model.CanEquip && (Model.Access != SheetAccess.Campfire ||
                    (item.Kind != ItemKind.Skill || Model.HasSkill(id)) &&
                    (item.Kind != ItemKind.Weapon || controller.Inventory.OwnsWeapon(id)));
                controller.ChangeHeroPreview(Model.Hero.Id, Model.Pose, id);
            }

            for (var i = 0; i < items.Length; i++)
            {
                var item = items[i];
                float top = 1 - i / (float)Mathf.Max(4, items.Length);
                var button = Ui.Button(list, item.Name, () => Focus(item.Id), .015f,
                    top - .91f / Mathf.Max(4, items.Length), .985f, top, focus: () => Focus(item.Id));
                marks[i] = controller.Icon(button.transform, item.IconKey, false, .025f, .14f, .195f, .86f);
                AlignItemLabel(button);
            }
            if (items.Length == 0)
            {
                details.text = "Não há itens disponíveis.";
                confirm.interactable = false;
            }
            else Focus(Model.PreviewItemId ?? items[0].Id);
        }

        private void DrawTree(Transform card)
        {
            var skills = Model.Skills.ToArray();
            Ui.Label(card, $"{Model.Points} pontos disponíveis", 20, MenuUi.Muted, .065f, .77f, .95f, .86f);
            var list = Ui.Scroll(card, skills.Length, 5, .065f, .13f, .935f, .76f);
            for (var i = 0; i < skills.Length; i++)
            {
                var skill = skills[i];
                float top = 1 - i / (float)Mathf.Max(5, skills.Length);
                bool known = Model.HasSkill(skill.Id);
                var need = Model.Prerequisite(skill.Id);
                var state = known ? "Aprendida" : need != null && !Model.HasSkill(need) ? "Após " + MenuCatalog.Find(need).Name : "1 ponto";
                var row = Ui.Button(list, $"{skill.Name} · {state}", () => { if (Model.TryUnlockSkill(skill.Id)) controller.Render(); },
                    .01f, top - .18f, .99f, top, known,
                    Model.CanSpend && !known && Model.Points > 0 && (need == null || Model.HasSkill(need)));
                controller.Icon(row.transform, skill.IconKey, known, .025f, .13f, .17f, .88f);
                AlignItemLabel(row);
            }
            if (!Model.CanSpend) Ui.Label(card, "Aprenda novas técnicas na fogueira.", 19, MenuUi.Muted, .065f, .015f, .95f, .12f);
        }

        private static void AlignItemLabel(Button row)
        {
            var text = row.GetComponentInChildren<Text>();
            text.alignment = TextAnchor.MiddleLeft;
            text.rectTransform.anchorMin = new Vector2(.23f, .02f);
        }

        private static string TabName(SheetTab tab) => tab switch
        {
            SheetTab.Attributes => "Atributos", SheetTab.Weapon => "Arma", SheetTab.Techniques => "Técnicas",
            SheetTab.Accessories => "Acessórios", SheetTab.Outfits => "Trajes", SheetTab.SkillTree => "Habilidades",
            _ => "Perfil"
        };

        private static string SlotName(GearSlot slot) => slot switch
        {
            GearSlot.Weapon => "Arma", GearSlot.Ultimate => "Supremo", GearSlot.Outfit => "Traje",
            GearSlot.Accessory1 or GearSlot.Accessory2 or GearSlot.Accessory3 => $"Acessório {(int)slot - (int)GearSlot.Accessory1 + 1}",
            _ => $"Técnica {(int)slot - (int)GearSlot.Technique1 + 1}"
        };
    }
}
