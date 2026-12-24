class_name ArenaThemes
extends RefCounted
# the look of each of the 50 places: its sky, floor, air, living things and how the ground answers a blow

enum { SLABS, SNOW, EARTH, PLANKS, METAL, FLOOD, BURNING, MARBLE, ICE, FLESH, SEAL, SAND, COBBLE }
enum { NONE, MOUNTAINS, CITY, FOREST, RUINS, CLOUDSEA }

## what every place starts from
const BASE := {
	"sky": [Color(0.012, 0.010, 0.050), Color(0.10, 0.045, 0.19), Color(0.42, 0.10, 0.20)],
	"moon": Color(1.0, 0.84, 0.72), "moon_size": 1.0, "stars": 1.0, "clouds": 1.0, "wind": 1.0, "horizon": NONE,
	"aurora": 0.0, "comet": 0.0, "meteors": 0.0, "cavern": 0.0,
	"ambient": Color(0.30, 0.28, 0.55), "light": Color(0.66, 0.70, 1.0), "energy": 1.2, "back": Color(1.0, 0.62, 0.55),
	"accent": Color(0.40, 0.60, 1.0), "ground": SLABS, "tone": 1.0, "wet": 0.25, "moss": 0.0, "sway": 0.0,
	"fog": Color(0.45, 0.38, 0.75), "fog_density": 0.009,
	"weather": ["motes"], "life": [], "react": "dust",
}

## skies shared by places of the same hour
const MOOD := {
	"night": {},
	"snow": {"sky": [Color(0.015, 0.035, 0.085), Color(0.09, 0.17, 0.32), Color(0.38, 0.52, 0.72)], "moon": Color(0.82, 0.92, 1.0), "ambient": Color(0.36, 0.46, 0.70), "light": Color(0.72, 0.82, 1.0),
		"energy": 1.1, "back": Color(0.55, 0.75, 1.0), "accent": Color(0.55, 0.85, 1.0), "ground": SNOW, "tone": 0.82, "wet": 0.0, "fog": Color(0.60, 0.72, 0.95), "react": "snow"},
	"fire": {"sky": [Color(0.03, 0.004, 0.012), Color(0.20, 0.025, 0.025), Color(0.72, 0.22, 0.04)], "moon": Color(1.0, 0.42, 0.22), "stars": 0.2, "ambient": Color(0.52, 0.28, 0.28), "light": Color(1.0, 0.62, 0.45),
		"energy": 1.0, "back": Color(0.55, 0.40, 1.0), "accent": Color(1.0, 0.36, 0.05), "tone": 0.75, "wet": 0.0, "fog": Color(0.80, 0.35, 0.22), "weather": ["embers", "ash"], "react": "ember"},
	"wood": {"sky": [Color(0.004, 0.012, 0.022), Color(0.022, 0.07, 0.085), Color(0.11, 0.23, 0.19)], "moon": Color(0.82, 1.0, 0.86), "ambient": Color(0.24, 0.40, 0.44), "light": Color(0.66, 0.85, 1.0),
		"back": Color(0.45, 1.0, 0.65), "accent": Color(0.45, 1.0, 0.45), "ground": EARTH, "moss": 0.45, "horizon": FOREST, "fog": Color(0.30, 0.62, 0.55), "fog_density": 0.012, "react": "leaf"},
	"dusk": {"sky": [Color(0.035, 0.03, 0.11), Color(0.27, 0.11, 0.24), Color(0.92, 0.47, 0.21)], "moon": Color(1.0, 0.74, 0.40), "moon_size": 2.2, "stars": 0.35, "ambient": Color(0.54, 0.40, 0.52),
		"light": Color(1.0, 0.76, 0.56), "energy": 1.35, "back": Color(0.45, 0.50, 1.0), "accent": Color(1.0, 0.68, 0.30), "fog": Color(0.90, 0.55, 0.45), "fog_density": 0.007},
	"cave": {"sky": [Color(0.008, 0.007, 0.016), Color(0.05, 0.04, 0.08), Color(0.12, 0.07, 0.10)], "cavern": 1.0, "moon_size": 0.0, "stars": 0.0, "clouds": 0.0, "ambient": Color(0.34, 0.30, 0.48),
		"light": Color(0.62, 0.66, 0.95), "energy": 0.8, "back": Color(1.0, 0.55, 0.30), "accent": Color(1.0, 0.55, 0.20), "wet": 0.6, "moss": 0.3, "weather": ["motes", "drips"]},
	"room": {"sky": [Color(0.006, 0.004, 0.012), Color(0.035, 0.018, 0.035), Color(0.09, 0.04, 0.05)], "moon_size": 0.0, "stars": 0.0, "clouds": 0.0, "cavern": 1.0, "ambient": Color(0.50, 0.36, 0.40),
		"light": Color(1.0, 0.80, 0.62), "energy": 0.85, "back": Color(0.50, 0.48, 1.0), "accent": Color(1.0, 0.70, 0.32), "ground": PLANKS, "wet": 0.0, "fog_density": 0.007, "fog": Color(0.75, 0.55, 0.45)},
}

