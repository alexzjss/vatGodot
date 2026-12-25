using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public enum SheetTab { Attributes, Weapon, Techniques, Accessories, Outfits, SkillTree, Profile }
    public enum SheetAccess { Armory, PreBattle, PauseViewOnly, Campfire }
    public enum GearSlot { Weapon, Technique1, Technique2, Technique3, Ultimate, Accessory1, Accessory2, Accessory3, Outfit }
    public enum SheetPose { AtEase, ShowWeapon, Cast, Inspect, Turn }

    public sealed class CharacterSheetModel
    {
        private sealed class HeroState
        {
            public int Level = 1;
            public readonly HashSet<string> Skills = new HashSet<string>(StringComparer.Ordinal);
            public readonly Dictionary<GearSlot, string> Equipped = new Dictionary<GearSlot, string>();
        }

        private readonly Dictionary<string, HeroState> heroes = MenuCatalog.Heroes.ToDictionary(hero => hero.Id, _ => new HeroState());
        private readonly MenuInventory inventory;
        private IReadOnlyList<string> visibleHeroes;
        private HeroState State => heroes[Hero.Id];

        public CharacterSheetModel(MenuInventory inventory)
        {
            this.inventory = inventory ?? throw new ArgumentNullException(nameof(inventory));
            foreach (var hero in MenuCatalog.Heroes)
            {
                var gear = heroes[hero.Id].Equipped;
                gear[GearSlot.Weapon] = MenuCatalog.For(hero.Id, ItemKind.Weapon).First().Id;
                var skills = MenuCatalog.For(hero.Id, ItemKind.Skill).Take(3).ToArray();
                for (int i = 0; i < skills.Length; i++)
                {
                    gear[(GearSlot)((int)GearSlot.Technique1 + i)] = skills[i].Id;
                    heroes[hero.Id].Skills.Add(skills[i].Id);
                }
                gear[GearSlot.Ultimate] = MenuCatalog.For(hero.Id, ItemKind.Ultimate).First().Id;
                gear[GearSlot.Outfit] = MenuCatalog.For(hero.Id, ItemKind.Outfit).First().Id;
            }
            Open(SheetAccess.Armory);
        }

        public HeroProfile Hero { get; private set; }
        public IReadOnlyList<string> VisibleHeroes => visibleHeroes;
        public SheetTab Tab { get; private set; }
        public SheetAccess Access { get; private set; }
        public GearSlot? OpenSlot { get; private set; }
        public string PreviewItemId { get; private set; }
        public bool CanSpend => Access == SheetAccess.Campfire;
        public bool CanEquip => Access != SheetAccess.PauseViewOnly;
        public int Level => State.Level;
        public int LevelCost => 100 * Level;
        public int Souls => inventory.Souls;
        public int Points => inventory.Points;
        public int Vitality => Hero.Vitality + (Level - 1) * 10;
        public int Attack => Hero.Attack + (Level - 1) * 2;
        public IEnumerable<MenuItem> Skills => MenuCatalog.For(Hero.Id, ItemKind.Skill);
        public SheetPose Pose => Tab switch
        {
            SheetTab.Weapon => SheetPose.ShowWeapon,
            SheetTab.Techniques => SheetPose.Cast,
            SheetTab.Accessories => SheetPose.Inspect,
            SheetTab.Outfits => SheetPose.Turn,
            _ => SheetPose.AtEase
        };

        public void Open(SheetAccess access, IEnumerable<string> team = null, string preferredHero = null)
        {
            if (!Enum.IsDefined(typeof(SheetAccess), access)) throw new ArgumentOutOfRangeException(nameof(access));
            var ids = (team ?? MenuCatalog.Heroes.Select(hero => hero.Id)).Distinct().ToArray();
            if (ids.Length == 0 || ids.Any(id => !heroes.ContainsKey(id)))
                throw new ArgumentException("A ficha requer pelo menos um herói conhecido.", nameof(team));
            visibleHeroes = Array.AsReadOnly(ids);
            Access = access;
            Tab = SheetTab.Attributes;
            SelectHero(ids.Contains(preferredHero) ? preferredHero : ids[0]);
        }

        public bool SelectHero(string id)
        {
            if (!visibleHeroes.Contains(id)) return false;
            Hero = MenuCatalog.Heroes.First(hero => hero.Id == id);
            Inward();
            return true;
        }

        public void SelectTab(SheetTab tab)
        {
            if (!Enum.IsDefined(typeof(SheetTab), tab)) throw new ArgumentOutOfRangeException(nameof(tab));
            Tab = tab;
            Inward();
        }

        public IReadOnlyList<GearSlot> Slots => Tab switch
        {
            SheetTab.Weapon => new[] { GearSlot.Weapon },
            SheetTab.Techniques => new[] { GearSlot.Technique1, GearSlot.Technique2, GearSlot.Technique3, GearSlot.Ultimate },
            SheetTab.Accessories => new[] { GearSlot.Accessory1, GearSlot.Accessory2, GearSlot.Accessory3 },
            SheetTab.Outfits => new[] { GearSlot.Outfit },
            _ => Array.Empty<GearSlot>()
        };

        public string Equipped(GearSlot slot) => State.Equipped.TryGetValue(slot, out var id) ? id : null;
        public bool HasSkill(string id) => State.Skills.Contains(id);

        public bool OpenChoices(GearSlot slot)
        {
            if (!Slots.Contains(slot)) return false;
            OpenSlot = slot;
            PreviewItemId = Equipped(slot);
            return true;
        }

        public IEnumerable<MenuItem> Choices => OpenSlot.HasValue
            ? MenuCatalog.For(Hero.Id, KindOf(OpenSlot.Value)) : Enumerable.Empty<MenuItem>();

        public bool FocusItem(string id)
        {
            if (!Choices.Any(item => item.Id == id)) return false;
            PreviewItemId = id;
            return true;
        }

        public bool ConfirmEquip()
        {
            if (!CanEquip || !OpenSlot.HasValue || PreviewItemId == null) return false;
            var slot = OpenSlot.Value;
            var kind = KindOf(slot);
            if (Access == SheetAccess.Campfire &&
                ((kind == ItemKind.Skill && !HasSkill(PreviewItemId)) ||
                 (kind == ItemKind.Weapon && !inventory.OwnsWeapon(PreviewItemId)))) return false;
            if (kind == ItemKind.Skill || kind == ItemKind.Accessory)
            {
                var duplicate = Slots.FirstOrDefault(other => other != slot && Equipped(other) == PreviewItemId);
                if (duplicate != GearSlot.Weapon)
                {
                    var previous = Equipped(slot);
                    if (previous == null) State.Equipped.Remove(duplicate);
                    else State.Equipped[duplicate] = previous;
                }
            }
            State.Equipped[slot] = PreviewItemId;
            Inward();
            return true;
        }

        public bool Inward()
        {
            if (!OpenSlot.HasValue) return false;
            OpenSlot = null;
            PreviewItemId = null;
            return true;
        }

        public bool TryLevelUp()
        {
            if (!CanSpend || State.Level == 100 || !inventory.TrySpend(LevelCost, 0)) return false;
            State.Level++;
            return true;
        }

        public string Prerequisite(string id)
        {
            string previous = null;
            foreach (var skill in Skills)
            {
                if (skill.Id == id) return previous;
                previous = skill.Id;
            }
            return null;
        }

        public bool TryUnlockSkill(string id)
        {
            var prerequisite = Prerequisite(id);
            if (!CanSpend || HasSkill(id) || !Skills.Any(skill => skill.Id == id) ||
                (prerequisite != null && !HasSkill(prerequisite)) || !inventory.TrySpend(0, 1)) return false;
            return State.Skills.Add(id);
        }

        private static ItemKind KindOf(GearSlot slot) => slot switch
        {
            GearSlot.Weapon => ItemKind.Weapon,
            GearSlot.Outfit => ItemKind.Outfit,
            GearSlot.Ultimate => ItemKind.Ultimate,
            GearSlot.Accessory1 or GearSlot.Accessory2 or GearSlot.Accessory3 => ItemKind.Accessory,
            _ => ItemKind.Skill
        };
    }
}
