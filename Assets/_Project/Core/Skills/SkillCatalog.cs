using System;
using System.Collections.Generic;
using System.Linq;
using static VAT.Core.Skills.SkillCategory;
using static VAT.Core.Skills.SkillCharacterId;
using static VAT.Core.Skills.SkillElement;

namespace VAT.Core.Skills
{
    public static class SkillCatalog
    {
        private enum Gesture { Draw, Sweep, Overhead, Dash, Dodge, Guard, Burst, Aim, Beam, Punch, Kick, Grapple, Orb, Eye, Whip, Spin, Leap, Plant }
        private const string Zenitsu = "Demon Slayer — Zenitsu, Thunderclap and Flash";
        private const string Rengoku = "Demon Slayer — Rengoku, Respiração das Chamas";
        private const string Tanjiro = "Demon Slayer — Tanjiro, Hinokami Kagura";
        private const string Sanemi = "Demon Slayer — Sanemi, Respiração do Vento";
        private const string Sasuke = "Naruto — Sasuke, Chidori";
        private const string Itachi = "Naruto — Itachi, Tsukuyomi";
        private const string Rasengan = "Naruto — Naruto, Rasengan";
        private const string Kamehameha = "Dragon Ball — Goku, Kamehameha";
        private const string DragonFist = "Dragon Ball — Goku, Punho do Dragão";
        private const string Vegeta = "Dragon Ball — Vegeta, Big Bang Attack";
        private const string RockLee = "Naruto — Rock Lee, Lótus Primária";

