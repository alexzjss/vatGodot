class_name Gear
extends RefCounted

const Store := preload("res://scripts/progress/save_service.gd")
const Campaign := preload("res://scripts/progress/campaign_progress.gd")
const KEY := "vat_gear"
const SINDRI_KEY := "vat_sindri"

# Dados de gear.js, skillset.js, tuning.js, weapons.js e das fichas dos quatro lutadores.
const ITEMS := {
	"raijin": {"kind": "skills", "name": "Raijin", "cost": 35, "time": 10, "aimed": false, "text": "Raio dourado enche o corpo: tudo fica mais rápido por 10 s, e ele atravessa o inimigo num corte carregado. Aperte de novo para saltar de parede em parede e cortá-lo várias vezes.", "icon": "raijin"},
	"raijinS": {"kind": "skills", "name": "Raijin Superior", "cost": 60, "cool": 9, "aimed": false, "text": "Salta, faz a curva no ar e crava a arma carregada na nuca do inimigo. O raio explode no impacto.", "icon": "raijinS"},
	"spin": {"kind": "skills", "name": "Spin", "cost": 28, "aimed": false, "text": "Salta girando com a lâmina no vento e corta o que vier. Direcional à frente: passa por cima da cabeça e cai nas costas; sem ele, fura o abdômen com uma adaga.", "icon": "spin"},
	"cinetico": {"kind": "skills", "name": "Tornado Cinético", "cost": 55, "cool": 10, "aimed": false, "text": "Uma massa de aura vira um tornado que caça o inimigo. Ele bebe outros elementos (raio de Shinkai, veneno de Thomas, fogo ou tempestade do inimigo) e vira um tornado elemental.", "icon": "cinetico"},
	"genjutsu": {"kind": "skills", "name": "Genjutsu", "cost": 20, "cool": 8, "aimed": false, "text": "Um toque que paralisa, atordoa ou apaga, e deixa os parceiros prontos. Gasta estamina, o inimigo pode resistir e o esforço às vezes recai em Mikhail. Aperte de novo para empurrar o indefeso à equipe.", "icon": "genjutsu"},
	"ventania": {"kind": "skills", "name": "Salto de Ventania", "cost": 14, "quick": 1, "aimed": false, "text": "Fūhaku nos pés: um salto muito longo na direção escolhida, ou muito alto parado, por cima de ondas e vãos. Emende no Passo do Cão-de-Caça ou no Wakaze.", "icon": "ventania"},
	"shukoudan": {"kind": "skills", "name": "Shukoudan", "cost": 40, "aimed": true, "text": "A energia do corpo todo na ponta do dedo, a outra mão segurando o pulso. Segure para carregar e solte: um único disparo de aura pura.", "icon": "shukoudan"},
	"socoaura": {"kind": "skills", "name": "Soco de Aura", "cost": 30, "cool": 5, "aimed": false, "text": "Aura no punho: o golpe explode através do inimigo e o lança.", "icon": "socoaura"},
	"rastro": {"kind": "skills", "name": "Rastro Venenoso", "cost": 32, "cool": 6, "aimed": false, "text": "Um corte com névoa verde que atravessa o inimigo, envenena e desnorteia.", "icon": "rastro"},
	"veneno": {"kind": "skills", "name": "Veias Verdes", "cost": 30, "time": 16, "aimed": false, "text": "As veias acendem em verde: todo golpe envenena e bate mais forte, mas a Doença sobe um estágio a cada quatro golpes.", "icon": "veneno"},
	"derreter": {"kind": "skills", "name": "Abraço Corrosivo", "cost": 40, "aimed": false, "text": "Agarra o inimigo e despeja energia pelas mãos até o metal derreter como cera. Soma 1 de Doença.", "icon": "derreter"},
	"alvorada": {"kind": "skills", "name": "Passo da Alvorada", "cost": 30, "cool": 4, "aimed": false, "text": "Atravesse o espaço num instante e corte duas vezes, antes que ele levante a arma.", "icon": "alvorada"},
	"feixesol": {"kind": "skills", "name": "Lâmina Solar", "cost": 35, "cool": 6, "aimed": false, "text": "Uma meia-lua de luz atravessa o campo: alcança de longe e abre a guarda.", "icon": "feixesol"},
	"graca": {"kind": "skills", "name": "Graça do Sol", "cost": 40, "time": 14, "cool": 16, "aimed": false, "text": "A lâmina e o corpo acendem com a luz do sol por 14 s: mais dano, mais alcance, a guarda cede mais e cada golpe queima de luz.", "icon": "graca"},
	"indra": {"kind": "skills", "name": "Lâmina de Indra", "cost": 40, "time": 16, "aimed": false, "text": "Lâmina elétrica, ou raios na broca e nos punhos: mais dano e alcance, e cada golpe pesado chama um raio do céu.", "icon": "indra"},
	"manto": {"kind": "skills", "name": "Manto da Tempestade", "cost": 35, "time": 14, "aimed": false, "text": "Corrida e ataques mais rápidos, esquivas mais baratas. Cada esquiva deixa um duplo elétrico que estoura quando o inimigo chega perto.", "icon": "manto"},
	"passo": {"kind": "skills", "name": "Passo Trovejante", "cost": 18, "time": 0, "quick": 1, "aimed": false, "text": "Suma e reapareça em qualquer direção, intocável. Atravesse o inimigo e o raio o corta.", "icon": "passo"},
	"cintila": {"kind": "skills", "name": "Cintilação", "cost": 25, "time": 12, "aimed": false, "text": "A esquiva protege por mais tempo. Um desvio no último instante ou uma aparada perfeita responde com um raio e faz durar mais.", "icon": "cintila"},
	"absorve": {"kind": "skills", "name": "Absorver Carga", "cost": 0, "cool": 0, "quick": 1, "aimed": false, "text": "Uma aparada que guarda o golpe para o próximo especial, até raios sem defesa. Com três guardados, aperte de novo para soltar tudo em volta.", "icon": "absorve"},
	"dual": {"kind": "skills", "name": "Soco da Dualidade", "cost": 55, "aimed": false, "text": "Thomas e Mikhail socam juntos. Aperte Leve no instante do soco para 50% a mais de dano. Os dois precisam estar na equipe.", "icon": "dual"},
	"brothers": {"kind": "skills", "name": "Lâmina da Irmandade", "cost": 45, "aimed": false, "text": "Thomas e Mikhail cortam como um só, armas cruzadas num alvo. Aperte Leve no último corte para mais dano. Os dois precisam estar na equipe.", "icon": "brothers"},
	"disparo": {"kind": "skills", "name": "Disparo Elétrico", "cost": 40, "cool": 0, "aimed": false, "text": "A aura de Indra enche a bala: mire e aperte Leve. O tiro perfura forte e a corrente salta dentro do inimigo. Exige o Rifle de Caça.", "icon": "disparo"},
	"tsukuyomi": {"kind": "skills", "name": "Mundo do Tsukuyomi", "cost": 60, "time": 24, "cool": 0, "aimed": false, "text": "Uma vez por luta. 24 s no Reino das Trevas: o inimigo fica lento, leva mais dano, quebra antes, deixa rastro e perde a barreira. Golpes vermelhos podem ser aparados, os relógios param, a aura enche sozinha e as ferramentas voltam.", "icon": "tsukuyomi"},
	"caca": {"kind": "skills", "name": "Caça-Relâmpago", "cost": 35, "aimed": true, "text": "Segure para juntar raio dourado nas mãos, solte para disparar e mire o feixe enquanto ele queima.", "icon": "caca"},
	"azrael": {"kind": "skills", "name": "Azrael", "cost": 55, "aimed": false, "text": "Uma lâmina de aura dourada: seis cortes num borrão. Continue apertando Leve para até mais quatro antes do último.", "icon": "azrael"},
	"chute": {"kind": "skills", "name": "Chute Doentio", "cost": 32, "aimed": false, "text": "Um chute brutal, mais forte a cada estágio de Doença, que passa a doença ao inimigo. Soma 1 de Doença.", "icon": "chute"},
	"suplex": {"kind": "skills", "name": "Suplex", "cost": 28, "aimed": false, "text": "Agarre e crave no chão. Aperte Leve na queda para emendar outro, até três. Cada um soma 1 de Doença.", "icon": "suplex"},
	"esquivaD": {"kind": "skills", "name": "Esquiva Doentia", "cost": 12, "time": 0, "quick": 1, "aimed": false, "text": "Um salto envenenado, muito rápido. Deixa uma poça e infecta quem ele atravessar. Soma 1 de Doença.", "icon": "esquivaD"},
	"incons": {"kind": "skills", "name": "Inconsciência", "cost": 45, "time": 12, "aimed": false, "text": "Larga os sentidos: golpes muito mais fortes, e apanhar não o interrompe. Só a aura do inimigo continua colorida.", "icon": "incons"},
	"clareza": {"kind": "skills", "name": "Clareza", "cost": 30, "time": 12, "aimed": false, "text": "Lê o inimigo: aparar fica fácil, o contragolpe mais forte e o primeiro golpe é desviado sozinho. Uma aparada perfeita renova o desvio.", "icon": "clareza"},
	"corrente": {"kind": "skills", "name": "Corrente de Vento", "cost": 28, "aimed": false, "text": "Um giro que solta um redemoinho. Guie o redemoinho, e quem ele carrega, com o direcional.", "icon": "corrente"},
	"tentaculo": {"kind": "skills", "name": "Tentáculo de Vento", "cost": 30, "aimed": false, "text": "Três chicotadas de vento a até 6 m. A última agarra o inimigo e o puxa para perto.", "icon": "tentaculo"},
	"canhao": {"kind": "skills", "name": "Canhão de Aura", "cost": 35, "aimed": true, "text": "Segure para carregar, solte para disparar um feixe de aura mirável. Quanto mais carregado, mais longo e forte.", "icon": "canhao"},
	"canhaoG": {"kind": "skills", "name": "Canhão de Aura Gélido", "cost": 60, "aimed": true, "text": "Salta, paira no ar e mira um feixe congelante. Ele retarda o inimigo, e o gelo que deixa no chão estoura sob ele.", "icon": "canhaoG"},
	"alice": {"kind": "skills", "name": "Alice", "cost": 50, "time": 12, "cool": 0, "aimed": false, "text": "Uma vez por luta. O inimigo perde a vez e, por 12 s, um golpe em cada dois erra e o vento revida; os parceiros voltam rápido e trocam de lugar com ele.", "icon": "alice"},
	"tornado": {"kind": "skills", "name": "Soco de Tornado", "cost": 20, "cool": 6, "aimed": false, "text": "Uma investida em parafuso que termina num soco: o tornado carrega o inimigo pela arena e o mói onde parar.", "icon": "tornado"},
	"dente": {"kind": "skills", "name": "Campo de Dente-de-Leão", "cost": 40, "time": 12, "aimed": false, "text": "Um campo de vento: dentro dele o inimigo bate mais fraco e voa o dobro. Aperte de novo para fechar: ele é puxado ao centro e lançado.", "icon": "dente"},
	"hound": {"kind": "skills", "name": "Passo do Cão-de-Caça", "cost": 25, "quick": 1, "text": "Vire sombra, atravesse qualquer golpe, até os vermelhos, e saia atrás dele; para trás, você recua. A sombra que fica morde. Atravessar um golpe abre a riposta.", "bite": 42, "far": 9, "icon": "hound"},
	"dandelion": {"kind": "skills", "name": "Dente-de-Leão", "cost": 40, "text": "Vento na arma ou nos punhos por 12 s: golpes e passos mais rápidos e mais fortes. Cada golpe planta uma semente; aperte de novo, ou espere acabar, e todas estouram.", "seeds": 12, "burst": 9, "time": 12, "rate": 1.15, "dmg": 1.2, "run": 1.15, "icon": "dandelion"},
	"windblade": {"kind": "skills", "name": "Lâmina de Vento", "cost": 25, "text": "Lance uma meia-lua de vento que persegue o chefe, faz a volta e retorna: corta na ida e na volta.", "dmg": 62, "post": 6, "speed": 27, "icon": "windblade"},
	"wakaze": {"kind": "ult", "name": "Wakaze", "cost": 100, "text": "Junte uma esfera de vento na palma e invista. Se acertar, nada fica de pé. Se ele escapar, metade da aura se perde. Golpeie no brilho para um final mais forte.", "start": 50, "form": 0.55, "rush": 1.25, "speed": 23, "slip": [0.2, 0.3, 0.4], "icon": "wakaze"},
	"wakazeG": {"kind": "ult", "name": "Wakaze: Estilo Criogênico", "cost": 100, "pal": {"hero": 1, "a": "#8fe6ff", "b": "#2a6cff", "hot": "#f4fdff", "style": 4}, "cold": 12, "text": "O Wakaze feito de gelo: junte, invista e crave nele. Um pouco menos de dano, mas ele sai congelado por 12 s. Se escapar, metade da aura se perde.", "start": 50, "form": 0.55, "rush": 1.25, "speed": 23, "slip": [0.2, 0.3, 0.4], "icon": "wakazeG"},
	"thousand": {"kind": "ult", "name": "Mil Trovões", "cost": 100, "text": "Uma tempestade de cortes rápidos demais para ver, fechada por um raio. Golpeie no brilho para um final mais forte.", "icon": "thousand"},
	"doentio": {"kind": "ult", "name": "Soco Doentio", "cost": 100, "text": "Todo o veneno do corpo num só punho: ele entra e estoura do outro lado. Feche a mão no brilho para um final mais forte.", "icon": "doentio"},
	"aurora": {"kind": "weapon", "moves": "katana", "name": "Aurora", "text": "A katana dourada de Kaizer. Leve, longa e rápida: a luz corre pelo fio.", "trail": {"a": "#ffc64a", "b": "#8a4006", "hot": "#fff6d6", "style": 1}, "icon": "aurora"},
	"solcruz": {"kind": "ult", "name": "Cruz do Sol Nascente", "cost": 100, "text": "O sol nasce atrás de Kaizer. Dois cortes, um de cima a baixo e outro de lado a lado, fecham uma cruz de luz. Golpeie no brilho para um final mais forte.", "icon": "solcruz"},
	"katana": {"kind": "weapon", "moves": "katana", "name": "Katana", "text": "A lâmina dele, rápida e leve.", "icon": "katana"},
	"drill": {"kind": "weapon", "moves": "drill", "name": "Perfuradora de Montanhas", "prop": "drill", "tune": {"post": 1.3}, "text": "Uma lança em forma de broca, vestida na mão e no antebraço. Lenta, pesada e com o maior alcance de todos.", "icon": "drill"},
	"hatchet": {"kind": "weapon", "moves": "hatchet", "name": "Machadinha de Combate", "prop": "hatchet", "text": "Golpes curtos, ganchos e bota. Precisa estar perto; quebra a guarda mais rápido que qualquer lâmina.", "icon": "hatchet"},
	"rapier": {"kind": "weapon", "moves": "rapier", "name": "Rapieira", "prop": "rapier", "tune": {"post": 0.85}, "text": "Uma mão, de perfil: estocadas rápidas e longas, fechadas por um corte de sabre.", "icon": "rapier"},
	"karate": {"kind": "weapon", "moves": "karate", "name": "Mãos Nuas", "prop": "bare", "tune": {"post": 0.85}, "text": "Sem arma. Karatê: a sequência mais rápida que existe, com punhos e chutes longos.", "icon": "karate"},
	"brawl": {"kind": "weapon", "moves": "brawl", "name": "Mãos Nuas", "prop": "bare", "tune": {"post": 1.25}, "text": "Sem arma. Briga de rua: costelas, cotovelos, joelhos e testa. Pesa na guarda.", "icon": "brawl"},
	"sambo": {"kind": "weapon", "moves": "sambo", "name": "Mãos Nuas", "prop": "bare", "tune": {"post": 1.1}, "text": "Sem arma. Sambo e boxe: mãos rápidas, uma direita forte e arremessos que doem mais.", "icon": "sambo"},
	"kazerehai": {"kind": "weapon", "found": 1, "chapter": "nuvem", "moves": "katana", "name": "Kazerehai", "prop": "kazerehai", "text": "A Retalhadora depois da prova do espaço branco: a lâmina ficou preto-esverdeada, com uma linha de luz na borda. Seus golpes se chamam Kumoze.", "tune": {"range": 3.45, "stop": 1.9, "light": [14, 14, 17, 29], "post": 0.95}, "trail": {"a": "#5fe8b0", "b": "#0c3020", "hot": "#eafff4", "style": 2}, "icon": "kazerehai"},
	"lancara": {"kind": "weapon", "found": 1, "chapter": "pecado", "moves": "lance", "name": "Lança da Criação: Ra", "prop": "lancara", "live": "ra", "aura": "#ffb030", "text": "A lança nascida da fênix, na forma dourada. Longa, nas duas mãos: estocadas e arcos amplos.", "trail": {"a": "#ffb42a", "b": "#8a3a04", "hot": "#fff2c4", "style": 1}, "icon": "lancara"},
	"lancaserp": {"kind": "weapon", "found": 1, "chapter": "pecado", "moves": "lance", "name": "Lança da Criação: Serpente", "prop": "lancaserp", "live": "serpent", "aura": "#3dff8a", "text": "A lança nascida da fênix, com a serpente verde enrolada na lâmina. Longa, nas duas mãos: estocadas e arcos amplos.", "trail": {"a": "#3dff8a", "b": "#064a24", "hot": "#e4ffee", "style": 3}, "icon": "lancaserp"},
	"rubra": {"kind": "weapon", "moves": "sword", "name": "Espada Rubra", "text": "Uma espada média com lâmina de rubi vermelho-sangue.", "prop": "rubra", "tune": {"light": [16, 16, 20, 33], "post": 1.1}, "trail": {"a": "#ff2f4e", "b": "#7a0418", "hot": "#ffd9d2", "style": 2}, "icon": "rubra"},
	"maul": {"kind": "weapon", "moves": "maul", "name": "Marreta", "prop": "maul", "text": "Uma marreta nas duas mãos. Muito lenta e pesada: bate muito mais forte que qualquer lâmina e esmaga a guarda.", "tune": {"rate": 0.68, "slow": 0.64, "light": [26, 26, 31, 51]}, "icon": "maul"},
	"cacadora": {"kind": "weapon", "moves": "katana", "name": "Katana Caçadora", "prop": "cacadora", "text": "Uma velha katana de caça, enferrujada sobre o metal dourado. Um pouco mais lenta que uma lâmina sã, e corta mais fundo.", "tune": {"rate": 1.08, "light": [16, 16, 20, 33], "post": 1.1}, "trail": {"a": "#e8b84a", "b": "#7a3a10", "hot": "#fff0c4", "style": 2}, "icon": "cacadora"},
	"saqueadora": {"kind": "weapon", "moves": "maul", "name": "Espada Saqueadora", "prop": "saqueadora", "aura": "#46d672", "text": "Uma espada grande envolta em energia verde, nas duas mãos. Lenta e pesada, de longo alcance, esmaga a guarda.", "tune": {"rate": 0.74, "slow": 0.72, "range": 3.5, "stop": 2, "light": [25, 25, 31, 50], "post": 1.4}, "trail": {"a": "#5cff9a", "b": "#0c5a30", "hot": "#e8ffe8", "style": 2}, "icon": "saqueadora"},
	"hook": {"kind": "acc", "name": "Corda com Gancho", "text": "Mire e dispare: o gancho prende onde a mira está e puxa Mikhail até lá, no chão ou junto do chefe.", "prop": "hook", "cool": 2.5, "walk": 3.4, "range": 17, "speed": 27, "icon": "hook"},
	"picareta": {"kind": "acc", "name": "Picareta", "text": "Mire e arremesse. Ela fica onde cair: passe por cima para recuperá-la antes de arremessar de novo.", "prop": "picareta", "cool": 0, "walk": 3.2, "speed": 30, "dmg": 85, "head": 140, "post": 16, "reach": 1.15, "icon": "picareta"},
	"botas": {"kind": "acc", "found": 1, "name": "Botas de Ferro", "text": "Puxe como uma ferramenta e confirme para fechar a trava. Pesado, ele anda devagar, não salta e vai ao fundo. Confirme de novo para soltar.", "prop": "bare", "cool": 0.5, "walk": 3, "icon": "botas"},
	"carretel": {"kind": "acc", "found": 1, "name": "Carretel de Cobre", "text": "Puxe como uma ferramenta e confirme para cravar uma estaca onde está: o fio vai de uma à outra, até três. Confirme sobre uma estaca para recolher. O cobre não atravessa pedra.", "prop": "bare", "cool": 0.4, "walk": 3.4, "icon": "carretel"},
	"retalhadora": {"kind": "weapon", "moves": "katana", "name": "Retalhadora de Nuvens", "prop": "retalhadora", "text": "Uma katana do vento, com nuvens no fio e um dragão na guarda. Alcança mais que uma lâmina comum e corta um pouco mais leve.", "tune": {"range": 3.45, "stop": 1.9, "light": [14, 14, 17, 29], "post": 0.95}, "trail": {"a": "#7ff2e4", "b": "#12706c", "hot": "#eafffb", "style": 2}, "icon": "retalhadora"},
	"starcutter": {"kind": "weapon", "moves": "katana", "name": "Starcutter", "prop": "starcutter", "text": "Uma lâmina de energia azul num punho negro. A espada mais rápida que existe, com golpes um pouco mais leves.", "tune": {"rate": 1.26, "light": [13, 13, 16, 28], "post": 0.85}, "trail": {"a": "#4aa8ff", "b": "#0a2c8a", "hot": "#ffffff", "style": 2}, "icon": "starcutter"},
	"escudo": {"kind": "acc", "name": "Escudo de Metal", "worn": "buckler", "text": "Um escudo redondo de aço no braço esquerdo. Aparar fica mais fácil, o bloqueio dura mais e passa muito menos dano.", "guard": 0.46, "chip": 0.12, "window": 1.2, "icon": "escudo"},
	"teia": {"kind": "acc", "name": "Teia de Aura", "text": "Mire e dispare um fio grudento de aura elétrica. Um inimigo no ar ou cambaleando é puxado até você; um pesado, ou o chão, puxa você até ele.", "prop": "bare", "cool": 3.5, "walk": 3.4, "range": 17, "speed": 30, "shock": 16, "icon": "teia"},
	"sal": {"kind": "acc", "name": "Pedra de Sal", "text": "Ajoelhe e faça um círculo de sal onde está. Por 14 s o inimigo dentro dele fica mais lento, bate 30% mais fraco, leva 20% mais dano e quebra antes. Atraia-o.", "prop": "bare", "cool": 20, "walk": 3.4, "r": 4, "time": 14, "at": 0.4, "end": 0.66, "rate": 0.8, "weak": 0.7, "hurt": 1.2, "post": 1.5, "icon": "sal"},
	"frasco": {"kind": "use", "brew": 1, "name": "Frasco de Geada", "prop": "frostflask", "aim": "aimThrow", "cool": 0, "walk": 3.4, "at": 0.4, "end": 0.66, "icon": "frasco"},
	"oleo": {"kind": "use", "brew": 1, "name": "Óleo de Cova", "prop": "oilflask", "aim": "aimThrow", "cool": 0, "walk": 3.4, "at": 0.4, "end": 0.66, "icon": "oleo"},
	"isca": {"kind": "use", "brew": 1, "name": "Isca de Chifre", "prop": "hornlure", "aim": "aimThrow", "cool": 0, "walk": 3.4, "at": 0.4, "end": 0.66, "icon": "isca"},
	"lampiao": {"kind": "acc", "found": 1, "name": "Lampião Azul", "text": "Aceso no cinto de Thomas. Dentro da luz, o lugar aparece como era antes. Use para pousar no chão; de perto, para recolher.", "prop": "lantern", "cool": 0, "walk": 3.4, "at": 0.4, "end": 0.66, "icon": "lampiao"},
	"trio": {"kind": "ult", "name": "Ataque de Trio", "cost": 100, "with": ["shinkai", "thomas", "mikhail"], "text": "Os três caem sobre um alvo por três lados e terminam juntos. Exige a equipe inteira de pé.", "icon": "trio"},
	"traje": {"kind": "outfit", "name": "Traje de Caçador", "icon": "mantle", "text": "O casaco e as botas dele."},
	"original": {"kind": "outfit", "name": "Traje Original", "icon": "kimono", "wear": "original", "text": "Mikhail de haori branco, com o kanji do vento nas costas. Shinkai de camisa branca sobre a blusa longa preta. Thomas em roupas reais pretas."},
	"akademia": {"kind": "outfit", "name": "Uniforme da Akademia", "icon": "tie", "wear": "akademia", "text": "A veste da escola do castelo: em roxo no Mikhail, em dourado no Shinkai, metade de cada no Thomas."},
	"armadura": {"kind": "outfit", "name": "Armadura Gótica", "icon": "armor", "wear": "plate", "text": "Armadura completa ao estilo alemão, sem o elmo. Muda o visual, não o jeito de lutar."},
	"primeva": {"kind": "outfit", "found": 1, "chapter": "cinzeiro", "name": "Armadura de Pedra Primeva", "icon": "primeva", "wear": "primeva", "text": "Placas de pedra de meteoro refinada. Roxo no Mikhail, laranja no Shinkai, metade de cada no Thomas. Muda o visual, não o jeito de lutar."},
	"natal": {"kind": "outfit", "name": "Traje de Natal", "icon": "santa", "wear": "xmas", "text": "Vestidos para o Natal: Mikhail de Papai Noel, Thomas de duende, Shinkai de suéter de tricô e galhada."},
	"vestes": {"kind": "outfit", "name": "Vestes de Caçador", "icon": "tricorne", "wear": "hunter", "text": "Um casacão gasto com capa nos ombros, um tricórnio e um pano no rosto. Igual para os três."},
	"corpo": {"kind": "outfit", "name": "Corpo Base", "icon": "body", "wear": "base", "text": "Sem roupa nem armadura, só o short de compressão. Para ver o corpo que veste o equipamento."},
	"osso": {"kind": "weapon", "found": 1, "moves": "sword", "name": "Espada de Osso", "prop": "osso", "text": "Uma mandíbula e uma espinha, afiadas por alguém com tempo de sobra. Corta fundo.", "tune": {"rate": 1, "light": [19, 19, 24, 38], "range": 3.3, "post": 1.2}, "trail": {"a": "#f1e6c8", "b": "#6a4a2a", "hot": "#ffffff", "style": 2}, "icon": "osso"},
	"geada": {"kind": "weapon", "found": 1, "moves": "rapier", "name": "Lança de Geada", "prop": "geada", "text": "Forjada em torno de um coração de gelo da Cidade Soterrada. Uma estocada longa e rápida que corta gelando.", "tune": {"rate": 1.18, "light": [16, 16, 19, 33], "range": 3.7, "post": 0.9}, "trail": {"a": "#9be8ff", "b": "#1d4f9a", "hot": "#ffffff", "style": 2}, "icon": "geada"},
	"chifre": {"kind": "weapon", "found": 1, "moves": "hatchet", "name": "Machado de Chifre", "prop": "chifre", "text": "Dois chifres de demônio presos a um cabo de ferro, ainda quentes. Nada quebra uma guarda mais rápido.", "tune": {"light": [21, 21, 26, 42], "post": 1.55}, "trail": {"a": "#ff6a2a", "b": "#6a1006", "hot": "#ffe6b0", "style": 2}, "icon": "chifre"},
	"noite": {"kind": "weapon", "found": 1, "moves": "katana", "name": "Noite de Satã", "prop": "noite", "aura": "#a04cff", "text": "A lâmina negra do samurai no céu púrpura. Ela não quebrou quando ele quebrou.", "tune": {"rate": 1.16, "light": [17, 17, 21, 35], "range": 3.3, "post": 1.05}, "trail": {"a": "#b45cff", "b": "#2a0a5a", "hot": "#f4e4ff", "style": 2}, "icon": "noite"},
	"rifle": {"kind": "acc", "name": "Rifle de Caça", "text": "Segure para mirar por cima do ombro e atire. Um tiro pesado, com a mesma força a qualquer distância; na cabeça quase dobra. Demora a recarregar.", "prop": "rifle", "cool": 13, "dmg": 105, "head": 185, "post": [24, 40], "kick": 9, "drag": 8, "climb": 0.085, "after": 0.66, "shake": 0.6, "stop": [0.13, 0.2], "push": 9, "fire": "rifleShot", "walk": 2.3, "icon": "rifle"},
	"escopeta": {"kind": "acc", "name": "Escopeta", "text": "Dois canos serrados. De perto derruba qualquer guarda; de longe os chumbos se espalham e quase não ferem. O coice joga Thomas para trás.", "prop": "escopeta", "cool": 7, "pellets": 9, "dmg": 17, "head": 23, "post": [34, 52], "near": 3.5, "full": 10, "reach": 13, "spread": 0.055, "fat": 0.15, "kick": 17, "drag": 7, "climb": 0.19, "after": 0.82, "shake": 0.85, "stop": [0.06, 0.2], "push": 14, "fire": "shotgunShot", "walk": 2.3, "icon": "escopeta"},
	"pistola": {"kind": "acc", "name": "Pistola", "text": "Nas duas mãos. Tiro leve que volta a ficar pronto quase na hora, para não deixar o inimigo em paz.", "prop": "pistola", "cool": 1.6, "dmg": 14, "head": 25, "post": [4, 8], "kick": 3, "drag": 11, "climb": 0.03, "after": 0.34, "shake": 0.24, "stop": [0.045, 0.08], "push": 3.5, "walk": 3.6, "aim": "aimPistol", "fire": "pistolShot", "icon": "pistola"},
}
const SINDRI := {
	"lancara": {"dmg": 1.18, "post": 1.1, "aura": "#d81830", "fire": "#d81830", "trail": {"a": "#ff2a3c", "b": "#6a040c", "hot": "#ffd4c8", "style": 2}},
	"lancaserp": {"dmg": 1.18, "post": 1.1, "aura": "#d81830", "fire": "#d81830", "trail": {"a": "#ff2a3c", "b": "#6a040c", "hot": "#ffd4c8", "style": 2}},
	"katana": {"dmg": 1.18, "post": 1.1, "aura": "#2f7cff", "trail": {"a": "#4a9cff", "b": "#0a2c8a", "hot": "#e8f4ff", "style": 2}},
}
const CAP := {
	"rate": 1.28,
	"dmg": 1.4,
}
const ROOM := {
	"skills": 3,
	"acc": 3,
}
const GEAR := {
	"kaizerluz": {"items": ["alvorada", "feixesol", "graca", "solcruz", "aurora", "traje"], "start": {"skills": ["alvorada", "feixesol", "graca"], "ult": "solcruz", "weapon": "aurora", "acc": [null, null, null]}},
	"shinkai": {"items": ["indra", "manto", "passo", "cintila", "absorve", "disparo", "tsukuyomi", "raijin", "raijinS", "thousand", "trio", "traje", "primeva", "original", "akademia", "natal", "vestes", "armadura", "corpo", "rifle", "pistola", "carretel", "katana", "osso", "geada", "chifre", "noite", "drill", "rapier", "karate"], "start": {"skills": ["indra", "manto", "passo"], "ult": "thousand", "weapon": "katana", "acc": ["pistola", null, null]}},
	"thomas": {"items": ["chute", "incons", "esquivaD", "suplex", "clareza", "shukoudan", "socoaura", "rastro", "veneno", "derreter", "dual", "brothers", "tsukuyomi", "doentio", "trio", "traje", "primeva", "original", "akademia", "natal", "vestes", "armadura", "corpo", "escopeta", "teia", "sal", "lampiao", "lancara", "lancaserp", "hatchet", "osso", "geada", "chifre", "noite", "cacadora", "saqueadora", "rapier", "brawl"], "start": {"skills": ["chute", "incons", "esquivaD"], "ult": "doentio", "weapon": "hatchet", "acc": ["escopeta", null, null]}},
	"mikhail": {"items": ["hound", "dandelion", "windblade", "corrente", "tentaculo", "wakazeG", "canhao", "canhaoG", "dente", "spin", "cinetico", "genjutsu", "ventania", "dual", "brothers", "tsukuyomi", "wakaze", "trio", "traje", "primeva", "original", "akademia", "natal", "vestes", "armadura", "corpo", "rubra", "osso", "geada", "chifre", "noite", "maul", "rapier", "retalhadora", "starcutter", "sambo", "rifle", "hook", "picareta", "escudo", "botas", "kazerehai"], "start": {"skills": ["hound", "dandelion", "windblade"], "ult": "wakaze", "weapon": "rubra", "acc": ["rifle", null, null]}},
}
const MOVES := {
	"katana": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.14, "range": 3.1, "stop": 1.75, "light": [15, 15, 18, 30], "heavy": [56, 0.4, 0.58]},
	"sword": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.27, 0.26, 0.29, 0.43], "rate": 1.08, "range": 3.1, "stop": 1.8, "light": [15, 15, 19, 30], "heavy": [58, 0.4, 0.58]},
	"rapier": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.2, "range": 3.5, "stop": 2.05, "light": [13, 13, 16, 30], "heavy": [54, 0.4, 0.58]},
	"lance": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.02, "range": 3.8, "stop": 2.3, "light": [17, 17, 21, 36], "heavy": [66, 0.4, 0.58], "weight": 1.15},
	"drill": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 0.92, "range": 4.1, "stop": 2.3, "light": [20, 20, 24, 40], "heavy": [78, 0.4, 0.62], "weight": 1.25},
	"maul": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 0.8, "range": 3.2, "stop": 1.85, "light": [27, 27, 33, 54], "heavy": [108, 0.4, 0.66], "slow": 0.76, "post": 1.5, "weight": 1.6},
	"hatchet": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1, "range": 2.7, "stop": 1.5, "light": [20, 20, 24, 38], "heavy": [74, 0.4, 0.62], "post": 1.35, "weight": 1.35},
	"karate": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.3, "range": 2.7, "stop": 1.35, "light": [12, 12, 15, 27], "heavy": [52, 0.4, 0.58]},
	"brawl": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.08, "range": 2.6, "stop": 1.25, "light": [16, 17, 20, 34], "heavy": [66, 0.4, 0.58], "post": 1.35, "weight": 1.2},
	"sambo": {"hits": [0.15, 0.14, 0.152, 0.195], "cancel": [0.26, 0.25, 0.28, 0.42], "rate": 1.2, "range": 2.65, "stop": 1.3, "light": [13, 14, 17, 30], "heavy": [58, 0.4, 0.58], "toss": 1.35},
}
const STATS := {
	"damage": ["Dano", 12, 38],
	"speed": ["Velocidade", 2, 4.5],
	"reach": ["Alcance", 2.2, 4.3],
	"guard": ["Quebra de guarda", 0.6, 1.65],
	"charged": ["Carregado", 35, 115],
}
const TRAITS := {
	"katana": {"name": "Iaijutsu", "text": "O primeiro golpe até 3 s depois de uma aparada ou esquiva perfeita bate 40% mais forte.", "window": 3, "dmg": 1.4},
	"drill": {"name": "Trituração", "text": "Cada golpe de uma sequência sem pausa soma 6% de quebra de guarda, até 48%.", "step": 0.06, "max": 0.48},
	"hatchet": {"name": "Abate", "text": "Bate 30% mais forte em inimigo com menos de 30% de vida.", "below": 0.3, "dmg": 1.3},
	"rapier": {"name": "Ponta", "text": "Um golpe que acerta no último terço do alcance bate 25% mais forte.", "from": 0.66, "dmg": 1.25},
	"karate": {"name": "Fluxo", "text": "Os golpes devolvem 40% mais aura.", "aura": 1.4},
	"brawl": {"name": "Sem Regras", "text": "Bate 35% mais forte com a guarda do inimigo quebrada.", "dmg": 1.35},
	"sambo": {"name": "Arremessador", "text": "Arremessos batem 35% mais forte."},
	"rubra": {"name": "Fio de Rubi", "text": "Cada nível do golpe carregado soma 12% além da carga.", "step": 0.12},
	"maul": {"name": "Quebra-Terra", "text": "Um golpe carregado, em qualquer nível, quebra o dobro de guarda.", "post": 2},
	"cacadora": {"name": "Ferrugem", "text": "O golpe pesado deixa uma ferida que causa 30 de dano em 3 s.", "dmg": 30, "ticks": 6, "time": 3},
	"saqueadora": {"name": "Saque", "text": "O golpe pesado que acerta devolve 8 de aura a mais.", "aura": 8},
	"retalhadora": {"name": "Vento a Favor", "text": "Bate 25% mais forte até 1,5 s depois de uma esquiva.", "window": 1.5, "dmg": 1.25},
	"starcutter": {"name": "Sobrecarga", "text": "Bate 20% mais forte com 80 de aura ou mais.", "from": 80, "dmg": 1.2},
	"osso": {"name": "Tutano", "text": "Cada golpe que acerta cura 0,8% da vida.", "heal": 0.008},
	"geada": {"name": "Congelamento", "text": "O golpe pesado gela o inimigo por 3 s: ele demora mais entre os ataques.", "time": 3},
	"chifre": {"name": "Chifrada", "text": "Quebra 50% mais guarda de um inimigo no meio de um ataque.", "post": 1.5},
	"noite": {"name": "Última Noite", "text": "Bate 25% mais forte com a sua vida abaixo da metade.", "below": 0.5, "dmg": 1.25},
}
const FORMS := {
	"dourada": {"name": "Forma Dourada", "slots": ["caca", "azrael"], "note": "Golpes leves acertam duas vezes, uma corrente queima quem chegar perto", "pal": {"hero": 1, "a": "#ffd03c", "b": "#ff8a10", "hot": "#fff7d2", "style": 0}, "twice": 1, "current": {"r": 3, "dmg": 5, "every": 0.5}},
	"prateada": {"name": "Forma Prateada", "slots": ["alice", "tornado"], "note": "Esquivas mais longas e baratas, passos rápidos; quem erra perde a vez", "pal": {"hero": 1, "a": "#dfe6ff", "b": "#8f7bff", "hot": "#ffffff", "style": 2}, "eyes": 1, "reflex": 1.6, "tire": 0.5, "run": 1.2, "late": 0.9},
}
const HEROES := {
	"kaizerluz": {"name": "Kaizer", "moves": "katana", "weapon": "Aurora", "element": "Light", "line": "Passos leves, cortes largos e a luz do sol no fio. Faz de tudo um pouco, e tudo bem feito.", "passive": "A Graça do Sol acende a lâmina", "attr": {"power": 1.08, "post": 1.08, "vigor": 1, "speed": 1.1, "run": 1.12, "dodge": 0.84, "window": 1.1, "ranged": 1.12, "reach": 1.04, "hold": 1.15, "aura": 1.07, "reload": 0.9}, "focus": [0.63, 0.11], "tune": {}, "points": {"strength": 4, "vigor": 3, "agility": 5, "range": 4, "control": 4}, "guest": 1},
	"shinkai": {"name": "Shinkai", "moves": "katana", "weapon": "Katana", "element": "Lightning", "line": "Mãos e pés mais rápidos. Golpes mais leves, muitos deles, e nunca onde o inimigo mira.", "passive": "Aparadas perfeitas chamam um raio", "skill": "Raijin", "form": "dourada", "attr": {"power": 1.08, "post": 1.08, "vigor": 1.1, "speed": 1.1, "run": 1.12, "dodge": 0.84, "window": 1.1, "ranged": 1, "reach": 1, "hold": 1, "aura": 1, "reload": 1}, "focus": [0.45, 0.33], "tune": {}, "points": {"strength": 4, "vigor": 4, "agility": 5, "range": 3, "control": 3}},
	"thomas": {"name": "Thomas", "moves": "hatchet", "weapon": "Machadinha de Combate", "element": "Corrosion", "line": "Precisa estar colado no inimigo. Curto, brutal e pesado: cada golpe conta.", "passive": "Golpes pesados deixam ácido que queima a postura", "attr": {"power": 1.16, "post": 1.16, "vigor": 1.2, "speed": 0.95, "run": 0.94, "dodge": 1.08, "window": 0.95, "ranged": 0.76, "reach": 0.92, "hold": 0.85, "aura": 0.9299999999999999, "reload": 1.1}, "focus": [0.49, 0.29], "tune": {}, "points": {"strength": 5, "vigor": 5, "agility": 2, "range": 1, "control": 2}},
	"mikhail": {"name": "Mikhail", "moves": "sword", "weapon": "Espada Rubra", "element": "Wind", "line": "Luta com a cabeça: raio, rifle e vento de longe, a lâmina quando precisa.", "passive": "A segunda esquiva não tem recuperação", "form": "prateada", "attr": {"power": 1.08, "post": 1.08, "vigor": 1.1, "speed": 1.05, "run": 1.06, "dodge": 0.92, "window": 1.05, "ranged": 1.24, "reach": 1.08, "hold": 1.15, "aura": 1.07, "reload": 0.9}, "focus": [0.52, 0.37], "tune": {}, "points": {"strength": 4, "vigor": 4, "agility": 4, "range": 5, "control": 4}},
}

