using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.Linq;
using VAT.Core.World;

namespace VAT.Core.UI
{
    public enum CampTab { Bonfire, Characters, Smithy, Map, Bag }
    public enum CampAccess { Campfire, Pause, Anvil }
    public enum SmithyCategory { Weapons, Consumables }
    public enum SmithyAvailability { Ready, WrongLocation, RecipeUnknown, NotNext, BagFull, CannotAfford }

    public sealed class MenuInventory
    {
        private readonly Dictionary<string, int> materials = new Dictionary<string, int>();
        private readonly Dictionary<string, int> grades = MenuCatalog.Items
            .Where(item => item.Kind == ItemKind.Weapon && item.HeroId != null).ToDictionary(item => item.Id, _ => 0);
        private readonly Dictionary<string, int> consumables = new Dictionary<string, int>();
        private readonly HashSet<string> recipes = new HashSet<string>();

        public int Souls { get; private set; }
        public int Points { get; private set; }
        public int BagCapacity { get; private set; } = 2;

        public int MaterialCount(string id) => id == "souls" ? Souls : Count(materials, id);
        public int ConsumableCount(string id) => Count(consumables, id);
        public bool OwnsWeapon(string id) => id != null && grades.ContainsKey(id);
        public int WeaponGrade(string id) => OwnsWeapon(id) ? grades[id] : -1;
        public bool KnowsRecipe(string id) => id != null && recipes.Contains(id);

        public void Earn(int souls, int points)
        {
            if (souls < 0 || points < 0) throw new ArgumentOutOfRangeException(souls < 0 ? nameof(souls) : nameof(points));
            int totalSouls = checked(Souls + souls);
            Points = checked(Points + points);
            Souls = totalSouls;
        }

        public void AddMaterial(string id, int amount)
        {
            if (MenuCatalog.Find(id)?.Kind != ItemKind.Material || id == "souls") throw new ArgumentException("Material inválido.", nameof(id));
            if (amount < 0) throw new ArgumentOutOfRangeException(nameof(amount));
            materials[id] = checked(MaterialCount(id) + amount);
        }

        public bool LearnRecipe(string id) => MenuCatalog.Find(id)?.Kind == ItemKind.Consumable && recipes.Add(id);
        public void ExpandBag() => BagCapacity = 4;

        internal bool TrySpend(int souls, int points)
        {
            if (Souls < souls || Points < points) return false;
            Souls -= souls;
            Points -= points;
            return true;
        }

        internal bool CanAfford(IReadOnlyDictionary<string, int> cost) => cost.All(line => MaterialCount(line.Key) >= line.Value);

        internal void Pay(IReadOnlyDictionary<string, int> cost)
        {
            foreach (var line in cost)
                if (line.Key == "souls") Souls -= line.Value;
                else materials[line.Key] -= line.Value;
        }

        internal void SetGrade(string id, int grade) => grades[id] = grade;
        internal void AddConsumable(string id) => consumables[id] = ConsumableCount(id) + 1;

        private static int Count(Dictionary<string, int> stock, string id) =>
            id != null && stock.TryGetValue(id, out int count) ? count : 0;
    }

    public sealed class SmithyCell
    {
        internal SmithyCell(MenuItem item, int index, IReadOnlyDictionary<string, int> cost, SmithyAvailability availability)
        {
            Item = item; Index = index; Cost = cost; Availability = availability;
        }

        public MenuItem Item { get; }
        public int Index { get; }
        public IReadOnlyDictionary<string, int> Cost { get; }
        public SmithyAvailability Availability { get; }
    }

    public sealed class CampAndSmithyModel
    {
        public const int MaxGrade = 5;

        private static readonly IReadOnlyDictionary<string, int>[] UpgradeCosts =
        {
            Cost(100, ("steel", 3)), Cost(220, ("steel", 5)), Cost(420, ("steel", 7), ("bone", 3)),
            Cost(700, ("steel", 9), ("frost", 2), ("amber", 1)), Cost(1100, ("steel", 12), ("horn", 3), ("amber", 2))
        };
        private static readonly IReadOnlyDictionary<string, int> NoCost = Cost(0);
        private static readonly IReadOnlyDictionary<string, IReadOnlyDictionary<string, int>> Recipes =
            new Dictionary<string, IReadOnlyDictionary<string, int>>
            {
                ["geada"] = Cost(400, ("frost", 5), ("steel", 6)),
                ["chifre"] = Cost(600, ("horn", 5), ("steel", 6)),
                ["frasco"] = Cost(0, ("frost", 1)),
                ["oleo"] = Cost(0, ("bone", 2)),
                ["isca"] = Cost(0, ("horn", 1), ("bone", 1))
            };

        private readonly OpenWorldState world;
        public MenuInventory Inventory { get; }
        public CampTab Tab { get; private set; }
        public CampAccess Access { get; private set; }
        public SmithyCategory Category { get; private set; }
        public bool ShowsTabs => Access == CampAccess.Campfire;
        public bool WeaponForge { get; private set; }
        public string CurrentCamp => world.LastCampId;

