extends RefCounted

const ROOT := "res://assets/generated/sounds/"
const BANK := {
	"swish": 6, "whoosh": 6, "blade": 5, "clash": 5, "clang": 4, "guard": 4,
	"punch": 5, "cut": 3, "knock": 6, "thud": 6, "boom": 5, "blast": 2,
	"rock": 6, "glass": 5, "wood": 4, "step": 6, "cloth": 3, "spark": 4,
	"thunder": 2, "fire": 6, "water": 6, "flesh": 4, "roar": 4, "growl": 4,
	"breath": 2, "bell": 2, "gong": 2, "chime": 2, "magic": 4, "unsheathe": 4,
	"swell": 2, "heart": 1, "page": 2, "tap": 3, "volt": 4, "gust": 5, "hiss": 2,
	"bubble": 4, "flame": 2, "wind": 1, "crackle": 1,
}


static func path(group: String, take: int) -> String:
	if take < 0 or take >= int(BANK.get(group, 0)):
		return ""
	return "%s%s_%d.mp3" % [ROOT, group, take]