static var BOON := {
	"relic": null, "attr": null, "has": null, "gear": null,
	"save": null, "forge": null, "open": null,
}


static func forjar() -> void:
	Store.write_json(SINDRI_KEY, {"forjado": true})


static func forged(weapon_id: String) -> Variant:
	if not SINDRI.has(weapon_id):
		return null
	var saved: Dictionary = Store.read_json(SINDRI_KEY, {})
	return SINDRI[weapon_id] if saved.get("forjado", false) else null


static func choices(hero_id: String, kind: String) -> Array:
	var hero: Variant = GEAR.get(hero_id)
	if hero == null:
		return []
	var result := []
	var won := Campaign.cleared()
	for key in hero.items:
		var item: Dictionary = ITEMS[key]
		if item.kind != kind:
			continue
		var chapter: String = item.get("chapter", "")
		if not item.get("found") or _boon_has(key) or (
				not chapter.is_empty() and (won.has(chapter) or forged(key) != null)):
			result.append(key)
	return result


static func loadout(hero_id: String) -> Variant:
	return _loadout(hero_id, _stored())


static func equip(hero_id: String, slot: String, item_id: Variant, index: int = 0) -> Variant:
	var stored := _stored()
	var kit: Variant = _loadout(hero_id, stored)
	if kit == null or not kit.has(slot):
		return kit
	if item_id != null and not choices(hero_id, slot).has(item_id):
		return kit
	if ROOM.has(slot):
		if index < 0 or index >= ROOM[slot]:
			return kit
		var row: Array = kit[slot]
		var from := row.find(item_id) if item_id != null else -1
		if from >= 0:
			row[from] = row[index]
		row[index] = item_id
	elif item_id != null:
		kit[slot] = item_id
	else:
		return kit
	stored[hero_id] = kit
	if BOON.gear is Dictionary:
		var save_hook: Variant = BOON.save
		if save_hook is Callable and save_hook.is_valid():
			save_hook.call()
	else:
		Store.write_json(KEY, stored)
	return kit


