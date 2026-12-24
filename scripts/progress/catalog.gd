class_name Catalog
extends Object
# Tudo o que se ganha e se equipa, só como dados. Portado de gear.js, skillset.js, arts.js e wild/progress.js
# do jogo web. kit.gd executa; save.gd guarda.
#  hits: [tempo, dano, postura, reação, alcance]   reação: "" leve, "heavy", "launch", "blast", "break"
#  ev: [tempo, evento] (ver Kit._event)   inv: trecho em que nada acerta   dash: [de, até, distância final, velocidade]
#  lv: nível da equipe que libera   who: só destes heróis

const HEROES := ["shinkai", "mikhail", "thomas"]
const SH := ["shinkai"]
const MI := ["mikhail"]
const TH := ["thomas"]

const SKILLS := {
	# ---- Shinkai ----
	"indra": {"name": "Lâmina de Indra", "who": SH, "lv": 1, "cost": 30, "cool": 18, "clip": "conjure", "inv": [0.1, 0.5], "ev": [[0.36, "indra"]], "buff": 16.0,
		"text": "Uma lâmina de raio envolve o aço: mais dano e alcance, e cada golpe pesado chama um raio do céu."},
	"manto": {"name": "Manto da Tempestade", "who": SH, "lv": 1, "cost": 28, "cool": 16, "clip": "mantle", "inv": [0.1, 0.45], "ev": [[0.3, "manto"]], "buff": 14.0,
		"text": "Corre e ataca mais rápido. Cada esquiva deixa um duplo de raio que explode perto do inimigo."},
	"passo": {"name": "Passo Trovejante", "who": SH, "lv": 1, "cost": 15, "cool": 2, "clip": "raijinDash", "inv": [0.0, 0.4], "ev": [[0.05, "passo"]], "end": 0.42, "quick": true,
		"text": "Some e reaparece em qualquer direção, intocável. Atravessar o inimigo o corta com raio."},
	"step": {"name": "Raio Cortante", "who": SH, "lv": 2, "cost": 25, "cool": 4, "clip": "raijinDash", "inv": [0.05, 0.6], "ev": [[0.12, "through"], [0.46, "through"]],
		"text": "Atravessa o inimigo com um corte de raio e volta cortando."},
	"circle": {"name": "Círculo de Raijin", "who": SH, "lv": 3, "cost": 30, "cool": 7, "clip": "area", "inv": [0.1, 0.55], "ev": [[0.22, "pull"], [0.34, "circle"]],
		"hits": [[0.22, 35, 6, "", 6.0], [0.4, 120, 18, "launch", 4.6]],
		"text": "Um giro completo: o raio puxa o inimigo e depois o joga para o alto. Começa combos aéreos."},
	"cintila": {"name": "Cintilação", "who": SH, "lv": 4, "cost": 22, "cool": 15, "clip": "tense", "ev": [[0.3, "cintila"]], "buff": 12.0,
		"text": "Esquivas duram mais. Cada golpe esquivado ou aparado é respondido por um raio."},
	"lance": {"name": "Lança de Raijin", "who": SH, "lv": 5, "cost": 32, "cool": 8, "clip": "range", "hold": 0.28, "inv": [0.2, 0.5], "ev": [[0.36, "lance"]],
		"text": "Segure para mirar: um raio atravessa o inimigo, fica cravado e chama mais três do céu."},
	"absorve": {"name": "Absorver Carga", "who": SH, "lv": 6, "cost": 0, "cool": 3, "clip": "parry", "ev": [[0.0, "absorb"]], "end": 0.33, "quick": true,
		"text": "Um parry que guarda o golpe, até os vermelhos. Com três cargas, aperte de novo para soltar tudo."},
	"caca": {"name": "Caça-Relâmpago", "who": SH, "lv": 1, "form": "dourada", "cost": 35, "cool": 10, "clip": "kame", "hold": 0.56, "inv": [0.4, 1.2], "ev": [[0.68, "beam_gold"]],
		"text": "Junte raio dourado nas mãos (segure) e solte um feixe devastador."},
	# seis cortes; aperte leve no fim para até mais quatro
	"azrael": {"name": "Azrael", "who": SH, "lv": 1, "form": "dourada", "cost": 55, "cool": 8, "clip": "azraelCuts", "inv": [0.3, 1.24], "dash": [0.1, 0.36, 1.9, 28.0], "ev": [[0.37, "azrael"], [0.49, "azrael"], [0.61, "azrael"], [0.73, "azrael"], [0.85, "azrael"], [1.11, "azraelEnd"]],
		"hits": [[0.40, 28, 3, "", 4.4], [0.52, 28, 3, "", 4.4], [0.64, 28, 3, "", 4.4], [0.76, 28, 3, "", 4.4], [0.88, 28, 3, "", 4.4], [1.14, 130, 24, "blast", 4.4]],
		"text": "Uma lâmina de aura dourada: seis cortes num borrão. Aperte leve para até quatro a mais antes do último."},
	# ---- Thomas ----
	"chute": {"name": "Chute Doentio", "who": TH, "lv": 1, "cost": 24, "cool": 4, "clip": "sickKick", "inv": [0.25, 0.55], "dash": [0.1, 0.42, 1.6, 16.0], "ev": [[0.38, "sickarc"]],
		"hits": [[0.42, 150, 16, "blast", 3.2]], "sick": 1,
		"text": "Chute brutal, mais forte a cada estágio de Doença, que passa a corroer o inimigo."},
	"incons": {"name": "Inconsciência", "who": TH, "lv": 1, "cost": 34, "cool": 20, "clip": "letGo", "inv": [0.2, 0.7], "ev": [[0.5, "incons"]], "buff": 12.0,
		"text": "Solta os sentidos: golpes muito mais fortes, e o que ele leva não o interrompe."},
	"esquivaD": {"name": "Esquiva Doentia", "who": TH, "lv": 1, "cost": 10, "cool": 2, "clip": "dodgeF", "inv": [0.0, 0.34], "ev": [[0.04, "poisonleap"]], "end": 0.44, "quick": true, "sick": 1,
		"text": "Um salto envenenado muito rápido, que deixa uma poça para trás."},
	"suplex": {"name": "Suplex", "who": TH, "lv": 2, "cost": 25, "cool": 7, "clip": "suplex", "inv": [0.05, 1.0], "dash": [0.0, 0.25, 1.1, 18.0], "sick": 1,
		"text": "Agarra e crava o inimigo no chão. Aperte leve quando ele bater para emendar outro, até três."},
	"shukoudan": {"name": "Shukoudan", "who": TH, "lv": 3, "cost": 30, "cool": 7, "clip": "shukoudan", "inv": [0.2, 0.6], "dash": [0.15, 0.5, 1.4, 22.0], "ev": [[0.5, "acid"]],
		"hits": [[0.52, 160, 22, "blast", 3.4]],
		"text": "Avança e descarrega todo o peso do corpo num soco de corrosão."},
	"clareza": {"name": "Clareza", "who": TH, "lv": 4, "cost": 22, "cool": 16, "clip": "sense", "ev": [[0.42, "clareza"]], "buff": 12.0,
		"text": "Lê o inimigo: parry mais fácil, contra-ataques mais fortes e o primeiro golpe escapa sozinho."},
	"socoaura": {"name": "Soco de Aura", "who": TH, "lv": 5, "cost": 28, "cool": 6, "clip": "socoAura", "inv": [0.2, 0.6], "ev": [[0.44, "aurashot"]],
		"text": "Um soco que dispara a própria aura em linha reta, de longe."},
	"rastro": {"name": "Rastro Corrosivo", "who": TH, "lv": 6, "cost": 30, "cool": 10, "clip": "rastro", "inv": [0.1, 0.5], "ev": [[0.4, "rastro"]],
		"text": "Rasga o chão: uma trilha de ácido corre até o inimigo e o lança para o alto."},
	"derreter": {"name": "Derreter", "who": TH, "lv": 8, "cost": 45, "cool": 20, "clip": "veins", "inv": [0.1, 0.8], "ev": [[0.45, "melt"]],
		"text": "A Doença explode de dentro dele: uma área de ácido que corrói o inimigo por vários segundos."},
	# ---- Mikhail ----
	"hound": {"name": "Passo do Cão-de-Caça", "who": MI, "lv": 1, "cost": 18, "cool": 3, "clip": "hound", "inv": [0.0, 0.55], "ev": [[0.1, "hound"]], "quick": true,
		"text": "Atravessa qualquer ataque como sombra e sai nas costas do inimigo. A sombra morde."},
	"dandelion": {"name": "Dente-de-Leão", "who": MI, "lv": 1, "cost": 32, "cool": 18, "clip": "dandelion", "ev": [[0.35, "dandelion"]], "buff": 12.0,
		"text": "Vento na arma: mais rápido e mais forte. Cada golpe planta uma semente; no fim todas estouram."},
	"windblade": {"name": "Lâmina de Vento", "who": MI, "lv": 1, "cost": 20, "cool": 4, "clip": "sweep", "inv": [0.1, 0.35], "ev": [[0.3, "windblade"]],
		"text": "Um crescente de vento que persegue, faz a volta e corta de novo."},
	"corrente": {"name": "Corrente de Vento", "who": MI, "lv": 2, "cost": 25, "cool": 7, "clip": "gale", "inv": [0.1, 0.55], "ev": [[0.34, "gale"]],
		"text": "Um giro que solta um redemoinho; conduza com o direcional. Levanta quem for pego."},
	"tentaculo": {"name": "Tentáculo de Vento", "who": MI, "lv": 3, "cost": 26, "cool": 6, "clip": "whip", "inv": [0.2, 0.6], "ev": [[0.3, "whip"], [0.54, "whip"], [0.82, "whip"]],
		"hits": [[0.32, 38, 6, "", 6.2], [0.56, 46, 6, "", 6.2], [0.84, 60, 14, "break", 6.2]],
		"text": "Três chicotadas de vento a até seis metros. A última puxa o inimigo."},
	"canhao": {"name": "Canhão de Aura", "who": MI, "lv": 4, "cost": 30, "cool": 9, "clip": "shot", "hold": 0.3, "inv": [0.3, 0.6], "ev": [[0.39, "beam"]],
		"text": "Segure para juntar, solte: um feixe de aura. Quanto mais junta, mais pesado."},
	"spin": {"name": "Giro Ciclone", "who": MI, "lv": 5, "cost": 30, "cool": 8, "clip": "spinBody", "inv": [0.1, 0.8], "dash": [0.1, 0.7, 1.0, 10.0], "ev": [[0.2, "spin"], [0.5, "spin"]],
		"hits": [[0.22, 36, 5, "", 3.6], [0.38, 36, 5, "", 3.6], [0.54, 36, 5, "", 3.6], [0.74, 80, 14, "launch", 3.8]],
		"text": "Gira como um ciclone, cortando várias vezes, e termina lançando."},
	"tornado": {"name": "Soco de Tornado", "who": MI, "lv": 1, "form": "prateada", "cost": 25, "cool": 6, "clip": "cyclone", "inv": [0.25, 0.6], "dash": [0.3, 0.47, 1.35, 40.0], "ev": [[0.47, "cyclone"]],
		"hits": [[0.48, 130, 18, "blast", 4.0]],
		"text": "Um soco em parafuso: o tornado leva o inimigo e o mói onde parar."},
	"canhaoG": {"name": "Canhão Gélido", "who": MI, "lv": 7, "cost": 45, "cool": 18, "clip": "skyRay", "hold": 0.36, "inv": [0.2, 0.8], "ev": [[0.46, "beam_ice"]],
		"text": "Um raio congelante de cima: o inimigo fica lento e o gelo no chão estoura."},
	"dente": {"name": "Campo de Dente-de-Leão", "who": MI, "lv": 8, "cost": 35, "cool": 22, "clip": "plant", "inv": [0.1, 0.6], "ev": [[0.4, "field"]], "buff": 12.0,
		"text": "Um campo de vento: dentro dele o inimigo bate mais fraco e voa o dobro."},
	"alice": {"name": "Alice", "who": MI, "lv": 1, "form": "prateada", "cost": 50, "cool": 0, "once": true, "clip": "alice", "inv": [0.0, 0.95], "ev": [[0.56, "alice"]], "buff": 12.0,
		"text": "Uma vez por luta. Por 12 s um golpe em cada dois passa ao largo, o vento corta de volta e o inimigo perde a vez."},
	# ---- de todos ----
	"tsukuyomi": {"name": "Mundo do Tsukuyomi", "who": HEROES, "lv": 6, "cost": 50, "cool": 0, "once": true, "clip": "sense", "inv": [0.1, 0.8], "ev": [[0.42, "tsukuyomi"]],
		"text": "Uma vez por luta. 24 s no Reino Sombrio: o inimigo fica lento, sofre 30% a mais e a aura enche sozinha."},
	"brothers": {"name": "Lâmina da Irmandade", "who": HEROES, "lv": 4, "cost": 45, "cool": 14, "clip": "twinCut", "inv": [0.0, 0.8], "dash": [0.08, 0.3, 1.9, 26.0], "team": true, "ev": [[0.0, "pair"], [0.23, "cross"], [0.37, "cross"], [0.51, "cross"]],
		"hits": [[0.24, 60, 6, "", 4.0], [0.38, 60, 6, "", 4.0], [0.52, 260, 30, "blast", 4.2]],
		"text": "Os três cortam como um só. Precisa da equipe inteira de pé."},
	"dual": {"name": "Soco da Dualidade", "who": HEROES, "lv": 9, "cost": 55, "cool": 16, "clip": "dualPunch", "inv": [0.0, 0.8], "dash": [0.24, 0.5, 1.7, 26.0], "team": true, "ev": [[0.0, "pair"], [0.49, "duo"]],
		"hits": [[0.5, 420, 36, "blast", 3.8]],
		"text": "Dois punhos, um alvo. Precisa da equipe inteira de pé."},
}