const PLACES := {
	"courtyard": ["night", {"accent": Color(1.0, 0.45, 0.20), "weather": [], "life": ["bats"]}],
	"snow": ["snow", {"horizon": MOUNTAINS, "weather": ["snow", "petals"], "life": ["crows"], "aurora": 0.35}],
	"warcamp": ["snow", {"horizon": MOUNTAINS, "weather": ["snow", "embers"], "life": ["crows"], "accent": Color(1.0, 0.55, 0.18)}],
	"bridge": ["snow", {"horizon": CITY, "weather": ["snow"], "life": ["searchlights"]}],
	"heights": ["snow", {"horizon": CLOUDSEA, "weather": ["blizzard"], "wind": 6.0, "life": ["storm"]}],
	"dakota": ["snow", {"sky": [Color(0.05, 0.05, 0.14), Color(0.24, 0.20, 0.36), Color(0.85, 0.55, 0.45)], "horizon": MOUNTAINS, "weather": ["snow"], "life": ["birds"], "moon": Color(1.0, 0.82, 0.62)}],
	"icemine": ["cave", {"ground": ICE, "accent": Color(0.35, 0.85, 1.0), "ambient": Color(0.30, 0.46, 0.66), "back": Color(0.40, 0.80, 1.0), "weather": ["glitter", "drips"], "moss": 0.0, "react": "shard", "wet": 0.0}],
	"keep": ["night", {"horizon": RUINS, "ground": SNOW, "tone": 0.8, "aurora": 1.0, "weather": ["snow", "embers"], "life": ["bats", "rocks"], "react": "snow", "accent": Color(0.55, 0.65, 1.0)}],

	"blaze": ["fire", {"ground": BURNING, "weather": ["embers", "ash", "smoke"], "life": ["flames"]}],
	"den": ["cave", {"sky": [Color(0.02, 0.004, 0.008), Color(0.10, 0.02, 0.025), Color(0.30, 0.07, 0.04)], "accent": Color(1.0, 0.30, 0.06), "ground": BURNING, "weather": ["embers", "drips"], "react": "ember"}],
	"abyss": ["night", {"sky": [Color(0.004, 0.002, 0.02), Color(0.07, 0.015, 0.16), Color(0.36, 0.06, 0.34)], "ground": SEAL, "accent": Color(0.70, 0.35, 1.0), "moon_size": 2.6, "moon": Color(0.85, 0.65, 1.0),
		"stars": 2.0, "comet": 0.6, "weather": ["stars", "ash"], "life": ["rocks", "bats"], "horizon": CLOUDSEA, "react": "spark"}],
	"redcoliseum": ["fire", {"sky": [Color(0.09, 0.004, 0.02), Color(0.40, 0.03, 0.05), Color(0.85, 0.20, 0.10)], "moon": Color(1.0, 0.25, 0.15), "moon_size": 4.0, "horizon": MOUNTAINS, "ground": SAND, "tone": 0.45, "weather": ["ash", "sand"], "life": ["crows", "flashes"], "react": "dust"}],
	"throne": ["dusk", {"ground": MARBLE, "accent": Color(1.0, 0.72, 0.28), "weather": ["glitter", "petals"], "life": ["rays"], "horizon": MOUNTAINS, "wet": 0.0}],
	"hexspire": ["fire", {"sky": [Color(0.01, 0.0, 0.03), Color(0.12, 0.01, 0.17), Color(0.20, 0.45, 0.20)], "moon": Color(0.55, 1.0, 0.60), "moon_size": 1.8, "accent": Color(0.55, 0.25, 1.0), "ground": SEAL,
		"horizon": CLOUDSEA, "weather": ["ash", "stars"], "life": ["storm", "bats", "rocks"], "wind": 4.0, "react": "spark", "ambient": Color(0.40, 0.30, 0.60), "fog": Color(0.50, 0.30, 0.70)}],
	"parlor": ["room", {"weather": ["motes"], "life": ["rays"], "accent": Color(1.0, 0.55, 0.25)}],

	"bloodwood": ["wood", {"sky": [Color(0.015, 0.002, 0.012), Color(0.12, 0.012, 0.045), Color(0.48, 0.06, 0.09)], "moon": Color(1.0, 0.42, 0.40), "moon_size": 2.4, "accent": Color(1.0, 0.16, 0.30),
		"ambient": Color(0.46, 0.24, 0.36), "back": Color(1.0, 0.30, 0.40), "fog": Color(0.70, 0.20, 0.32), "sway": 0.10, "weather": ["blood", "fog"], "life": ["eyes", "bats"], "react": "flesh"}],
	"blackwood": ["wood", {"weather": ["leaves", "fireflies", "fog"], "life": ["eyes", "crows"], "accent": Color(0.55, 0.90, 0.80), "sway": 0.08}],
	"woods": ["wood", {"weather": ["leaves", "fireflies"], "life": ["eyes", "bats", "rays"], "sway": 0.08}],
	"swamp": ["wood", {"ground": FLOOD, "weather": ["fireflies", "bubbles", "fog"], "life": ["butterflies", "eyes"], "react": "water", "wet": 0.8}],
	"hudson": ["wood", {"ground": EARTH, "wet": 0.75, "weather": ["fireflies", "fog"], "life": ["birds"], "react": "water"}],
	"mine": ["cave", {"ground": EARTH, "weather": ["motes", "drips"], "life": ["bats", "rays"], "moss": 0.15}],
	"cliffs": ["wood", {"sky": [Color(0.05, 0.09, 0.22), Color(0.28, 0.30, 0.46), Color(0.95, 0.62, 0.40)], "moon": Color(1.0, 0.85, 0.60), "moon_size": 2.0, "stars": 0.2, "light": Color(1.0, 0.82, 0.62), "energy": 1.35,
		"ambient": Color(0.48, 0.46, 0.55), "accent": Color(1.0, 0.75, 0.40), "horizon": MOUNTAINS, "fog": Color(0.80, 0.65, 0.55), "fog_density": 0.007, "weather": ["sand", "leaves"], "life": ["birds"], "wind": 2.5, "react": "dust"}],

	"colosseum": ["dusk", {"ground": SAND, "weather": ["sand", "motes"], "life": ["birds", "flashes"], "horizon": RUINS, "wet": 0.0}],
	"city": ["dusk", {"sky": [Color(0.03, 0.025, 0.05), Color(0.17, 0.09, 0.13), Color(0.60, 0.26, 0.17)], "ground": COBBLE, "horizon": CITY, "weather": ["ash", "paper"], "life": ["crows", "searchlights"], "wet": 0.5, "clouds": 1.3}],
	"kai": ["dusk", {"ground": COBBLE, "horizon": CITY, "weather": ["petals"], "life": ["birds", "lanterns"], "accent": Color(1.0, 0.50, 0.55)}],
	"roofs": ["night", {"horizon": CITY, "ground": COBBLE, "meteors": 1.0, "weather": ["motes", "leaves"], "life": ["bats", "lanterns"], "moon_size": 2.8, "wet": 0.45}],
	"village": ["dusk", {"sky": [Color(0.08, 0.12, 0.30), Color(0.42, 0.32, 0.55), Color(1.0, 0.68, 0.45)], "ground": EARTH, "moss": 0.5, "tone": 0.65, "horizon": MOUNTAINS, "weather": ["petals", "motes"], "life": ["butterflies", "birds"], "react": "leaf"}],
	"camp": ["dusk", {"sky": [Color(0.012, 0.016, 0.06), Color(0.10, 0.07, 0.18), Color(0.55, 0.22, 0.14)], "ground": EARTH, "moss": 0.35, "moon_size": 0.8, "stars": 1.4, "horizon": FOREST, "weather": ["embers", "fireflies"], "life": ["bats"]}],
	"gate": ["dusk", {"sky": [Color(0.04, 0.08, 0.20), Color(0.22, 0.26, 0.48), Color(0.90, 0.60, 0.52)], "horizon": CLOUDSEA, "wind": 7.0, "weather": ["wind", "leaves"], "life": ["birds", "rocks"], "accent": Color(0.55, 0.85, 1.0)}],
	"pass": ["dusk", {"horizon": MOUNTAINS, "weather": ["leaves", "motes"], "life": ["crows"], "accent": Color(1.0, 0.45, 0.20)}],
	"stadium": ["night", {"sky": [Color(0.008, 0.006, 0.04), Color(0.07, 0.05, 0.20), Color(0.70, 0.36, 0.10)], "ground": SAND, "horizon": CITY, "comet": 0.4, "accent": Color(1.0, 0.75, 0.25), "weather": ["confetti", "motes"], "life": ["searchlights", "flashes"], "wet": 0.0}],
	"akademia": ["dusk", {"sky": [Color(0.05, 0.09, 0.26), Color(0.30, 0.28, 0.55), Color(1.0, 0.64, 0.50)], "ground": COBBLE, "horizon": MOUNTAINS, "weather": ["petals"], "life": ["birds", "butterflies"], "accent": Color(1.0, 0.62, 0.70), "wet": 0.0}],

	"oubliette": ["cave", {"weather": ["motes", "drips"], "life": ["rays"], "accent": Color(0.55, 0.75, 1.0), "wet": 0.8, "react": "water"}],
	"dungeon": ["cave", {"weather": ["motes", "drips"], "life": ["bats", "flames"], "moss": 0.4}],
	"dome": ["room", {"sky": [Color(0.008, 0.012, 0.06), Color(0.05, 0.08, 0.24), Color(0.18, 0.22, 0.48)], "cavern": 0.0, "stars": 1.6, "moon_size": 2.2, "moon": Color(0.85, 0.90, 1.0), "ground": MARBLE,
		"ambient": Color(0.34, 0.40, 0.66), "light": Color(0.70, 0.80, 1.0), "energy": 1.1, "accent": Color(0.50, 0.70, 1.0), "weather": ["glitter"], "life": ["rays"], "react": "shard"}],
	"crypt": ["cave", {"accent": Color(0.40, 1.0, 0.65), "weather": ["spirits", "fog"], "life": ["bats", "eyes"], "moss": 0.45, "back": Color(0.40, 1.0, 0.70)}],
	"gallery": ["night", {"ground": MARBLE, "horizon": CLOUDSEA, "weather": ["paper", "ash", "wind"], "life": ["rocks"], "accent": Color(1.0, 0.70, 0.35), "wet": 0.0, "wind": 3.0}],
	"bunker": ["room", {"ground": METAL, "accent": Color(1.0, 0.62, 0.15), "ambient": Color(0.38, 0.42, 0.50), "light": Color(0.80, 0.90, 1.0), "weather": ["motes", "smoke"], "life": ["sparks"], "react": "spark", "wet": 0.35}],
	"babel": ["dusk", {"sky": [Color(0.05, 0.03, 0.07), Color(0.28, 0.16, 0.16), Color(1.0, 0.66, 0.24)], "horizon": CLOUDSEA, "weather": ["sand", "wind"], "life": ["storm", "birds"], "wind": 6.0, "clouds": 1.3}],
	"spire": ["night", {"ground": SEAL, "horizon": CLOUDSEA, "aurora": 0.8, "meteors": 1.0, "stars": 2.0, "weather": ["stars"], "life": ["rocks"], "accent": Color(0.40, 0.75, 1.0), "react": "spark"}],
	"hall": ["room", {"ground": MARBLE, "ambient": Color(0.38, 0.34, 0.62), "accent": Color(0.65, 0.50, 1.0), "weather": ["motes", "glitter"], "life": ["rays"]}],
	"descent": ["night", {"ground": SLABS, "stars": 1.8, "weather": ["ash", "stars"], "life": ["rocks", "bats"], "horizon": CLOUDSEA, "accent": Color(0.55, 0.45, 1.0)}],
	"summit": ["fire", {"ground": BURNING, "tone": 0.5, "horizon": MOUNTAINS, "weather": ["ash", "embers"], "life": ["storm", "meteors", "rocks"], "wind": 4.0}],
	"styx": ["cave", {"sky": [Color(0.003, 0.012, 0.018), Color(0.015, 0.07, 0.09), Color(0.05, 0.26, 0.24)], "accent": Color(0.20, 1.0, 0.75), "ground": FLOOD, "ambient": Color(0.24, 0.44, 0.50), "back": Color(0.25, 1.0, 0.75),
		"weather": ["spirits", "fog", "drips"], "life": ["bats"], "react": "water", "fog": Color(0.25, 0.70, 0.62)}],
	"starfall": ["night", {"sky": [Color(0.015, 0.012, 0.06), Color(0.17, 0.07, 0.20), Color(0.80, 0.34, 0.12)], "ground": COBBLE, "horizon": CITY, "comet": 1.0, "meteors": 1.0, "accent": Color(1.0, 0.62, 0.22),
		"weather": ["embers", "stars"], "life": ["meteors"], "wet": 0.55}],
	"belfry": ["night", {"ground": PLANKS, "horizon": CITY, "moon_size": 3.0, "weather": ["motes"], "life": ["bats", "rays"], "accent": Color(1.0, 0.72, 0.40), "wet": 0.0}],
	"within": ["fire", {"sky": [Color(0.05, 0.0, 0.03), Color(0.22, 0.01, 0.07), Color(0.50, 0.04, 0.12)], "cavern": 1.0, "moon_size": 0.0, "stars": 0.0, "clouds": 0.0, "ground": FLESH, "accent": Color(1.0, 0.14, 0.36),
		"ambient": Color(0.55, 0.22, 0.42), "weather": ["spores", "drips"], "life": [], "react": "flesh", "wet": 0.7, "tone": 0.6, "fog": Color(0.80, 0.20, 0.40), "fog_density": 0.013}],
	"prison": ["cave", {"ground": SAND, "weather": ["motes", "sand", "drips"], "life": ["rays", "bats"], "accent": Color(1.0, 0.68, 0.30), "wet": 0.0}],
	"harbour": ["night", {"sky": [Color(0.012, 0.016, 0.03), Color(0.055, 0.08, 0.13), Color(0.22, 0.28, 0.36)], "ground": COBBLE, "horizon": CITY, "stars": 0.0, "clouds": 1.6, "wind": 5.0, "moon_size": 0.6, "wet": 0.95,
		"weather": ["rain", "splash"], "life": ["storm", "gulls"], "react": "water", "ambient": Color(0.34, 0.42, 0.55), "fog": Color(0.45, 0.55, 0.72)}],
	"study": ["room", {"weather": ["motes", "paper"], "life": ["rays"]}],
}

static func of(place: String) -> Dictionary:
	var entry: Array = PLACES.get(place, ["night", {}])
	var t: Dictionary = BASE.duplicate()
	t.merge(MOOD[entry[0]], true)
	t.merge(entry[1], true)
	return t