        public static IReadOnlyList<SkillAnimationSpec> All { get; } = Array.AsReadOnly(new[]
        {
            Make(Shinkai, "lamina_de_indra", "Lâmina de Indra", Buff, Lightning, 40, 0, Gesture.Draw, .42f, .26f, .20f, .24f, 0, Sasuke,
                "A mão recolhe a carga junto à guarda; um núcleo azul percorre o fio, ramifica na ponta e escorre em faíscas pelos nós dos dedos.", "indra_fio"),
            Make(Shinkai, "manto_da_tempestade", "Manto da Tempestade", Buff, Lightning, 35, 0, Gesture.Burst, .33f, .27f, .22f, .28f, 0, Zenitsu,
                "Abaixado, infla o peito e abre os braços; veios elétricos envolvem as costas como um manto e um duplo residual fica no chão.", "manto_duplo"),
            Make(Shinkai, "passo_trovejante", "Passo Trovejante", Movement, Lightning, 18, 0, Gesture.Dash, .05f, .22f, .06f, .09f, .035f, Zenitsu,
                "Carrega a perna traseira, some num fio amarelo e reaparece em base baixa. O risco atravessa o adversário antes de virar faíscas.", "passo_travessia", z:5.6f, blink:true, safe:true),
            Make(Shinkai, "cintilacao", "Cintilação", Counter, Lightning, 25, 0, Gesture.Guard, .23f, .32f, .18f, .22f, 0, Zenitsu,
                "Cotovelos rente ao corpo, peso nos calcanhares; pulsos azuis marcam o último instante de defesa e um arco curto responde à abertura.", "cintilacao_reflexo"),
            Make(Shinkai, "absorver_carga", "Absorver Carga", Counter, Lightning, 0, 3, Gesture.Guard, .09f, .30f, .14f, .23f, 0, Sasuke,
                "Recebe a força nos antebraços sem travar o cotovelo; o raio colapsa para a mão em três anéis de carga.", "carga_recolhida", safe:true, effort:.7f),
            Make(Shinkai, "descarga", "Descarga", Active, Lightning, 0, 0, Gesture.Burst, .36f, .34f, .32f, .46f, .18f, Vegeta,
                "Comprime a carga junto ao esterno, firma os pés e abre as mãos; raios radiais passam rente ao piso e racham a poeira.", "descarga_radial", special:true, safe:true),
            Make(Shinkai, "disparo_eletrico", "Disparo Elétrico", Active, Lightning, 40, 0, Gesture.Aim, .42f, .16f, .21f, .35f, .08f, "Sword Art Online — Sinon, disparo de precisão",
                "A coronha repousa no ombro, outra mão sustenta a arma; o recuo dobra os cotovelos, a bala risca uma linha e a segunda faísca ocorre no alvo.", "indra_projétil"),
            Make(Shinkai, "raijin", "Raijin", Active, Lightning, 35, 0, Gesture.Dash, .29f, .36f, .30f, .40f, .10f, Zenitsu,
                "Carrega o arranque no pé traseiro e atravessa a guarda com a katana baixa; o raio dourado fica atrás do fio e a passada seguinte freia.", "raijin_corte", z:4.1f, special:true, safe:true),
            Make(Shinkai, "raijin_superior", "Raijin Superior", Active, Lightning, 60, 9, Gesture.Overhead, .36f, .57f, .28f, .46f, .16f, Zenitsu,
                "Impulsiona das duas pernas, recolhe a lâmina sobre o ombro e desce atrás do alvo. Um raio vertical encontra a ponta na aterrissagem.", "raijin_queda", z:3.8f, y:1.65f, special:true, safe:true, lateImpact:true),
            Make(Shinkai, "mil_trovoes", "Mil Trovões", Ultimate, Lightning, 100, 0, Gesture.Sweep, .32f, .99f, .40f, .45f, .18f, Zenitsu,
                "Cortes alternam com passos curtos e replantio; trilhas finas cercam o alvo até estancar num raio ramificado que desce do céu.", "mil_trovoes", z:3.6f, special:true, hits:6),
            Make(Shinkai, "forma_dourada_caca_relampago", "Caça-Relâmpago", Form, Lightning, 35, 0, Gesture.Beam, .68f, .73f, .25f, .36f, .09f, Kamehameha,
                "Na Forma Dourada, a carga gira junto à cintura; gira o quadril, avança as duas palmas e sustenta o feixe serrilhado até recolher a guarda.", "caca_feixe", special:true),
            Make(Shinkai, "forma_dourada_azrael", "Azrael", Form, Lightning, 55, 0, Gesture.Sweep, .21f, .98f, .31f, .32f, .13f, Tanjiro,
                "Na Forma Dourada, seis cortes de alturas alternadas mantêm a mão no cabo; o último abre um arco largo de ouro sem torcer o punho.", "azrael_seis_cortes", z:3.2f, special:true, hits:6, effort:1.12f),
            Make(Shinkai, "punho_do_dragao", "Punho do Dragão", Active, Aura, 0, 0, Gesture.Punch, .38f, .38f, .32f, .35f, .14f, DragonFist,
                "Afunda o quadril, gira o tronco e sobe o punho em diagonal; uma cabeça de dragão de aura nasce na mão e dissolve em escamas de luz.", "dragao_aura", z:1.5f, special:true, effort:1.12f),
            Make(Shinkai, "kai", "Kai", Buff, Aura, 0, 0, Gesture.Burst, .58f, .30f, .27f, .39f, 0, "Dragon Ball — liberação de ki",
                "Inspira com punhos fechados junto às costelas; solta toda a aura abrindo a base, detritos sobem e uma coluna de luz perde pressão aos poucos.", "kai_coluna", special:true, effort:.8f),

            Make(Thomas, "chute_doentio", "Chute Doentio", Active, Poison, 32, 0, Gesture.Kick, .36f, .20f, .24f, .54f, .15f, "Naruto — Rock Lee, Vendaval da Folha",
                "Descarrega o peso no pé de apoio, eleva o joelho antes de estender a perna e puxa de volta. A sola arrasta vapor venenoso até o impacto.", "chute_veneno", z:.65f, special:true),
            Make(Thomas, "inconsciencia", "Inconsciência", Buff, Poison, 45, 0, Gesture.Burst, .54f, .33f, .29f, .38f, 0, "Naruto — Rock Lee, Portões Internos",
                "O queixo cai e as mãos perdem tensão; a base se abre antes da explosão de aura, que fica colada ao tronco em vez de anunciar um golpe.", "inconsciencia_manto", special:true, effort:.68f),
            Make(Thomas, "esquiva_doentia", "Esquiva Doentia", Movement, Poison, 12, 0, Gesture.Dodge, .04f, .26f, .06f, .08f, 0, Zenitsu,
                "Projeta o quadril para o lado e recolhe os braços; passa em um borrão de névoa e amortiza no pé exterior, deixando vapor no caminho.", "esquiva_nuvem", x:2.2f, z:-6f, blink:true, safe:true),
            Make(Thomas, "suplex", "Suplex", Active, Poison, 28, 0, Gesture.Grapple, .38f, .50f, .30f, .42f, .17f, RockLee,
                "Mãos fecham na cintura, joelhos e quadris estendem antes da ponte; a queda abre poeira e Thomas solta a pegada para voltar de lado.", "suplex_queda", z:.55f, special:true, lateImpact:true),
            Make(Thomas, "clareza", "Clareza", Counter, Aura, 30, 0, Gesture.Eye, .42f, .20f, .20f, .32f, 0, "Naruto — Neji, Byakugan",
                "Mantém o centro baixo, abre a visão sobre a mão líder e ajusta o antebraço à linha do inimigo; a respiração dá o ritmo da resposta.", "clareza_foco", effort:.75f),
            Make(Thomas, "shukoudan", "Shukoudan", Active, Aura, 40, 0, Gesture.Aim, .66f, .20f, .23f, .37f, .09f, "Dragon Ball — Piccolo, Makankosappo",
                "Uma mão firma o pulso; o dedo concentra uma espiral de aura e dispara uma única agulha luminosa, com recuo curto do ombro.", "shukoudan_agulha", special:true, effort:.9f),
            Make(Thomas, "soco_de_aura", "Soco de Aura", Active, Aura, 30, 5, Gesture.Punch, .42f, .20f, .27f, .42f, .14f, "My Hero Academia — Deku, Detroit Smash",
                "Gira do pé traseiro pelo quadril até o punho; no contato a aura vaza por trás do alvo, e o pé líder recebe a transferência de peso.", "aura_atravessa", z:1.2f, special:true),
            Make(Thomas, "rastro_venenoso", "Rastro Venenoso", Active, Poison, 32, 6, Gesture.Sweep, .27f, .25f, .30f, .4f, .07f, "Demon Slayer — Shinobu, Respiração do Inseto",
                "Cruza com uma passada longa e um corte curto. A trilha translúcida desce até os tornozelos e permanece como neblina no caminho.", "rastro_corrosivo", z:1.7f, special:true, effort:.74f),
            Make(Thomas, "veias_verdes", "Veias Verdes", Buff, Poison, 30, 0, Gesture.Guard, .44f, .24f, .16f, .30f, 0, "Naruto — Rock Lee, Portões Internos",
                "Fecha os punhos como se segurasse a contração; veios verdes pulsam do pulso ao ombro e deixam um brilho surdo sob a pele.", "veias_pulso", effort:.58f),
            Make(Thomas, "abraco_corrosivo", "Abraço Corrosivo", Active, Poison, 40, 0, Gesture.Grapple, .34f, .50f, .22f, .37f, .12f, "My Hero Academia — Mina Ashido, Acid",
                "Fecha os braços em volta do alvo com base estável; o veneno escorre das palmas, corrói o metal e se desprende em fumaça quando solta.", "abraco_derrete", z:.65f, special:true, effort:.72f),
            Make(Thomas, "soco_doentio", "Soco Doentio", Ultimate, Poison, 100, 0, Gesture.Punch, .61f, .31f, .36f, .48f, .19f, "My Hero Academia — Midoriya, One For All",
                "A cor some das veias e se concentra no punho. O braço atravessa a linha do alvo, cuja face oposta estoura em vapor verde escuro.", "soco_doentio", z:1.65f, special:true, effort:1.15f),
            Make(Thomas, "enbu", "Enbu", Active, Fire, 0, 0, Gesture.Spin, .36f, .49f, .25f, .34f, .10f, Tanjiro,
                "Pivota com a Lança da Criação perto do corpo, passa a ponta por cima e varre embaixo. O arco de fogo registra os dois planos.", "enbu_lanca", z:.9f, special:true, hits:2),
            Make(Thomas, "exzeram", "Exzeram", Active, Aura, 0, 0, Gesture.Aim, .32f, .18f, .23f, .33f, .06f, "Black Clover — Noelle, projétil de magia",
                "A varinha descreve um traço curto com cotovelo solto; um sigilo quebra em partículas e um projétil sai quando o braço para.", "exzeram_sigilo", effort:.62f),
            Make(Thomas, "disarmare", "Disarmare", Counter, Aura, 0, 0, Gesture.Whip, .26f, .14f, .22f, .37f, .07f, "Black Clover — Asta, quebra da magia",
                "Aponta fora da linha do peito e puxa o antebraço de volta; um fio curto torce a arma do adversário para fora da guarda.", "disarmare_fio", effort:.68f),
            Make(Thomas, "clymutare", "Clymutare", Active, Aura, 0, 0, Gesture.Plant, .56f, .33f, .30f, .31f, 0, "Fullmetal Alchemist: Brotherhood — Roy Mustang, gesto de transmutação",
                "Desenha um arco contido com a varinha; o sigilo pulsa e o chão responde em ondas. A conjuração não define dano nem elemento climático.", "clymutare_selo", special:true),

            Make(Mikhail, "passo_do_cao_de_caca", "Passo do Cão-de-Caça", Movement, Shadow, 25, 0, Gesture.Dodge, .06f, .23f, .10f, .16f, .045f, "Naruto — Minato, Hiraishin",
                "Inclina o tronco e deixa uma silhueta mordente antes de surgir atrás do alvo; absorve a chegada flexionando a perna dianteira.", "cao_sombra", z:9, blink:true, safe:true, effort:.84f),
            Make(Mikhail, "dente_de_leao", "Dente-de-Leão", Buff, Wind, 40, 0, Gesture.Draw, .36f, .24f, .20f, .23f, 0, Sanemi,
                "O cabo roda junto ao quadril e o vento acompanha o fio; sementes de aura se desprendem nas bordas, prontas para estourar depois.", "dente_sementes", effort:.65f),
            Make(Mikhail, "lamina_de_vento", "Lâmina de Vento", Active, Wind, 25, 0, Gesture.Sweep, .31f, .26f, .25f, .39f, .065f, Sanemi,
                "Solta uma meia-lua pelo movimento real da arma. A borda branca afina no voo e volta pelo outro lado enquanto o ombro desacelera.", "vento_bumerangue", special:true, hits:2, effort:.9f),
            Make(Mikhail, "corrente_de_vento", "Corrente de Vento", Active, Wind, 28, 0, Gesture.Spin, .34f, .31f, .29f, .35f, .055f, "Naruto — Temari, Kamaitachi",
                "Peito acompanha o giro do pé de apoio e a mão final dá direção ao redemoinho; folhas e poeira revelam o arrasto pelo solo.", "corrente_guiada", special:true, effort:.8f),
            Make(Mikhail, "tentaculo_de_vento", "Tentáculo de Vento", Active, Wind, 30, 0, Gesture.Whip, .30f, .58f, .24f, .31f, .09f, "Black Clover — Yuno, lâminas de vento",
                "Três estalos crescem em alcance; no último o antebraço volta e o chicote faz uma alça que puxa o inimigo ao peito.", "tentaculo_tracao", special:true, hits:3),
            Make(Mikhail, "wakaze", "Wakaze", Ultimate, Wind, 100, 0, Gesture.Orb, .59f, .35f, .34f, .39f, .17f, Rasengan,
                "A outra mão comprime a esfera sobre a palma; segue uma passada longa e o golpe desfaz a esfera num vórtice branco de baixa pressão.", "wakaze_esfera", z:2.6f, special:true),
            Make(Mikhail, "wakaze_criogenico", "Wakaze: Estilo Criogênico", Ultimate, Ice, 100, 0, Gesture.Orb, .65f, .33f, .38f, .41f, .16f, Rasengan,
                "Condensa a rotação num núcleo de gelo, entra com o ombro baixo e sustenta a palma no contato. Cristais pesados caem depois da onda fria.", "wakaze_gelo", z:2.3f, special:true, effort:.86f),
            Make(Mikhail, "canhao_de_aura", "Canhão de Aura", Active, Aura, 35, 0, Gesture.Beam, .63f, .70f, .25f, .35f, .095f, Kamehameha,
                "Carrega com as mãos unidas e pés escalonados; o facho tem núcleo branco e halo fraco. Desloca o peso para conter a força do feixe.", "canhao_feixe", special:true),
            Make(Mikhail, "canhao_de_aura_gelido", "Canhão de Aura Gélido", Active, Ice, 60, 0, Gesture.Beam, .56f, .84f, .22f, .40f, .10f, Kamehameha,
                "De um salto curto, inclina as mãos para o solo, mantendo os joelhos recolhidos; o feixe semeia geada e o gelo quebra na aterrissagem.", "canhao_geada", y:1.12f, z:.5f, special:true, effort:1.12f),
            Make(Mikhail, "campo_de_dente_de_leao", "Campo de Dente-de-Leão", Buff, Wind, 40, 0, Gesture.Plant, .40f, .24f, .23f, .29f, 0, "Naruto — Gaara, barreira de areia",
                "Planta a mão perto do chão com o joelho cedendo; sementes abrem um círculo de vento baixo e levantam o ar em feixes verticais.", "dente_campo"),
            Make(Mikhail, "spin", "Spin", Active, Wind, 28, 0, Gesture.Spin, .27f, .49f, .26f, .31f, .10f, "Attack on Titan — Levi, giro de lâminas",
                "Empurra o solo, encolhe os membros durante o giro e abre a lâmina para frear. O vento desenha o arco enquanto aterrissa com dois apoios.", "spin_lamina", z:2.05f, y:1.2f, special:true, hits:3, effort:1.06f),
            Make(Mikhail, "tornado_cinetico", "Tornado Cinético", Active, Wind, 55, 10, Gesture.Orb, .67f, .35f, .25f, .34f, .07f, "Naruto — Naruto, Rasenshuriken",
                "Palmas guiam uma massa de aura até virarem um tornado rasteiro; o núcleo aceita canal de cor para o elemento que o alimentar.", "cinetico_elemental", special:true, effort:.74f),
            Make(Mikhail, "genjutsu", "Genjutsu", Counter, Shadow, 20, 8, Gesture.Eye, .31f, .20f, .24f, .49f, 0, Itachi,
                "A mão estende dois dedos até o alvo sem avançar demais o ombro; o olhar trava e só uma linha escura denuncia a quebra de percepção.", "genjutsu_contato", z:.55f, special:true),
            Make(Mikhail, "empurrao", "Empurrão", Active, Aura, 0, 0, Gesture.Punch, .24f, .14f, .18f, .25f, .075f, "Naruto — Neji, Palma de Vácuo",
                "Dá um passo curto, estende a palma de lado e recolhe o ombro assim que a onda de ar arremessa o alvo imobilizado.", "empurrao_palma", z:.45f, effort:.62f),
            Make(Mikhail, "salto_de_ventania", "Salto de Ventania", Movement, Wind, 14, 0, Gesture.Leap, .13f, .64f, .18f, .18f, 0, "Black Clover — Yuno, voo com magia de vento",
                "Carrega nos tornozelos antes da rajada sob os pés; recolhe as pernas na subida, procura o chão com o pé líder e amortiza o pouso.", "ventania_impulso", z:4.7f, y:2.2f, safe:true),
            Make(Mikhail, "forma_prateada_alice", "Alice", Form, Shadow, 50, 0, Gesture.Eye, .56f, .37f, .30f, .32f, 0, Itachi,
                "Na Forma Prateada, o olhar abre uma imagem atrasada; o corpo baixa e desfaz a linha do inimigo antes de recompor a guarda.", "alice_imagem", special:true, safe:true, effort:1.15f),
            Make(Mikhail, "forma_prateada_soco_de_tornado", "Soco de Tornado", Form, Wind, 20, 6, Gesture.Punch, .39f, .28f, .31f, .4f, .15f, "Dragon Ball — Goku, espiral do Punho do Dragão",
                "Na Forma Prateada, coloca o quadril em parafuso atrás do punho; o vórtice prende o alvo e continua em movimento quando o herói finca o pé.", "prata_tornado", z:2.1f, special:true, effort:.92f),
            Make(Mikhail, "eakatta", "Eakatta", Active, Aura, 0, 0, Gesture.Draw, .39f, .32f, .22f, .32f, .08f, "Bleach — Byakuya, controle remoto de Senbonzakura",
                "Forma uma lâmina no vazio sem tocar no fio. O indicador acompanha sua curva de voo; a lâmina deixa uma cauda fina, sem arma física.", "eakatta_lamina", special:true, effort:.86f),

            Make(Kaiser, "passo_da_alvorada", "Passo da Alvorada", Active, Solar, 30, 4, Gesture.Dash, .25f, .39f, .31f, .39f, .11f, Zenitsu,
                "Avança rente ao piso e inicia o primeiro corte assim que se recompõe. O segundo cruza a trilha âmbar e freia em base larga.", "alvorada_duplo", z:4, blink:true, special:true, safe:true, hits:2, effort:.9f),
            Make(Kaiser, "lamina_solar", "Lâmina Solar", Active, Solar, 35, 6, Gesture.Sweep, .34f, .23f, .29f, .40f, .10f, Rengoku,
                "O giro curto transfere peso à frente e lança uma meia-lua de luz, com borda branca e rastro dourado irregular rente ao piso.", "solar_meia_lua", special:true, effort:1.05f),
            Make(Kaiser, "graca_do_sol", "Graça do Sol", Buff, Solar, 40, 16, Gesture.Draw, .39f, .31f, .25f, .29f, 0, Tanjiro,
                "Ergue Aurora devagar, ponta acima da cabeça e cotovelos soltos. A luz desce pelo metal e fica presa às bordas do corpo.", "graca_aureola", effort:1.05f),
            Make(Kaiser, "cruz_do_sol_nascente", "Cruz do Sol Nascente", Ultimate, Solar, 100, 0, Gesture.Overhead, .51f, .50f, .36f, .44f, .19f, Rengoku,
                "O sol recorta o ombro, desce um corte vertical e o quadril reinicia para o corte horizontal. Os dois rastros fecham a cruz no alvo.", "sol_cruz", z:1.4f, special:true, hits:2),
            Make(Kaiser, "leao_de_fogo", "Leão de Fogo", Active, Fire, 0, 0, Gesture.Burst, .48f, .33f, .33f, .42f, .13f, Rengoku,
                "Firma Aurora à frente e abre a postura no avanço. Brasas se unem em juba e patas à altura do chão, antes de o leão saltar em fogo.", "leao_juba", z:1.1f, special:true, effort:1.17f),

            Make(Shinkai, "mundo_do_tsukuyomi", "Mundo do Tsukuyomi", Active, Shadow, 60, 0, Gesture.Eye, .47f, .42f, .32f, .37f, 0, Itachi,
                "Os olhos fixam o alvo e a mão desce lentamente. O chão escurece, a lua recorta as silhuetas e os rastros do inimigo atrasam sem distorcer a imagem.",
                "tsukuyomi_lua", special:true, partners:new[] { Thomas, Mikhail }),
            Make(Thomas, "soco_da_dualidade", "Soco da Dualidade", TeamCombo, Combined, 55, 0, Gesture.Punch, .43f, .24f, .34f, .42f, .20f, "Dragon Ball — golpes sincronizados do dueto Goku e Vegeta",
                "Thomas e Mikhail aproximam de lados diferentes e param os socos na mesma linha; as duas cores colidem só no impacto.", "dualidade_choque",
                z:2.4f, special:true, safe:true, partners:new[] { Mikhail }),
            Make(Thomas, "lamina_da_irmandade", "Lâmina da Irmandade", TeamCombo, Combined, 45, 0, Gesture.Sweep, .22f, .58f, .32f, .38f, .15f, "Attack on Titan — Levi e Mikasa, ataques convergentes",
                "Thomas e Mikhail alternam dois cruzamentos com replantio e fecham o terceiro em X. As lâminas saem do caminho uma da outra entre cortes.", "irmandade_cruz", z:2.1f, special:true,
                hits:3, safe:true, partners:new[] { Mikhail }),
            Make(Shinkai, "ataque_de_trio", "Ataque de Trio", TeamCombo, Combined, 100, 0, Gesture.Spin, .35f, 1.16f, .36f, .43f, .20f, "Naruto Shippuden — Time 7, ataques combinados",
                "Mikhail levanta o alvo com vento, Thomas o desce num golpe de veneno, e Shinkai o intercepta com raio; os três reencontram o centro no fecho.", "trio_rota",
                z:3.1f, special:true, hits:4, safe:true, partners:new[] { Thomas, Mikhail })
        });