const ULTS := {
	"thousand": {"name": "Mil Trovões", "who": SH, "lv": 1, "dmg": 560.0, "clips": ["drawn", "storm"], "text": "Uma tempestade de cortes rápidos demais para ver, fechada por um raio."},
	"doentio": {"name": "Soco Doentio", "who": TH, "lv": 1, "dmg": 600.0, "clips": ["sickCoil", "sickFist"], "text": "Todo o veneno num só punho. Ele entra e explode do outro lado."},
	"wakaze": {"name": "Wakaze", "who": MI, "lv": 1, "dmg": 580.0, "clips": ["waForm", "waHit"], "text": "Uma esfera de vento na palma. Se acertar, nada fica de pé."},
	"wakazeG": {"name": "Wakaze: Estilo Criogênico", "who": MI, "lv": 5, "dmg": 460.0, "clips": ["waForm", "waHit"], "text": "Wakaze de gelo: menos dano, mas o inimigo fica congelado."},
	"trio": {"name": "Ataque de Trio", "who": HEROES, "lv": 7, "dmg": 700.0, "clips": ["awaken", "exec"], "team": true, "text": "Os três caem sobre um alvo por três lados. Precisa da equipe inteira de pé."},
}

# moves: estilo; light/heavy/rate/range/post: os números da arma; mesh: modelo em assets/weapons ("" = o do próprio herói, "bare" = mãos)
const WEAPONS := {
	"katana": {"name": "Katana", "who": SH, "lv": 1, "light": [15, 15, 18, 30], "heavy": 56, "rate": 1.14, "range": 3.1, "post": 1.0, "mesh": "", "text": "A própria lâmina, rápida e leve."},
	"drill": {"name": "Perfuradora de Montanhas", "who": SH, "lv": 6, "light": [20, 20, 24, 40], "heavy": 78, "rate": 0.92, "range": 4.1, "post": 1.3, "mesh": "drill", "color": Color(1.0, 0.7, 0.3), "text": "Lança em forma de broca. Lenta, pesada, o maior alcance."},
	"karate": {"name": "Mãos Nuas (Karatê)", "who": SH, "lv": 4, "light": [12, 12, 15, 27], "heavy": 52, "rate": 1.3, "range": 2.7, "post": 0.85, "mesh": "bare", "text": "Sem arma: a sequência mais rápida que existe."},
	"hatchet": {"name": "Machadinha de Combate", "who": TH, "lv": 1, "light": [20, 20, 24, 38], "heavy": 74, "rate": 1.0, "range": 2.7, "post": 1.35, "mesh": "", "text": "Golpes curtos e ganchos. Quebra a guarda mais rápido que qualquer lâmina."},
	"brawl": {"name": "Mãos Nuas (Briga)", "who": TH, "lv": 3, "light": [16, 17, 20, 34], "heavy": 66, "rate": 1.08, "range": 2.6, "post": 1.25, "mesh": "bare", "text": "Costelas, cotovelos, joelhos e testa. Pesado na guarda."},
	"saqueadora": {"name": "Espada Saqueadora", "who": TH, "lv": 6, "light": [25, 25, 31, 50], "heavy": 108, "rate": 0.74, "range": 3.5, "post": 1.4, "mesh": "saqueadora", "color": Color(0.36, 1.0, 0.6), "text": "Espadão de energia verde. Lento e pesado, alcance longo."},
	"cacadora": {"name": "Katana Caçadora", "who": TH, "lv": 4, "light": [16, 16, 20, 33], "heavy": 56, "rate": 1.08, "range": 3.1, "post": 1.1, "mesh": "cacadora", "color": Color(0.91, 0.72, 0.3), "text": "Uma velha katana de caça, enferrujada sobre o ouro. Morde fundo."},
	"rubra": {"name": "Espada Rubra", "who": MI, "lv": 1, "light": [16, 16, 20, 33], "heavy": 58, "rate": 1.08, "range": 3.1, "post": 1.1, "mesh": "", "text": "Espada média com lâmina de rubi."},
	"maul": {"name": "Marreta", "who": MI, "lv": 4, "light": [26, 26, 31, 51], "heavy": 108, "rate": 0.72, "range": 3.2, "post": 1.5, "mesh": "maul", "color": Color(1.0, 0.6, 0.35), "text": "Marreta de duas mãos. Muito lenta, esmaga a guarda."},
	"sambo": {"name": "Mãos Nuas (Sambo)", "who": MI, "lv": 3, "light": [13, 14, 17, 30], "heavy": 58, "rate": 1.2, "range": 2.65, "post": 1.1, "mesh": "bare", "text": "Sambo e boxe: mãos rápidas, um direto pesado."},
	"retalhadora": {"name": "Retalhadora de Nuvens", "who": MI, "lv": 5, "light": [14, 14, 17, 29], "heavy": 56, "rate": 1.14, "range": 3.45, "post": 0.95, "mesh": "retalhadora", "color": Color(0.5, 0.95, 0.9), "text": "Katana do vento com um dragão na guarda. Alcança mais longe."},
	"starcutter": {"name": "Starcutter", "who": MI, "lv": 8, "light": [13, 13, 16, 28], "heavy": 56, "rate": 1.26, "range": 3.1, "post": 0.85, "mesh": "starcutter", "color": Color(0.29, 0.66, 1.0), "text": "Lâmina de energia azul. A espada mais rápida."},
	"rapier": {"name": "Rapieira", "who": HEROES, "lv": 2, "light": [13, 13, 16, 30], "heavy": 54, "rate": 1.2, "range": 3.5, "post": 0.85, "mesh": "rapier", "text": "Uma mão, estocadas rápidas e longas."},
	"osso": {"name": "Espada de Osso", "who": HEROES, "lv": 7, "light": [19, 19, 24, 38], "heavy": 62, "rate": 1.0, "range": 3.3, "post": 1.2, "mesh": "osso", "color": Color(0.95, 0.9, 0.78), "text": "Uma mandíbula e uma espinha, afiadas por alguém com tempo."},
	"geada": {"name": "Lança de Geada", "who": HEROES, "lv": 9, "forge": {"gelo": 5, "aco": 6, "almas": 400}, "light": [16, 16, 19, 33], "heavy": 58, "rate": 1.18, "range": 3.7, "post": 0.9, "mesh": "geada", "color": Color(0.6, 0.9, 1.0), "text": "Forjada em volta de um coração de gelo. Estocada longa e rápida."},
	"chifre": {"name": "Machado de Chifre", "who": HEROES, "lv": 10, "forge": {"chifre": 5, "aco": 6, "almas": 600}, "light": [21, 21, 26, 42], "heavy": 80, "rate": 1.0, "range": 2.9, "post": 1.55, "mesh": "chifre", "color": Color(1.0, 0.45, 0.2), "text": "Dois chifres de demônio ainda quentes. Nada quebra guarda mais rápido."},
	"noite": {"name": "Noite de Satã", "who": HEROES, "lv": 12, "light": [17, 17, 21, 35], "heavy": 64, "rate": 1.16, "range": 3.3, "post": 1.05, "mesh": "noite", "color": Color(0.7, 0.36, 1.0), "text": "A lâmina negra do samurai no céu roxo."},
}

