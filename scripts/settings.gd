class_name Settings
extends RefCounted
# what the player chose for their machine, kept in user://options.cfg

const PATH := "user://options.cfg"
const NAMES := {"quality": ["Baixa", "Média", "Alta"], "flash": ["Fracos", "Médios", "Fortes"], "screen": ["Janela", "Tela cheia"],
	"sfx": ["Mudo", "25%", "50%", "75%", "100%"], "music": ["Muda", "25%", "50%", "75%", "100%"], "difficulty": ["Fácil", "Normal", "Difícil"]}
const ROWS := [
	["Dificuldade", "difficulty", "Fácil, Normal ou Difícil: a vida dos chefes e o quanto os golpes deles machucam. Vale a partir da próxima luta."],
	["Qualidade", "quality", "Baixa: resolução interna menor, sem brilho nem serrilhado suave. Para PCs modestos."],
	["Clarões", "flash", "A força dos clarões quando um golpe acerta."],
	["Tela", "screen", "Janela ou tela cheia."],
	["Efeitos sonoros", "sfx", "Volume dos golpes e avisos."],
	["Música", "music", "Volume dos temas."],
]

static var values := {"quality": 2, "flash": 1, "screen": 0, "sfx": 3, "music": 2, "difficulty": 1}
## 0 weak to 1 strong
static var flash := 0.5

static func load_file() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) == OK:
		for k: String in values:
			values[k] = clampi(int(c.get_value("options", k, values[k])), 0, NAMES[k].size() - 1)

static func save_file() -> void:
	var c := ConfigFile.new()
	for k: String in values:
		c.set_value("options", k, values[k])
	c.save(PATH)

static func label(k: String) -> String:
	return NAMES[k][values[k]]

static func cycle(k: String) -> void:
	values[k] = (values[k] + 1) % NAMES[k].size()
	save_file()
	apply((Engine.get_main_loop() as SceneTree).root)

static func pick(low: Variant, mid: Variant, high: Variant) -> Variant:
	return [low, mid, high][values.quality]

static func apply(view: Viewport) -> void:
	flash = values.flash / 2.0
	Snd.sfx_volume = values.sfx / 4.0
	Snd.music_volume = values.music / 4.0 * 1.1
	view.scaling_3d_scale = pick(0.67, 0.85, 1.0)
	view.msaa_3d = pick(Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X)
	RenderingServer.directional_shadow_atlas_set_size(pick(1024, 2048, 4096), true)
	if DisplayServer.get_name() != "headless":
		var full: bool = values.screen == 1
		var now := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if full != now:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if full else DisplayServer.WINDOW_MODE_WINDOWED)
