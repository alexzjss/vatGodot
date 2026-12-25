using System;
using System.Collections.Generic;
using System.Linq;

namespace VAT.Core.UI
{
    public enum ItemKind { Weapon, Skill, Ultimate, Accessory, Outfit, Consumable, Material }

    public sealed class MenuItem
    {
        internal MenuItem(string id, string name, ItemKind kind, string description, string heroId)
        {
            Id = id; Name = name; Kind = kind; Description = description; HeroId = heroId;
        }

        public string Id { get; }
        public string IconKey => Id;
        public string Name { get; }
        public ItemKind Kind { get; }
        public string Description { get; }
        public string HeroId { get; }
    }

    public sealed class HeroProfile
    {
        internal HeroProfile(string id, string name, string accent, int vitality, int attack, string biography)
        {
            Id = id; Name = name; GalaxyAccent = accent; Vitality = vitality; Attack = attack; Biography = biography;
        }

        public string Id { get; }
        public string Name { get; }
        public string GalaxyAccent { get; }
        public int Vitality { get; }
        public int Attack { get; }
        public string Biography { get; }
    }

    public static class MenuCatalog
    {
        public const string Slate = "#141D31";
        public const string Ivory = "#F2EBD9";
        public const string Gold = "#D2B47D";

        public static IReadOnlyList<HeroProfile> Heroes { get; } = Array.AsReadOnly(new[]
        {
            new HeroProfile("shinkai", "Shinkai Black", "#E8BE6C", 100, 21, "De Domino City, conduz os raios do Raijin com a katana Denkirehai."),
            new HeroProfile("thomas", "Thomas", "#C28DF1", 115, 19, "De Battoran, domina a Lança da Criação e o Disparo do Orgulho."),
            new HeroProfile("mikhail", "Mikhail", "#76D5CC", 105, 20, "De Saint Mundus, maneja Kazerehai e as artes do vento.")
        });