# acessórios: "tool" é usado com o botão de ferramenta; os outros agem sozinhos
const ACCS := {
	"rifle": {"name": "Rifle de Caça", "who": ["shinkai", "mikhail"], "lv": 2, "tool": true, "cool": 8.0, "clip": "aim", "text": "Segure para mirar por cima do ombro e solte para atirar. Na cabeça, quase em dobro."},
	"hook": {"name": "Corda com Gancho", "who": MI, "lv": 3, "tool": true, "cool": 2.5, "clip": "hookShot", "text": "Puxa você até o inimigo, mesmo no ar: continue o combo lá em cima."},
	"picareta": {"name": "Picareta", "who": MI, "lv": 4, "tool": true, "cool": 1.0, "clip": "toss1", "text": "Arremesso pesado que abala a postura. Fica onde caiu: passe por cima para pegar de volta."},
	"escudo": {"name": "Escudo de Metal", "who": MI, "lv": 2, "text": "Parry mais fácil e 15% menos dano levado."},
	"teia": {"name": "Teia de Aura", "who": TH, "lv": 2, "tool": true, "cool": 3.5, "clip": "call", "text": "Se o inimigo está no ar, puxa-o até você; senão, puxa você até ele."},
	"sal": {"name": "Pedra de Sal", "who": TH, "lv": 3, "tool": true, "cool": 20.0, "clip": "plant", "text": "Um círculo de sal: dentro dele o inimigo fica lento, bate fraco e quebra mais fácil."},
}