static func lent(hero_id: String, index: int) -> Variant:
	var hero: Dictionary = HEROES.get(hero_id, {})
	var form: Dictionary = FORMS.get(hero.get("form"), {})
	var slots: Array = form.get("slots", [])
	return slots[index] if index >= 0 and index < slots.size() else null


static func fighting_as(hero_id: String, empty: bool = false, lend: Variant = null) -> Dictionary:
	var hero: Dictionary = HEROES.get(hero_id, {})
	if hero.is_empty():
		return {}
	var weapon_id: Variant = lend
	if empty:
		weapon_id = null
		for key in choices(hero_id, "weapon"):
			if ITEMS[key].get("prop") == "bare":
				weapon_id = key
				break
	elif weapon_id == null:
		weapon_id = loadout(hero_id).weapon
	var weapon: Dictionary = ITEMS.get(weapon_id, {})
	var style: String = weapon.get("moves", hero.moves)
	var stats := hero.duplicate()
	stats.merge(MOVES[style], true)
	stats.merge(hero.tune, true)
	stats.merge(weapon.get("tune", {}), true)
	stats.moves = style
	stats["trait"] = weapon_id
	var upgraded: Variant = forged(weapon_id) if weapon_id != null else null
	if upgraded != null:
		stats.light = stats.light.map(func(hit: float) -> int: return roundi(hit * upgraded.dmg))
		stats.heavy = stats.heavy.duplicate()
		stats.heavy[0] = roundi(stats.heavy[0] * upgraded.dmg)
		stats.post = stats.get("post", 1.0) * upgraded.post
	var attr_hook: Variant = BOON.attr
	if attr_hook is Callable and attr_hook.is_valid():
		stats.attr = attr_hook.call(hero_id, hero.attr)
	stats.rate *= stats.attr.speed
	stats.range *= stats.attr.reach
	stats.stop *= stats.attr.reach
	return stats