        public CampAndSmithyModel(OpenWorldState world, MenuInventory inventory)
        {
            this.world = world ?? throw new ArgumentNullException(nameof(world));
            Inventory = inventory ?? throw new ArgumentNullException(nameof(inventory));
            OpenStandalone(CampAccess.Pause, CampTab.Bag);
        }

        public bool OpenCampfire(string id, bool hasForge)
        {
            if (string.IsNullOrWhiteSpace(id) || !world.TryRestAtCamp(id)) return false;
            Access = CampAccess.Campfire;
            WeaponForge = hasForge;
            Tab = CampTab.Bonfire;
            Category = SmithyCategory.Weapons;
            return true;
        }

        public void OpenStandalone(CampAccess access, CampTab tab)
        {
            if (access != CampAccess.Pause && access != CampAccess.Anvil) throw new ArgumentOutOfRangeException(nameof(access));
            if (!Enum.IsDefined(typeof(CampTab), tab) || tab == CampTab.Bonfire ||
                (access == CampAccess.Anvil && tab != CampTab.Smithy)) throw new ArgumentOutOfRangeException(nameof(tab));
            Access = access;
            WeaponForge = access == CampAccess.Anvil;
            Tab = tab;
            Category = SmithyCategory.Weapons;
        }

        public bool SelectTab(CampTab tab)
        {
            if (!ShowsTabs || !Enum.IsDefined(typeof(CampTab), tab)) return false;
            Tab = tab;
            return true;
        }

        public bool SelectCategory(SmithyCategory category)
        {
            if (Tab != CampTab.Smithy || !Enum.IsDefined(typeof(SmithyCategory), category)) return false;
            Category = category;
            return true;
        }

        public IEnumerable<SmithyCell> Grid => Tab != CampTab.Smithy ? Enumerable.Empty<SmithyCell>() :
            MenuCatalog.Items.Where(item => item.Kind == (Category == SmithyCategory.Weapons ? ItemKind.Weapon : ItemKind.Consumable))
                .SelectMany(item => Enumerable.Range(0, item.Kind == ItemKind.Weapon ? MaxGrade + 1 : 4)
                    .Select(index => Inspect(item.Id, index)));

        public SmithyCell Inspect(string id, int index)
        {
            var item = MenuCatalog.Find(id);
            if (item == null || (item.Kind != ItemKind.Weapon && item.Kind != ItemKind.Consumable) ||
                index < 0 || index > (item.Kind == ItemKind.Weapon ? MaxGrade : 3)) return null;

            if (item.Kind == ItemKind.Weapon)
            {
                int grade = Inventory.WeaponGrade(id);
                var cost = index == 0 ? (Recipes.TryGetValue(id, out var recipe) ? recipe : NoCost) : UpgradeCosts[index - 1];
                var status = !WeaponForge || world.InCombat || world.InDeepWater ? SmithyAvailability.WrongLocation :
                    index != grade + 1 ? SmithyAvailability.NotNext : PaymentStatus(cost);
                return new SmithyCell(item, index, cost, status);
            }

            var price = Recipes[id];
            var state = Access != CampAccess.Campfire || world.InCombat || world.InDeepWater ? SmithyAvailability.WrongLocation :
                !Inventory.KnowsRecipe(id) ? SmithyAvailability.RecipeUnknown :
                index >= Inventory.BagCapacity || Inventory.ConsumableCount(id) >= Inventory.BagCapacity ? SmithyAvailability.BagFull :
                index != Inventory.ConsumableCount(id) ? SmithyAvailability.NotNext : PaymentStatus(price);
            return new SmithyCell(item, index, price, state);
        }

        public bool TryMake(string id, int index)
        {
            if (Tab != CampTab.Smithy) return false;
            var cell = Inspect(id, index);
            if (cell?.Availability != SmithyAvailability.Ready ||
                (Category == SmithyCategory.Weapons) != (cell.Item.Kind == ItemKind.Weapon)) return false;
            Inventory.Pay(cell.Cost);
            if (cell.Item.Kind == ItemKind.Weapon) Inventory.SetGrade(id, index);
            else Inventory.AddConsumable(id);
            return true;
        }

        public bool IsDiscovered(string id) => world.IsCampDiscovered(id);
        public bool CanFastTravel(string id) => Tab == CampTab.Map && ShowsTabs && !world.InCombat &&
            !world.InDeepWater && !string.IsNullOrWhiteSpace(id) && IsDiscovered(id);
        public bool TryFastTravel(string id) => CanFastTravel(id) && world.TryFastTravel(id);

        private SmithyAvailability PaymentStatus(IReadOnlyDictionary<string, int> cost) =>
            Inventory.CanAfford(cost) ? SmithyAvailability.Ready : SmithyAvailability.CannotAfford;

        private static IReadOnlyDictionary<string, int> Cost(int souls, params (string Id, int Amount)[] materials)
        {
            var values = materials.ToDictionary(line => line.Id, line => line.Amount);
            if (souls > 0) values.Add("souls", souls);
            return new ReadOnlyDictionary<string, int>(values);
        }
    }
}