const START := {
	"shinkai": {"skills": ["indra", "manto", "passo"], "ult": "thousand", "weapon": "katana", "outfit": "traje", "acc": ["", "", ""]},
	"thomas": {"skills": ["chute", "incons", "esquivaD"], "ult": "doentio", "weapon": "hatchet", "outfit": "traje", "acc": ["", "", ""]},
	"mikhail": {"skills": ["hound", "dandelion", "windblade"], "ult": "wakaze", "weapon": "rubra", "outfit": "traje", "acc": ["", "", ""]},
}

# o que se veste: model é o arquivo em assets/outfits/<herói>_<model>.glb ("" = a roupa do próprio herói)
const OUTFITS := {
	"traje": {"name": "Traje de Caçador", "who": HEROES, "lv": 1, "model": "", "text": "O casaco e as botas dele."},
	"natal": {"name": "Traje de Natal", "who": HEROES, "lv": 1, "model": "xmas", "text": "Vestidos para o Natal: Mikhail de Papai Noel, Thomas de duende, Shinkai de suéter e galhada."},
	"armadura": {"name": "Armadura Gótica", "who": HEROES, "lv": 3, "model": "plate", "text": "Armadura completa à moda alemã, sem o elmo. Muda o visual, não a luta."},
	"vestes": {"name": "Vestes de Caçador", "who": HEROES, "lv": 5, "model": "hunter", "text": "Casaco longo e gasto, capa curta, tricórnio e um pano sobre o rosto."},
	"corpo": {"name": "Corpo Base", "who": HEROES, "lv": 1, "model": "base", "text": "Sem roupa nem armadura, só o calção."},
}