static func forge_level(item_id: String) -> int:
	var forge_hook: Variant = BOON.forge
	return int(forge_hook.call(item_id)) if forge_hook is Callable and forge_hook.is_valid() else 0


static func weapon_stats(item_id: String, plus_level: int = 0, hero_id: String = "") -> Dictionary:
	var weapon: Dictionary = ITEMS.get(item_id, {})
	if weapon.get("kind") != "weapon":
		return {}
	var stats: Dictionary = MOVES[weapon.moves].duplicate()
	var hero: Dictionary = HEROES.get(hero_id, {})
	stats.merge(hero.get("tune", {}), true)
	stats.merge(weapon.get("tune", {}), true)
	var hard := 1.0 + 0.08 * plus_level
	var raw := {
		"damage": _sum(stats.light) / stats.light.size() * hard,
		"speed": stats.light.size() / _sum(stats.cancel) * stats.rate,
		"reach": stats.range, "guard": stats.get("post", 1.0),
		"charged": stats.heavy[0] * hard,
	}
	var bars := {}
	for stat in STATS:
		var bounds: Array = STATS[stat]
		bars[stat] = roundi(clampf(100.0 * (raw[stat] - bounds[1]) / (bounds[2] - bounds[1]), 5.0, 100.0))
	return bars


static func _sum(values: Array) -> float:
	var total := 0.0
	for value in values:
		total += value
	return total


static func _stored() -> Dictionary:
	if BOON.gear is Dictionary:
		return BOON.gear
	return Store.read_json(KEY, {})


static func _boon_has(item_id: String) -> bool:
	var has_hook: Variant = BOON["has"]
	return has_hook is Callable and has_hook.is_valid() and bool(has_hook.call(item_id))


static func _loadout(hero_id: String, stored: Dictionary) -> Variant:
	if not GEAR.has(hero_id):
		return null
	var start: Dictionary = GEAR[hero_id].start
	var saved: Variant = stored.get(hero_id)
	if not saved is Dictionary:
		saved = start
	var kit := {}
	for slot in ROOM:
		var source: Variant = saved.get(slot)
		if not source is Array:
			source = start[slot]
		var available := choices(hero_id, slot)
		var row := []
		for i in range(ROOM[slot]):
			var item: Variant = source[i] if i < source.size() else null
			row.append(item if available.has(item) and not row.has(item) else null)
		kit[slot] = row
	for slot in ["ult", "weapon", "outfit"]:
		var item: Variant = saved.get(slot)
		kit[slot] = item if choices(hero_id, slot).has(item) else start.get(slot, "traje")
	return kit
