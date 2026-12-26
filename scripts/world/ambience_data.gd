extends RefCounted

# Dados de vatBattles 0d488df: tools/extract_world_data.mjs.
const FLOAT = {
	"pollen": {"c":[1.15,1,0.55],"fall":0.06,"size":0.022,"blink":0,"k":0.45},
	"petal": {"c":[1.15,0.8,0.86],"fall":0.35,"size":0.05,"blink":0,"k":0.45},
	"bloom": {"c":[1.22,0.84,0.92],"fall":0.42,"size":0.062,"blink":0,"k":1},
	"fly": {"c":[1.3,2.1,0.55],"fall":0,"size":0.035,"blink":1,"k":0.45},
	"wisp": {"c":[0.55,1.5,1.6],"fall":-0.08,"size":0.05,"blink":1,"k":0.28},
	"spore": {"c":[0.85,1.1,0.62],"fall":-0.1,"size":0.034,"blink":0,"k":0.6},
	"ember": {"c":[2.4,0.75,0.2],"fall":-0.55,"size":0.035,"blink":0,"k":0.5},
	"leaf": {"c":[0.95,0.52,0.16],"fall":0.7,"size":0.075,"blink":0,"k":0.4},
	"blade": {"c":[0.55,0.72,0.26],"fall":0.6,"size":0.06,"blink":0,"k":0.5},
	"sand": {"c":[0.95,0.62,0.38],"fall":0.05,"size":0.026,"blink":0,"k":0.8},
	"salt": {"c":[1.1,1.08,1.12],"fall":0.04,"size":0.02,"blink":1,"k":0.7},
	"frost": {"c":[1.15,1.3,1.6],"fall":0.12,"size":0.02,"blink":1,"k":0.5},
	"spray": {"c":[0.9,1,1.08],"fall":-0.05,"size":0.022,"blink":0,"k":0.5},
	"ash": {"c":[0.42,0.4,0.4],"fall":0.25,"size":0.04,"blink":0,"k":0.5},
}
const CLIMES = {
	"terracos": {"far":1.1,"sat":1.05,"line":0.95,"mist":[0.5,0,0.1,0.2],"hue":[[1.1,0.96,0.84],[1,1,1],[1.14,0.92,0.72],[1,1,1]],"air":["pollen","pollen","petal","fly"],"cover":0,"sky":["fair","fair","fair","rain"]},
	"falesias": {"far":1.25,"sat":0.92,"line":1,"mist":[0.6,0.1,0.15,0.4],"hue":[[0.98,1,1.06],[0.94,1.02,1.06],[1.1,0.86,0.86],[0.9,0.98,1.1]],"air":["spray","spray","spray","spray"],"cover":0.1,"sky":["fair","fair","rain","storm","fog"]},
	"serra": {"far":1.3,"sat":0.82,"line":1.1,"mist":[0.4,0.05,0.2,0.35],"hue":[[1.08,0.94,1],[0.95,1,1.08],[1.16,0.84,0.94],[0.84,0.98,1.22]],"air":["frost","frost","frost","frost"],"cover":0.1,"sky":["fair","fair","blizzard","fog"]},
	"gargantas": {"far":1.15,"sat":0.76,"line":1.05,"mist":[0.15,0,0.05,0.1],"hue":[[1.18,0.86,0.74],[1.06,0.98,0.88],[1.24,0.8,0.64],[1.02,0.92,1.04]],"air":["sand","sand","ember","sand"],"cover":-0.15,"sky":["fair","fair","fair","fair","storm"]},
	"lagos": {"far":1.05,"sat":0.98,"line":0.95,"mist":[1,0.1,0.35,0.7],"hue":[[1.02,0.98,1],[0.95,1.03,1.04],[1.08,0.9,0.82],[0.84,1.02,1.12]],"air":["pollen","pollen","fly","fly"],"cover":0,"sky":["fair","fair","fog","rain"]},
	"vapor": {"far":0.7,"sat":0.84,"line":1.05,"mist":[1,0.55,0.7,0.9],"hue":[[1,0.96,1.04],[1,1,1],[1.16,0.8,0.82],[1.04,0.92,1.12]],"air":["frost","spray","ember","ember"],"cover":0.15,"sky":["fair","fog","blizzard"]},
	"brejo": {"far":0.5,"sat":0.74,"line":1.15,"mist":[1,0.55,0.8,1],"hue":[[0.92,0.98,0.8],[0.9,0.96,0.8],[1.02,0.88,0.56],[0.76,1.04,0.8]],"air":["spore","spore","fly","wisp"],"cover":0.3,"sky":["fog","fog","rain","fair","storm"]},
	"aguas": {"far":1,"sat":1.06,"line":0.95,"mist":[0.8,0.1,0.25,0.5],"hue":[[1.04,1,0.88],[0.98,1.04,0.94],[1.16,0.9,0.66],[0.88,1,1.06]],"air":["leaf","leaf","leaf","fly"],"cover":0,"sky":["fair","fair","rain"]},
	"barro": {"far":0.85,"sat":0.74,"line":1.1,"mist":[0.1,0.1,0.2,0.05],"hue":[[1.16,0.9,0.78],[1.12,0.98,0.8],[1.22,0.82,0.62],[1.04,0.94,0.98]],"air":["sand","sand","ember","ash"],"cover":-0.2,"sky":["fair","fair","fair","storm"]},
	"gigantes": {"far":0.65,"sat":1,"line":1.05,"mist":[0.9,0.35,0.5,0.8],"hue":[[0.96,1.06,0.84],[0.9,1.08,0.82],[1.08,0.98,0.62],[0.72,1.08,0.98]],"air":["spore","spore","spore","wisp"],"cover":0.1,"sky":["fair","fair","fog","rain"]},
	"prados": {"far":1.3,"sat":1.08,"line":0.92,"mist":[0.45,0,0.1,0.2],"hue":[[1.1,0.96,0.88],[1,1,1],[1.18,0.9,0.66],[1,1,1]],"air":["pollen","petal","pollen","fly"],"cover":0,"sky":["fair","fair","fair","rain"]},
	"sinos": {"far":0.9,"sat":0.8,"line":1.1,"mist":[0.8,0.2,0.5,0.7],"hue":[[1.06,0.92,1.04],[1,0.96,1.02],[1.2,0.78,0.86],[0.96,0.88,1.2]],"air":["petal","ash","petal","wisp"],"cover":0.15,"sky":["fair","fog","fair","storm"]},
	"bambuzal": {"far":0.7,"sat":1,"line":1,"mist":[0.9,0.25,0.45,0.7],"hue":[[1,1.05,0.82],[0.94,1.08,0.82],[1.12,1,0.58],[0.78,1.08,0.96]],"air":["blade","blade","blade","fly"],"cover":0.05,"sky":["fair","fair","fog","rain"]},
	"cerejeiras": {"far":1,"sat":0.88,"line":0.95,"mist":[0.7,0.1,0.3,0.4],"hue":[[1.14,0.88,0.96],[1.05,0.98,1.02],[1.22,0.8,0.84],[1.02,0.88,1.16]],"air":["bloom","bloom","bloom","bloom"],"cover":0,"sky":["fair","fair","fair","fog","rain"]},
	"petrea": {"far":0.8,"sat":0.56,"line":1.25,"mist":[0.7,0.3,0.5,0.75],"hue":[[1,0.98,0.98],[0.98,0.98,0.96],[1.12,0.92,0.8],[0.92,0.96,1.04]],"air":["ash","ash","ash","wisp"],"cover":0.25,"sky":["fair","fog","fair","storm"]},
	"salar": {"far":1.5,"sat":0.62,"line":0.9,"mist":[0.35,0,0.05,0.3],"hue":[[1.16,0.92,1],[1.05,1.03,1.04],[1.26,0.76,0.92],[0.94,0.92,1.22]],"air":["salt","salt","salt","salt"],"cover":-0.3,"sky":["fair","fair","fair","fair","fog"]},
	"mangue": {"far":0.7,"sat":0.88,"line":1.05,"mist":[1,0.35,0.5,0.85],"hue":[[1.02,0.98,0.84],[0.94,1.02,0.9],[1.2,0.84,0.58],[0.78,1.04,0.98]],"air":["spray","pollen","fly","fly"],"cover":0.15,"sky":["fair","rain","rain","fog","fair"]},
	"fiordes": {"far":1.1,"sat":0.72,"line":1.15,"mist":[0.6,0.2,0.35,0.3],"hue":[[1.06,0.94,1.04],[0.94,0.99,1.08],[1.14,0.84,1],[0.7,1.08,1.12]],"air":["frost","spray","frost","frost"],"cover":0.2,"sky":["fair","fair","fog","blizzard"]},
}
const HOURS = [
	[0.88,0.91,[1.03,0.985,0.98],0.75,1],
	[0.92,0.92,[1,1,1],0.6,1],
	[0.84,0.88,[1.04,0.985,0.94],0.8,1.02],
	[0.72,0.84,[0.9,0.96,1.09],0.7,1.15],
]
const OTHER = {
	"far": 1,
	"sat": 0.96,
	"line": 1,
	"mist": [0.3,0.05,0.1,0.25],
	"hue": [[1,1,1],[1,1,1],[1,1,1],[1,1,1]],
	"air": ["pollen","petal","pollen","fly"],
	"cover": 0,
	"sky": ["fair","fair","rain","fog","storm"],
}
const WHO = {
	"terracos": [["sheep","sheep","hare","sparrow","crow","swallow"],["fox","bat","owl"]],
	"falesias": [["gull","gull","goat","hare"],["bat","gull","fox"]],
	"serra": [["white","wfox","crow"],["wfox","owl"]],
	"gargantas": [["goat","vulture","vulture","hare"],["bat","fox"]],
	"lagos": [["duck","duck","crane","deer","swallow"],["duck","bat","owl"]],
	"vapor": [["white","deer","crow"],["wfox","bat"]],
	"brejo": [["crow","crow","boar","duck"],["bat","bat","boar"]],
	"aguas": [["duck","deer","stag","sparrow","crane"],["fox","owl","duck"]],
	"barro": [["vulture","goat","crow","cow"],["bat","fox"]],
	"gigantes": [["stag","deer","boar","sparrow"],["owl","fox","bat"]],
	"prados": [["cow","cow","sheep","hare","swallow","sparrow"],["fox","hare","bat"]],
	"sinos": [["deer","crow","goat"],["owl","bat","fox"]],
	"bambuzal": [["deer","sparrow","boar","fox"],["owl","fox"]],
	"cerejeiras": [["deer","deer","sparrow","swallow","hare"],["fox","owl"]],
	"petrea": [["crow","goat"],["bat","owl"]],
	"salar": [["crane","vulture","crane"],["fox","bat"]],
	"mangue": [["crab","crab","duck","crane","gull"],["crab","bat"]],
	"fiordes": [["gull","white","wfox","gull"],["wfox","owl"]],
}
const OLD = [
	["deer","hare","crow","sparrow","stag"],
	["fox","bat","owl","crow"],
]
const FAR_ = [
	["crow","hare","swallow","goat"],
	["bat","fox"],
]