# ---- despertar ----
# as habilidades "slots" tomam o lugar das duas primeiras enquanto a forma dura
const FORMS := {
	"dourada": {"name": "Forma Dourada", "who": "shinkai", "slots": ["caca", "azrael"], "color": Color(1.0, 0.78, 0.2), "text": "Golpes leves acertam duas vezes e uma corrente queima quem chega perto."},
	"prateada": {"name": "Forma Prateada", "who": "mikhail", "slots": ["alice", "tornado"], "color": Color(0.80, 0.82, 1.0), "text": "Esquivas mais longas, passos mais rápidos; quem erra o golpe perde a vez."},
}
const AWAKE := {"time": 18.0, "low": 0.35, "rate": 1.14, "dmg": 1.2}

# ---- forja e relíquias ----
const MATS := {"aco": "Aço antigo", "osso": "Osso de cova", "gelo": "Coração de gelo", "chifre": "Chifre de demônio", "ambar": "Âmbar dourado"}
const MAT_PRICE := {"aco": 60, "osso": 80, "gelo": 150, "chifre": 190, "ambar": 340}
# cada passo vale +8% de dano com a arma
const TEMPER := [{"aco": 3, "almas": 100}, {"aco": 5, "almas": 220}, {"aco": 7, "osso": 3, "almas": 420}, {"aco": 9, "gelo": 2, "ambar": 1, "almas": 700}, {"aco": 12, "chifre": 3, "ambar": 2, "almas": 1100}]
# cada relíquia dá 6% de vida aos três; as com preço se compram, as outras caem de chefes novos
const RELICS := ["Aliança dos Snape", "Pálpebra de latão", "Cotovia congelada", "Auréola rachada", "Lasca dourada", "Brasa violeta", "Moeda do lago parado", "Veludo do Galhudo"]
const WARES := {"Proteção do feiticeiro": 900, "Amuleto da caçada": 650}