        private static readonly Dictionary<string, SkillAnimationSpec> ById = All.ToDictionary(s => s.Id, StringComparer.Ordinal);
        private static readonly IReadOnlyList<SkillAnimationSpec> Shared = Array.AsReadOnly(All.Where(s => s.IsShared).ToArray());

        public static SkillAnimationSpec GetById(string id) => ById[id];
        public static bool TryGetById(string id, out SkillAnimationSpec spec)
        {
            spec = null;
            return id != null && ById.TryGetValue(id, out spec);
        }
        public static IReadOnlyList<SkillAnimationSpec> GetForCharacter(SkillCharacterId character) =>
            Array.AsReadOnly(All.Where(s => s.Characters.Contains(character)).ToArray());
        public static IReadOnlyList<SkillAnimationSpec> GetShared() => Shared;

        private static SkillAnimationSpec Make(SkillCharacterId character, string id, string name, SkillCategory category,
            SkillElement element, int energy, float cooldown, Gesture gesture, float windup, float active,
            float follow, float recover, float hitStop, string inspiration, string concept, string effect,
            float z = 0, float y = 0, float x = 0, bool special = false, bool blink = false, bool safe = false,
            int hits = 1, float effort = 1, bool lateImpact = false, SkillCharacterId[] partners = null)
        {
            var phases = new[]
            {
                new SkillPhase(SkillPhaseType.Windup, 0, windup),
                new SkillPhase(SkillPhaseType.Active, windup, active),
                new SkillPhase(SkillPhaseType.FollowThrough, windup + active, follow),
                new SkillPhase(SkillPhaseType.Recovery, windup + active + follow, recover)
            };
            var end = phases[3].EndSeconds;
            var camera = special
                ? new CinematicCameraSpec(CameraCutStyle.DramaticCloseUp, 1.2f, category == Ultimate ? .72f : .57f, 34, true)
                : new CinematicCameraSpec(CameraCutStyle.None, 0, 0, 0, false);
            var events = new List<SkillTimelineEvent>
            {
                new SkillTimelineEvent(windup * .65f, TimelineEventKind.Vfx, effect + "_preparo", .32f, windup * .35f)
            };
            if (special)
                events.Add(new SkillTimelineEvent(Math.Min(windup * .6f, end - camera.CloseUpSeconds),
                    TimelineEventKind.CameraCut, id, camera.ArenaDarkenAlpha, camera.CloseUpSeconds));
            if (safe)
                events.Add(new SkillTimelineEvent(windup, TimelineEventKind.Invulnerability, id, 1, active));

            var poses = Poses(character, gesture, effort);
            var frames = new List<SkillKeyframe>
            {
                new SkillKeyframe(0, "Guarda", poses[0]),
                new SkillKeyframe(windup * .56f / end, "Transferência de peso", HumanoidPose.Lerp(poses[0], poses[1], .72f)),
                new SkillKeyframe(windup / end, "Antecipação máxima", poses[1])
            };

            for (var i = 0; i < hits; i++)
            {
                var impact = hits == 1 ? (lateImpact ? .88f : .43f) : (.16f + .70f * i / (hits - 1));
                if (blink) impact = .5f + impact * .5f;
                var t = windup + active * impact;
                var final = i == hits - 1;
                var tag = effect + (hits == 1 ? "" : "_" + (i + 1));
                var impactPose = i % 2 == 1 && !final ? Mirror(poses[2]) : poses[2];
                if (final && hits > 1)
                    impactPose = gesture == Gesture.Overhead ? Poses(character, Gesture.Sweep, effort)[2] :
                        HumanoidPose.Lerp(poses[2], poses[3], .28f);
                var sustain = Math.Min(active * .45f, phases[1].EndSeconds - t);
                events.Add(new SkillTimelineEvent(t, TimelineEventKind.Vfx, tag, final ? 1 : .68f, sustain));
                events.Add(new SkillTimelineEvent(t, TimelineEventKind.Sfx, tag, final ? 1 : .74f));
                if (hitStop > 0)
                {
                    events.Add(new SkillTimelineEvent(t, TimelineEventKind.DamageBox, tag, 1, Math.Min(.09f, sustain)));
                    events.Add(new SkillTimelineEvent(t, TimelineEventKind.HitStop, tag, 1, final ? hitStop : Math.Min(.05f, hitStop)));
                }
                frames.Add(new SkillKeyframe(t / end, hitStop > 0 ? "Impacto " + (i + 1) : "Ativação", impactPose));
                if (!final)
                    frames.Add(new SkillKeyframe((t + active * (blink ? .175f : .35f) / (hits - 1)) / end, "Troca de apoio",
                        HumanoidPose.Lerp(poses[1], i % 2 == 0 ? Mirror(poses[2]) : poses[2], .27f)));
            }

            frames.Add(new SkillKeyframe(phases[1].EndSeconds / end, "Saída", HumanoidPose.Lerp(poses[2], poses[3], .68f)));
            frames.Add(new SkillKeyframe(phases[2].EndSeconds / end, "Absorção", poses[3]));
            frames.Add(new SkillKeyframe(1, "Recuperação", poses[0]));
            events.Add(new SkillTimelineEvent(phases[1].EndSeconds, TimelineEventKind.Vfx, effect + "_rastro", .28f, follow));
            var owners = partners == null ? new[] { character } : new[] { character }.Concat(partners).ToArray();
            return new SkillAnimationSpec(id, name, owners, category, element, energy, cooldown, hitStop, inspiration,
                concept, phases, new CancelWindow(phases[3].StartSeconds, end, true, category != Ultimate),
                new RootMotionCurve(z, y, x, active, blink), camera, events.OrderBy(e => e.TimeSeconds).ToArray(),
                new SkillKeyframeTimeline(frames));
        }

