using System;
using System.Linq;
using UnityEngine;
using UnityEngine.UI;
using VAT.Core.UI;
using VAT.Core.World;

namespace VAT.Runtime.UI
{
    public sealed class CampSmithyView
    {
        private readonly MenuCanvasController controller;
        private MenuUi Ui => controller.Ui;
        private CampAndSmithyModel Model => controller.Camp;
        private (string Id, int Index) focused;

        internal CampSmithyView(MenuCanvasController controller) => this.controller = controller;

        internal void Draw(Transform root)
        {
            Ui.Art(root, controller.Atmosphere("camp"), 0, 0, 1, 1, false);
            Ui.Header(root, Model.ShowsTabs ? "ACAMPAMENTO" : "EXPLORAÇÃO", Caption(Model.Tab));
            Ui.Label(root, $"{Model.Inventory.Souls} almas    •    {Model.Inventory.Points} pontos",
                21, MenuUi.Gold, .63f, .854f, .945f, .903f, TextAnchor.MiddleRight);
            float left = Model.ShowsTabs ? .231f : .055f;
            if (Model.ShowsTabs)
                foreach (CampTab tab in Enum.GetValues(typeof(CampTab)))
                {
                    float top = .754f - .089f * (int)tab;
                    Ui.Button(root, Caption(tab), () =>
                    {
                        if (!Model.SelectTab(tab)) return;
                        focused = default;
                        controller.Render();
                    }, .055f, top - .074f, .217f, top, tab == Model.Tab);
                }
            var page = MenuUi.Rect(root, "Seção da fogueira", left, .13f, .945f, .767f);
            switch (Model.Tab)
            {
                case CampTab.Smithy: DrawSmithy(page); break;
                case CampTab.Map: DrawMap(page); break;
                case CampTab.Bag: DrawBag(page); break;
                case CampTab.Characters: DrawParty(page, false); break;
                default: DrawParty(page, true); break;
            }
            Ui.Button(root, Model.Tab == CampTab.Bonfire ? "Levantar" : "Voltar", controller.Back, .81f, .043f, .945f, .104f);
        }

        private void DrawParty(Transform root, bool atFire)
        {
            Ui.Label(root, atFire ? $"{controller.CampLabel(Model.CurrentCamp)}   /   DESCANSO" : "O ESQUADRÃO",
                26, MenuUi.Gold, .02f, .86f, .95f, .99f);
            for (int i = 0; i < MenuCatalog.Heroes.Count; i++)
            {
                var hero = MenuCatalog.Heroes[i];
                float left = .02f + i * .322f;
                var card = MenuUi.Surface(root, "Cartão " + hero.Id, MenuUi.Slate, left, .10f, left + .306f, .85f).rectTransform;
                Ui.Art(card, controller.Art(hero.Id), .05f, .18f, .95f, .97f);
                Ui.Button(card, hero.Name, () => controller.OpenCampCharacter(hero.Id), .07f, .06f, .93f, .22f);
            }
        }