const ATTR := {
	"power": {"name": "Força", "text": "Cada golpe acerta 4% mais forte e gasta a guarda mais depressa."},
	"vigor": {"name": "Vigor", "text": "7% a mais de vida."},
	"agility": {"name": "Agilidade", "text": "Golpes e passos mais rápidos."},
	"spirit": {"name": "Espírito", "text": "6% a mais de aura por golpe."},
}

# col, row: lugar na tela da árvore
const TREE := {
	"art3": {"name": "Terceira Arte", "text": "Abre o terceiro espaço de habilidade.", "cost": 2, "col": 0, "row": 0},
	"might": {"name": "Mão Pesada", "text": "Golpes 10% mais fortes.", "cost": 1, "col": 1, "row": 0},
	"breaker": {"name": "Quebra-Guarda", "text": "Golpes gastam a guarda 25% mais depressa.", "cost": 1, "need": ["might"], "col": 1, "row": 1},
	"grit": {"name": "Pele Grossa", "text": "14% a mais de vida.", "cost": 1, "col": 2, "row": 0},
	"stand": {"name": "Última Resistência", "text": "Uma vez por luta, o golpe que o derrubaria o deixa de pé.", "cost": 2, "need": ["grit"], "col": 2, "row": 1},
	"bond": {"name": "Ombro a Ombro", "text": "Controlado pelo computador, bate 40% mais forte e leva um terço a menos.", "cost": 1, "col": 3, "row": 0},
	"entrance": {"name": "Entrada Triunfal", "text": "Assumir o controle dele solta uma onda de choque.", "cost": 1, "need": ["bond"], "col": 3, "row": 1},
	"aerial": {"name": "Dança Aérea", "text": "Combos no ar duas vezes mais longos.", "cost": 1, "col": 4, "row": 0},
	"bounce": {"name": "Quique", "text": "A queda no ar racha o chão e o inimigo quica: o combo continua.", "cost": 2, "need": ["aerial"], "col": 4, "row": 1},
	"flow": {"name": "Fluxo", "text": "Cancelar um golpe em habilidade custa 35% menos aura.", "cost": 1, "col": 5, "row": 0},
	"frenzy": {"name": "Frenesi", "text": "Cada golpe do combo soma 1% de dano, até 30%.", "cost": 2, "need": ["flow"], "col": 5, "row": 1},
	"thunder": {"name": "Trovão em Resposta", "text": "Um parry perfeito derruba um raio no inimigo.", "cost": 2, "need": ["might"], "who": SH, "col": 1, "row": 2},
	"rot": {"name": "O Que Fica", "text": "Golpes pesados deixam uma poça de ácido.", "cost": 2, "need": ["might"], "who": TH, "col": 1, "row": 2},
	"tail": {"name": "Vento de Cauda", "text": "Lançar o inimigo devolve aura e um pouco de vida.", "cost": 2, "need": ["might"], "who": MI, "col": 1, "row": 2},
}

const KINDS := {"skills": SKILLS, "ult": ULTS, "weapon": WEAPONS, "acc": ACCS, "outfit": OUTFITS}

static func item(k: String) -> Dictionary:
	for table: Dictionary in [SKILLS, ULTS, WEAPONS, ACCS, OUTFITS]:
		if table.has(k):
			return table[k]
	return {}

## what this hero may ever hold in a slot of that kind
static func choices(hero: String, kind: String) -> Array:
	var table: Dictionary = KINDS[kind]
	# as das formas não se equipam: a forma as empresta
	return table.keys().filter(func(k): return hero in table[k].who and not table[k].has("form"))

static func nodes(hero: String) -> Array:
	return TREE.keys().filter(func(k): return not TREE[k].has("who") or hero in TREE[k].who)