        private static HumanoidPose[] Poses(SkillCharacterId character, Gesture gesture, float effort)
        {
            var weight = character == Thomas ? 1.13f : character == Mikhail ? .87f : 1;
            HumanoidPose P(float drop, float lean, float twist, float lArm, float rArm, float lElbow, float rElbow,
                float lKnee, float rKnee, float weapon, float lHip, float rHip, float lRoll = 12, float rRoll = 12,
                float shift = 0, float reach = 0) =>
                new HumanoidPose(shift * weight, drop * weight, reach, lean * effort, twist * effort,
                    lArm, rArm, lElbow, rElbow, lKnee, rKnee, weapon, lHip, rHip, lRoll, rRoll,
                    -weapon / 8, weapon / 7, -lKnee / 5, -rKnee / 5);

            var guard = P(-.045f, 6, -5, 29, 35, 67, 76, 17, 23, 0, 10, 16);
            var settle = P(-.125f, 16, 8, 30, 35, 62, 65, 33, 42, -18, 19, 24, shift:.08f, reach:.12f);

            return gesture switch
            {
                Gesture.Draw => new[] { guard, P(-.12f, 12,-22, 34,-22,75,100,25,43,-75,15,26),
                    P(-.035f, 2, 19, 56,114,79,37,19,12,54,14,7,20,26), settle },
                Gesture.Sweep => new[] { guard, P(-.14f, 9,-35, 40,-33,65,99,28,52,-105,18,34,23,24, -.06f),
                    P(-.10f,18, 36, 20,82,86,21,40,16,110,23,8,34,42,.10f,.14f), settle },
                Gesture.Overhead => new[] { guard, P(-.16f, -10,-18, 120,143,64,76,52,48,-70,36,31,18,24),
                    P(-.16f,28, 12, 80,93,29,26,43,32,83,26,19,12,18,.04f,.16f), settle },
                Gesture.Dash => new[] { guard, P(-.23f, 30,-24, 53,-28,65,91,46,63,-67,37,47,12,18,-.10f),
                    P(-.15f,22, 30, -15,71,67,24,52,22,100,45,-11,32,40,.11f,.16f), settle },
                Gesture.Dodge => new[] { guard, P(-.18f, 20,-17, 21,47,86,92,53,48,-27,32,33,23,15,-.14f),
                    P(-.13f,21, 24, 40,-26,62,48,22,59,31,4,42,27,33,.17f,.07f), settle },
                Gesture.Guard => new[] { guard, P(-.14f, 11,-12, 69,71,99,115,42,48,-29,28,34,9,12),
                    P(-.12f,-4, 9, 80,85,110,117,47,53,11,33,37,18,27,-.05f,-.11f), settle },
                Gesture.Burst => new[] { guard, P(-.20f, 11,-4, 23,21,128,131,59,53,-16,39,41,9,7),
                    P(-.08f,-13, 4, 75,78,36,32,29,33,37,18,23,58,62), settle },
                Gesture.Aim => new[] { guard, P(-.08f, 11,-13, 72,52,99,108,22,28,-17,16,19,16,21),
                    P(-.047f, 5, 7, 70,88,81,25,20,24,5,12,17,11,13,.02f,.10f), settle },
                Gesture.Beam => new[] { guard, P(-.17f, 12,-32, 21,-18,122,120,43,51,-34,29,41,17,19,-.08f),
                    P(-.12f,20, 4, 91,94,28,29,39,32,8,26,21,12,14,.04f,.13f), settle },
                Gesture.Punch => new[] { guard, P(-.15f, 7,-32, 47,-28,86,123,33,51,-38,19,37,23,24,-.06f),
                    P(-.075f,19, 37, 23,99,104,16,39,16,34,26,-8,15,20,.10f,.17f), settle },
                Gesture.Kick => new[] { guard, P(-.095f, -8,-24, 49,40,84,95,21,108,-14,15,91,26,31,-.105f),
                    P(-.045f,-13, 25, 61,-17,94,49,18,14,25,11,98,41,55,-.10f,.02f),
                    P(-.13f,10, 2, 54,44,78,82,31,91,0,17,57,15,19,-.07f) },
                Gesture.Grapple => new[] { guard, P(-.22f, 29,-8, 65,69,63,66,60,58,-10,45,43,26,28,.04f,.12f),
                    P(-.07f,-19, 9, 106,111,105,109,29,32,65,13,17,15,18,-.02f,-.12f),
                    P(-.17f,12, 16, 44,37,60,54,46,51,38,27,32,29,25,.09f) },
                Gesture.Orb => new[] { guard, P(-.13f, 16,-22, 56,37,126,117,32,47,-52,17,32,19,24,-.06f),
                    P(-.095f,24, 20, 35,96,87,20,44,20,40,29,-6,12,21,.09f,.16f), settle },
                Gesture.Eye => new[] { guard, P(-.055f, 5,-15, 27,64,78,131,21,29,-15,14,16,17,14),
                    P(-.048f, 9, 7, 11,84,66,45,22,31,21,15,19,18,12,.03f,.09f), settle },
                Gesture.Whip => new[] { guard, P(-.105f, 8,-28, 35,100,83,105,30,47,-86,16,33,41,30,-.08f),
                    P(-.075f,20, 29, 18,89,78,22,39,24,97,28,14,21,37,.105f,.14f), settle },
                Gesture.Spin => new[] { guard, P(-.19f, 17,-34, 45,66,100,106,53,58,-75,38,43,28,33,-.065f),
                    P(-.07f,12, 37, 62,97,42,27,37,51,96,32,36,53,48,.065f,.10f), settle },
                Gesture.Leap => new[] { guard, P(-.26f, 28,-5, -29,-26,42,53,70,74,-18,54,51,19,24),
                    P(.025f,13, 13, 67,84,44,51,72,54,27,55,36,29,31,.04f,.10f),
                    P(-.23f,22, 4, 36,31,71,74,62,68,-9,41,46,13,16) },
                Gesture.Plant => new[] { guard, P(-.12f, 17,-15, 36,64,75,103,36,46,-48,24,31,18,26),
                    P(-.30f,32, 15, 24,55,71,27,66,72,54,55,58,23,21,.04f,.11f), settle },
                _ => throw new ArgumentOutOfRangeException(nameof(gesture))
            };
        }

        private static HumanoidPose Mirror(HumanoidPose p) => new HumanoidPose(
            -p.HipsOffsetX, p.HipsOffsetY, p.HipsOffsetZ, p.SpinePitch, -p.SpineYaw,
            p.RightShoulderPitch, p.LeftShoulderPitch, p.RightElbowFlex, p.LeftElbowFlex,
            p.RightKneeFlex, p.LeftKneeFlex, -p.WeaponAngle, p.RightHipPitch, p.LeftHipPitch,
            p.RightShoulderRoll, p.LeftShoulderRoll, -p.RightWristTwist, -p.LeftWristTwist, p.RightAnklePitch, p.LeftAnklePitch);
    }
}