        public static IReadOnlyList<MenuItem> Items { get; } = Array.AsReadOnly(new[]
        {
            Item("denkirehai", "Katana Denkirehai", ItemKind.Weapon, "Canaliza o Raijin pela lâmina.", "shinkai"),
            Item("celeste", "Espada Celeste do Trovão", ItemKind.Weapon, "Chokuto entregue por Benjamin.", "shinkai"),
            Item("osso", "Faca de Osso", ItemKind.Weapon, "Arma secundária das caçadas.", "shinkai"),
            Item("lancara", "Lança da Criação", ItemKind.Weapon, "A lança de Thomas.", "thomas"),
            Item("duolamina", "Lâmina Duo da Tempestade", ItemKind.Weapon, "Arma dupla de Thomas.", "thomas"),
            Item("kazerehai", "Kazerehai", ItemKind.Weapon, "A katana de Mikhail.", "mikhail"),
            Item("starcutter", "Star Cutter", ItemKind.Weapon, "Uma lâmina de ponta recortada.", "mikhail"),
            Item("rubra", "Espada Rubra", ItemKind.Weapon, "Uma espada larga de gume serrilhado.", "mikhail"),
            Item("geada", "Lâmina de Geada", ItemKind.Weapon, "Espada forjada de aço e gelo."),
            Item("chifre", "Machado de Chifre", ItemKind.Weapon, "Machado moldado na forja."),
            Item("raijin", "Raijin", ItemKind.Skill, "Acelera o corpo com raios amarelos.", "shinkai"),
            Item("indra", "Indra", ItemKind.Skill, "Desfere um corte carregado de trovão.", "shinkai"),
            Item("tsukuyomi", "Tsukuyomi", ItemKind.Skill, "Submete o adversário à ilusão.", "shinkai"),
            Item("dragao", "Punho do Dragão", ItemKind.Skill, "Golpeia de perto com o punho.", "shinkai"),
            Item("kai", "Kai", ItemKind.Skill, "Rompe a ilusão que o prende.", "shinkai"),
            Item("hekireki", "Raijin: Hekireki Issen", ItemKind.Skill, "Avança num corte singular de trovão.", "thomas"),
            Item("enbu", "Enbu", ItemKind.Skill, "Encadeia cortes em movimento.", "thomas"),
            Item("exzeram", "Exzeram", ItemKind.Skill, "Expulsa o inimigo com magia.", "thomas"),
            Item("disarmare", "Disarmare", ItemKind.Skill, "Arranca a arma da mão do oponente.", "thomas"),
            Item("clymutare", "Clymutare", ItemKind.Skill, "Conjura magia nas mãos.", "thomas"),
            Item("eakatta", "Eakatta", ItemKind.Skill, "Ataca com a lâmina de Kazerehai.", "mikhail"),
            Item("windblade", "Fūhaku: Lâmina de Vendaval", ItemKind.Skill, "Lança um corte de vento que vai e volta.", "mikhail"),
            Item("kumoze", "Kumoze: Marca da Nuvem", ItemKind.Skill, "Marca o alvo com a nuvem.", "mikhail"),
            Item("wakaze", "Wakaze", ItemKind.Skill, "Colhe o vento numa esfera na palma.", "mikhail"),
            Item("andarceleste", "Andar Celeste", ItemKind.Skill, "O vento sob os pés alonga o salto.", "mikhail"),
            Item("canhao-raios", "Canhão de Raios", ItemKind.Ultimate, "Projeta um feixe de trovão.", "shinkai"),
            Item("orgulho", "Disparo do Orgulho", ItemKind.Ultimate, "Dispara energia concentrada na ponta dos dedos.", "thomas"),
            Item("cataclismo", "Cataclismo", ItemKind.Ultimate, "Desata um vendaval devastador.", "mikhail"),
            Item("amuleto", "Amuleto do Feiticeiro", ItemKind.Accessory, "Um amuleto de proteção."),
            Item("talisma", "Talismã da Caça", ItemKind.Accessory, "Um pendente usado nas caçadas."),
            Item("casaco", "Casaco de Domino City", ItemKind.Outfit, "Traje do prólogo de Shinkai.", "shinkai"),
            Item("manto-trovao", "Manto do Trovão", ItemKind.Outfit, "Um manto marcado pela tempestade.", "shinkai"),
            Item("battoran", "Roupa de Battoran", ItemKind.Outfit, "Traje do prólogo de Thomas.", "thomas"),
            Item("manto-sombra", "Manto da Sombra", ItemKind.Outfit, "Manto fechado de Thomas.", "thomas"),
            Item("saint-mundus", "Roupa de Saint Mundus", ItemKind.Outfit, "Traje do prólogo de Mikhail.", "mikhail"),
            Item("manto-neblina", "Manto da Neblina", ItemKind.Outfit, "Manto leve de viagem.", "mikhail"),
            Item("uniforme", "Uniforme do Esquadrão", ItemKind.Outfit, "Uniforme comum do Esquadrão."),
            Item("frasco", "Frasco de Geada", ItemKind.Consumable, "Congela uma passagem sobre a água."),
            Item("oleo", "Óleo de Cova", ItemKind.Consumable, "Protege a chama da chuva."),
            Item("isca", "Isca de Chifre", ItemKind.Consumable, "Atrai criaturas próximas."),
            Item("steel", "Aço velho", ItemKind.Material, "Metal usado na ferraria."),
            Item("bone", "Osso de cova", ItemKind.Material, "Matéria de fabricação."),
            Item("frost", "Coração de gelo", ItemKind.Material, "Cristal gelado."),
            Item("horn", "Chifre de demônio", ItemKind.Material, "Matéria de fabricação."),
            Item("amber", "Âmbar dourado", ItemKind.Material, "Resina endurecida."),
            Item("souls", "Almas", ItemKind.Material, "Permitem investir no nível e na ferraria.")
        });

        private static readonly Dictionary<string, MenuItem> ById = Items.ToDictionary(item => item.Id);
        public static MenuItem Find(string id) => id != null && ById.TryGetValue(id, out var item) ? item : null;
        public static IEnumerable<MenuItem> For(string hero, ItemKind kind) =>
            Items.Where(item => item.Kind == kind && (item.HeroId == null || item.HeroId == hero));

        private static MenuItem Item(string id, string name, ItemKind kind, string text, string hero = null) =>
            new MenuItem(id, name, kind, text, hero);
    }
}