        private void DrawSmithy(Transform root)
        {
            Ui.Button(root, "Armas", () => SetCategory(SmithyCategory.Weapons), .015f, .87f, .237f, .99f, Model.Category == SmithyCategory.Weapons);
            Ui.Button(root, "Uso único", () => SetCategory(SmithyCategory.Consumables), .249f, .87f, .471f, .99f, Model.Category == SmithyCategory.Consumables);
            var cells = Model.Grid.GroupBy(cell => cell.Item.Id).ToArray();
            var details = MenuUi.Surface(root, "Custos e ficha", MenuUi.Slate, .603f, .013f, .995f, .846f).rectTransform;
            var heading = Ui.Label(details, "", 28, MenuUi.Gold, .06f, .79f, .94f, .99f);
            var description = Ui.Label(details, "", 20, MenuUi.Ivory, .06f, .55f, .94f, .81f);
            var requirements = MenuUi.Rect(details, "Materiais", .06f, .22f, .95f, .55f);
            var state = Ui.Label(details, "", 18, MenuUi.Muted, .06f, .109f, .95f, .22f);
            var confirm = Ui.Button(details, "Confirmar", Make, .06f, .016f, .94f, .11f, true);
            var seal = Ui.Art(root, null, .025f, .58f, .19f, .842f);
            var preview = controller.HeroArt(root, "shinkai", SheetPose.ShowWeapon, .00f, .029f, .228f, .66f);
            var list = Ui.Scroll(root, cells.Length, 6, .238f, .014f, .585f, .846f);
            var icons = new System.Collections.Generic.Dictionary<(string, int), RawImage>();

            void Make()
            {
                if (Model.TryMake(focused.Id, focused.Index)) controller.Render();
            }

            void Focus(string id, int index)
            {
                var cell = Model.Inspect(id, index);
                if (cell == null) return;
                var item = cell.Item;
                bool weapon = item.Kind == ItemKind.Weapon;
                focused = (id, index);
                heading.text = weapon ? $"{item.Name} +{index}" : item.Name;
                description.text = weapon
                    ? $"{item.Description}\nGrau atual: {(Model.Inventory.OwnsWeapon(id) ? "+" + Model.Inventory.WeaponGrade(id) : "não forjada")}  ·  +{index * 8}% de dano neste grau"
                    : $"{item.Description}\nNo bornal: {Model.Inventory.ConsumableCount(id)}/{Model.Inventory.BagCapacity}";
                state.text = Availability(cell.Availability);
                confirm.interactable = cell.Availability == SmithyAvailability.Ready;
                confirm.GetComponentInChildren<Text>().text = weapon && index != 0 ? "Melhorar" : "Fabricar";
                controller.Icons.Show(seal, id, true);
                string hero = item.HeroId ?? "shinkai";
                controller.ChangeHeroPreview(hero, weapon ? SheetPose.ShowWeapon : SheetPose.Inspect, id, preview);
                foreach (var entry in icons)
                    controller.Icons.Show(entry.Value, entry.Key.Item1, entry.Key == focused);
                MenuUi.Clear(requirements);
                int n = 0;
                foreach (var line in cell.Cost)
                {
                    float top = 1 - n++ * .25f;
                    var owned = Model.Inventory.MaterialCount(line.Key);
                    controller.Icon(requirements, line.Key, false, 0, top - .22f, .16f, top);
                    Ui.Label(requirements, $"{MenuCatalog.Find(line.Key).Name}   {owned}/{line.Value}", 17,
                        owned >= line.Value ? MenuUi.Ivory : MenuUi.Hex("#FA9692"), .18f, top - .23f, 1, top);
                }
                if (cell.Cost.Count == 0)
                    Ui.Label(requirements, "Sem custo para este grau.", 17, MenuUi.Muted, .02f, .5f, 1, 1);
            }

            for (int row = 0; row < cells.Length; row++)
            {
                float height = 1f / Mathf.Max(6, cells.Length);
                float top = 1 - row * height;
                var group = cells[row].ToArray();
                Ui.Label(list, group[0].Item.Name, 16, MenuUi.Ivory, .02f, top - height * .34f, .98f, top);
                for (int col = 0; col < group.Length; col++)
                {
                    var cell = group[col];
                    float x = .025f + col * .158f;
                    var grade = cell.Item.Kind == ItemKind.Weapon ? "+" + cell.Index : (cell.Index + 1).ToString();
                    var button = Ui.Button(list, grade, () => Focus(cell.Item.Id, cell.Index),
                        x, top - height * .94f, x + .151f, top - height * .34f, focus: () => Focus(cell.Item.Id, cell.Index));
                    button.GetComponentInChildren<Text>().alignment = TextAnchor.LowerRight;
                    button.GetComponentInChildren<Text>().resizeTextMaxSize = 15;
                    icons[(cell.Item.Id, cell.Index)] = controller.Icon(button.transform, cell.Item.IconKey, false, .04f, .08f, .74f, .95f);
                }
            }
            var initial = cells.SelectMany(group => group).FirstOrDefault(cell => cell.Item.Id == focused.Id && cell.Index == focused.Index)
                ?? cells.SelectMany(group => group).FirstOrDefault(cell => cell.Availability == SmithyAvailability.Ready)
                ?? cells.SelectMany(group => group).FirstOrDefault();
            if (initial != null) Focus(initial.Item.Id, initial.Index);
            else { heading.text = "Nenhuma receita"; confirm.interactable = false; }
        }

        private void DrawMap(Transform root)
        {
            var map = controller.Map;
            var camps = map.Pins.Values.Where(pin => pin.Kind == MapPinKind.Camp && Model.IsDiscovered(pin.Id)).ToArray();
            var terrain = MenuUi.Surface(root, "Território", MenuUi.Hex("#344A53"), .015f, .07f, .625f, .97f).rectTransform;
            Ui.Art(terrain, controller.Atmosphere("map"), 0, 0, 1, 1, false);
            var side = MenuUi.Surface(root, "Viagem rápida", MenuUi.Slate, .648f, .07f, .987f, .97f).rectTransform;
            Ui.Label(terrain, "N  ↑", 23, MenuUi.Ivory, .04f, .83f, .23f, .97f);
            Ui.Label(side, "Viagem rápida", 29, MenuUi.Gold, .08f, .80f, .93f, .96f);
            if (camps.Length == 0)
            {
                Ui.Label(side, "Nenhuma fogueira descoberta.", 22, MenuUi.Muted, .08f, .52f, .93f, .81f);
                return;
            }
            var list = Ui.Scroll(side, camps.Length, 5, .07f, .055f, .95f, .80f);
            var positions = camps.Select(pin => pin.Position).Append(map.PlayerPosition).ToArray();
            float minX = positions.Min(point => point.X), maxX = positions.Max(point => point.X);
            float minZ = positions.Min(point => point.Z), maxZ = positions.Max(point => point.Z);
            void Pin(System.Numerics.Vector3 position, string caption, Color color)
            {
                float x = .15f + .70f * (maxX - minX < .01f ? .5f : Mathf.InverseLerp(minX, maxX, position.X));
                float y = .17f + .63f * (maxZ - minZ < .01f ? .5f : Mathf.InverseLerp(minZ, maxZ, position.Z));
                Ui.Label(terrain, caption, 19, color, x - .13f, y, x + .13f, y + .12f, TextAnchor.MiddleCenter);
            }
            Pin(map.PlayerPosition, "▲", MenuUi.Hex("#8CCBFF"));
            for (int i = 0; i < camps.Length; i++)
            {
                var camp = camps[i];
                bool current = Model.CurrentCamp == camp.Id;
                float top = 1 - i / (float)Mathf.Max(5, camps.Length);
                Pin(camp.Position, "◆ " + camp.Label, MenuUi.Gold);
                Ui.Button(list, current ? camp.Label + " · Aqui" : camp.Label, () => controller.TryTravel(camp.Id),
                    .01f, top - .92f / Mathf.Max(5, camps.Length), .99f, top,
                    selected: current, enabled: !current && Model.CanFastTravel(camp.Id));
            }
        }

        private void DrawBag(Transform root)
        {
            var items = MenuCatalog.Items.Where(item => item.Kind == ItemKind.Material || item.Kind == ItemKind.Consumable).ToArray();
            Ui.Label(root, "MATERIAIS E USO ÚNICO", 26, MenuUi.Gold, .022f, .86f, .98f, .99f);
            for (int i = 0; i < items.Length; i++)
            {
                var item = items[i];
                float x = .02f + (i % 3) * .326f, top = .84f - (i / 3) * .259f;
                var card = MenuUi.Surface(root, item.Name, MenuUi.Slate, x, top - .228f, x + .302f, top).rectTransform;
                int stock = item.Kind == ItemKind.Material ? Model.Inventory.MaterialCount(item.Id) : Model.Inventory.ConsumableCount(item.Id);
                controller.Icon(card, item.IconKey, false, .04f, .13f, .28f, .88f);
                Ui.Label(card, $"{item.Name}\n× {stock}", 22, MenuUi.Ivory, .31f, .10f, .96f, .90f);
            }
        }

        private void SetCategory(SmithyCategory category)
        {
            if (!Model.SelectCategory(category)) return;
            focused = default;
            controller.Render();
        }

        private static string Caption(CampTab tab) => tab switch
        {
            CampTab.Bonfire => "Fogueira", CampTab.Characters => "Personagens", CampTab.Smithy => "Ferraria", CampTab.Map => "Mapa", _ => "Mochila"
        };

        private static string Availability(SmithyAvailability availability) => availability switch
        {
            SmithyAvailability.Ready => "Pronto para fabricar",
            SmithyAvailability.WrongLocation => "Requer a oficina ou uma fogueira adequada",
            SmithyAvailability.RecipeUnknown => "Receita ainda não encontrada",
            SmithyAvailability.NotNext => "Escolha o próximo grau ou espaço livre",
            SmithyAvailability.BagFull => "O bornal está cheio",
            _ => "Faltam materiais ou almas"
        };
    }
}
