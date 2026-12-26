extends RefCounted

# tools/extract_world_gameplay.mjs
const GROUPS = [
	{
		"id": "st1",
		"zone": "land",
		"at": {
			"x": -30,
			"y": 0,
			"z": 268
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 0.7
	},
	{
		"id": "st2",
		"zone": "land",
		"at": {
			"x": 62,
			"y": 0,
			"z": 262
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 0.8
	},
	{
		"id": "fa1",
		"zone": "land",
		"at": {
			"x": -214,
			"y": 0,
			"z": 196
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "fa2",
		"zone": "land",
		"at": {
			"x": -256,
			"y": 0,
			"z": 216
		},
		"kinds": [
			"w_wraith",
			"w_hollow",
			"w_wraith"
		]
	},
	{
		"id": "fa3",
		"zone": "land",
		"at": {
			"x": -266,
			"y": 0,
			"z": 144
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow"
		]
	},
	{
		"id": "fa4",
		"zone": "land",
		"at": {
			"x": -238,
			"y": 0,
			"z": 148
		},
		"kinds": [
			"w_hollow",
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "fa5",
		"zone": "land",
		"at": {
			"x": -228,
			"y": 0,
			"z": 216
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 0.9
	},
	{
		"id": "fa6",
		"zone": "land",
		"at": {
			"x": -310,
			"y": 0,
			"z": 224
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		],
		"night": 1
	},
	{
		"id": "ca1",
		"zone": "land",
		"at": {
			"x": -330,
			"y": 0,
			"z": -126
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "ca2",
		"zone": "land",
		"at": {
			"x": -344,
			"y": 0,
			"z": -172
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.2
	},
	{
		"id": "ca3",
		"zone": "land",
		"at": {
			"x": -310,
			"y": 0,
			"z": -182
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.2
	},
	{
		"id": "ca4",
		"zone": "land",
		"at": {
			"x": -328,
			"y": 0,
			"z": -215
		},
		"kinds": [
			"w_hollow",
			"w_wraith",
			"w_wraith",
			"w_hollow"
		],
		"mul": 1.25
	},
	{
		"id": "sn1",
		"zone": "land",
		"at": {
			"x": 238,
			"y": 0,
			"z": 128
		},
		"kinds": [
			"w_rime",
			"w_rime"
		]
	},
	{
		"id": "sn2",
		"zone": "land",
		"at": {
			"x": 276,
			"y": 0,
			"z": 124
		},
		"kinds": [
			"w_rime",
			"w_frozen",
			"w_rime"
		]
	},
	{
		"id": "sn3",
		"zone": "land",
		"at": {
			"x": 324,
			"y": 0,
			"z": 136
		},
		"kinds": [
			"w_rime",
			"w_rime",
			"w_frozen"
		]
	},
	{
		"id": "sn4",
		"zone": "land",
		"at": {
			"x": 330,
			"y": 0,
			"z": 88
		},
		"kinds": [
			"w_frozen",
			"w_frozen"
		]
	},
	{
		"id": "sn5",
		"zone": "land",
		"at": {
			"x": 290,
			"y": 0,
			"z": 72
		},
		"kinds": [
			"w_rime",
			"w_rime",
			"w_rime",
			"w_frozen"
		]
	},
	{
		"id": "ci1",
		"zone": "land",
		"at": {
			"x": 250,
			"y": 0,
			"z": -178
		},
		"kinds": [
			"w_fiend",
			"w_fiend"
		],
		"mul": 1.1,
		"when": "open"
	},
	{
		"id": "ci2",
		"zone": "land",
		"at": {
			"x": 224,
			"y": 0,
			"z": -204
		},
		"kinds": [
			"w_fiend",
			"w_fiend",
			"w_hollow"
		],
		"mul": 1.15,
		"when": "open"
	},
	{
		"id": "ci3",
		"zone": "land",
		"at": {
			"x": 278,
			"y": 0,
			"z": -210
		},
		"kinds": [
			"w_fiend",
			"w_fiend",
			"w_fiend"
		],
		"mul": 1.15,
		"when": "open"
	},
	{
		"id": "ci4",
		"zone": "land",
		"at": {
			"x": 236,
			"y": 0,
			"z": -236
		},
		"kinds": [
			"w_fiend",
			"w_butcher",
			"w_fiend"
		],
		"mul": 1.1,
		"when": "open"
	},
	{
		"id": "ci5",
		"zone": "land",
		"at": {
			"x": 274,
			"y": 0,
			"z": -260
		},
		"kinds": [
			"w_fiend",
			"w_fiend",
			"w_fiend",
			"w_hollow"
		],
		"mul": 1.2,
		"when": "open"
	},
	{
		"id": "ci6",
		"zone": "land",
		"at": {
			"x": 216,
			"y": 0,
			"z": -266
		},
		"kinds": [
			"w_butcher",
			"w_fiend"
		],
		"mul": 1.2,
		"when": "open"
	},
	{
		"id": "ri1",
		"zone": "land",
		"at": {
			"x": 70,
			"y": 0,
			"z": -20
		},
		"kinds": [
			"w_wraith",
			"w_hollow"
		]
	},
	{
		"id": "ri2",
		"zone": "land",
		"at": {
			"x": -118,
			"y": 0,
			"z": -84
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.1
	},
	{
		"id": "ri3",
		"zone": "land",
		"at": {
			"x": 122,
			"y": 0,
			"z": -160
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "wo1",
		"zone": "land",
		"at": {
			"x": -96,
			"y": 0,
			"z": 224
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "wo2",
		"zone": "land",
		"at": {
			"x": -150,
			"y": 0,
			"z": 120
		},
		"kinds": [
			"w_wraith",
			"w_hollow"
		]
	},
	{
		"id": "wo3",
		"zone": "land",
		"at": {
			"x": -60,
			"y": 0,
			"z": 60
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "he1",
		"zone": "land",
		"at": {
			"x": 140,
			"y": 0,
			"z": 170
		},
		"kinds": [
			"w_rime",
			"w_wraith"
		]
	},
	{
		"id": "he2",
		"zone": "land",
		"at": {
			"x": 150,
			"y": 0,
			"z": 60
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow"
		]
	},
	{
		"id": "he3",
		"zone": "land",
		"at": {
			"x": 180,
			"y": 0,
			"z": -60
		},
		"kinds": [
			"w_hollow",
			"w_fiend"
		],
		"mul": 1.1
	},
	{
		"id": "so1",
		"zone": "land",
		"at": {
			"x": -30,
			"y": 0,
			"z": 812
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow"
		]
	},
	{
		"id": "so2",
		"zone": "land",
		"at": {
			"x": 96,
			"y": 0,
			"z": 806
		},
		"kinds": [
			"w_wraith",
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "so3",
		"zone": "land",
		"at": {
			"x": -160,
			"y": 0,
			"z": 786
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		]
	},
	{
		"id": "so4",
		"zone": "land",
		"at": {
			"x": 150,
			"y": 0,
			"z": 690
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "so5",
		"zone": "land",
		"at": {
			"x": 286,
			"y": 0,
			"z": 790
		},
		"kinds": [
			"w_hollow",
			"w_fiend",
			"w_fiend"
		],
		"mul": 1.2
	},
	{
		"id": "so6",
		"zone": "land",
		"at": {
			"x": 60,
			"y": 0,
			"z": 920
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		]
	},
	{
		"id": "so7",
		"zone": "land",
		"at": {
			"x": -92,
			"y": 0,
			"z": 1024
		},
		"kinds": [
			"w_hollow",
			"w_wraith",
			"w_hollow"
		],
		"mul": 1.15
	},
	{
		"id": "so8",
		"zone": "land",
		"at": {
			"x": -188,
			"y": 0,
			"z": 1082
		},
		"kinds": [
			"w_fiend",
			"w_fiend",
			"w_demon"
		],
		"mul": 1.25
	},
	{
		"id": "so9",
		"zone": "land",
		"at": {
			"x": 52,
			"y": 0,
			"z": 1150
		},
		"kinds": [
			"w_wraith",
			"w_hollow",
			"w_wraith"
		]
	},
	{
		"id": "so10",
		"zone": "land",
		"at": {
			"x": 212,
			"y": 0,
			"z": 1062
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_fiend"
		],
		"mul": 1.15
	},
	{
		"id": "so11",
		"zone": "land",
		"at": {
			"x": -30,
			"y": 0,
			"z": 1190
		},
		"kinds": [
			"w_fiend",
			"w_hollow"
		]
	},
	{
		"id": "so12",
		"zone": "land",
		"at": {
			"x": 330,
			"y": 0,
			"z": 1110
		},
		"kinds": [
			"w_wraith",
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "gf1",
		"zone": "land",
		"at": {
			"x": 16840,
			"y": 0,
			"z": -13038.000000000002
		},
		"kinds": [
			"w_wraith",
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.1
	},
	{
		"id": "gf2",
		"zone": "land",
		"at": {
			"x": 16674,
			"y": 0,
			"z": -13092.000000000002
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.15
	},
	{
		"id": "gf3",
		"zone": "land",
		"at": {
			"x": 16806,
			"y": 0,
			"z": -13118.000000000002
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow",
			"w_wraith"
		],
		"night": 1,
		"mul": 1.15
	},
	{
		"id": "gm1",
		"zone": "land",
		"at": {
			"x": 16050.000000000002,
			"y": 0,
			"z": -14640.000000000002
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "gm2",
		"zone": "land",
		"at": {
			"x": 16076.000000000002,
			"y": 0,
			"z": -14716.000000000002
		},
		"kinds": [
			"w_fiend",
			"w_hollow"
		],
		"mul": 1.15
	},
	{
		"id": "gy1",
		"zone": "land",
		"at": {
			"x": 17382,
			"y": 0,
			"z": -7200
		},
		"kinds": [
			"w_hollow",
			"w_wraith",
			"w_hollow"
		],
		"mul": 1.1
	},
	{
		"id": "gy2",
		"zone": "land",
		"at": {
			"x": 17290,
			"y": 0,
			"z": -6962
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.1
	},
	{
		"id": "gi0",
		"zone": "giza",
		"at": {
			"x": -3,
			"y": 0,
			"z": 72
		},
		"kinds": [
			"w_wraith",
			"w_wraith",
			"w_hollow"
		],
		"mul": 1.1,
		"tight": 1
	},
	{
		"id": "gi1",
		"zone": "giza",
		"at": {
			"x": 33,
			"y": 0,
			"z": 57
		},
		"kinds": [
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "gi2",
		"zone": "giza",
		"at": {
			"x": 14,
			"y": 0,
			"z": 115
		},
		"kinds": [
			"w_hollow",
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.25,
		"tight": 1
	},
	{
		"id": "fo0",
		"zone": "forja",
		"at": {
			"x": 0,
			"y": 0,
			"z": -50
		},
		"kinds": [
			"w_fiend",
			"w_hollow"
		],
		"mul": 1.2,
		"tight": 1
	},
	{
		"id": "fo1",
		"zone": "forja",
		"at": {
			"x": -1,
			"y": 0,
			"z": -76
		},
		"kinds": [
			"w_fiend",
			"w_fiend"
		],
		"mul": 1.2,
		"tight": 1
	},
	{
		"id": "fo2",
		"zone": "forja",
		"at": {
			"x": 40,
			"y": 0,
			"z": -60
		},
		"kinds": [
			"w_hollow",
			"w_hollow"
		],
		"mul": 1.2,
		"tight": 1
	},
	{
		"id": "fo3",
		"zone": "forja",
		"at": {
			"x": 0,
			"y": 0,
			"z": -104
		},
		"kinds": [
			"w_fiend",
			"w_fiend",
			"w_demon"
		],
		"mul": 1.3,
		"tight": 1
	},
	{
		"id": "in0",
		"zone": "infinity",
		"at": {
			"x": 0,
			"y": 0,
			"z": 37
		},
		"kinds": [
			"w_fiend",
			"w_fiend"
		],
		"mul": 1.35,
		"tight": 1
	},
	{
		"id": "in1",
		"zone": "infinity",
		"at": {
			"x": -34,
			"y": 0,
			"z": 13
		},
		"kinds": [
			"w_butcher",
			"w_fiend"
		],
		"mul": 1.3,
		"tight": 1
	},
	{
		"id": "in2",
		"zone": "infinity",
		"at": {
			"x": 32,
			"y": 0,
			"z": 11
		},
		"kinds": [
			"w_fiend",
			"w_demon",
			"w_hollow"
		],
		"mul": 1.35,
		"tight": 1
	},
	{
		"id": "in3",
		"zone": "infinity",
		"at": {
			"x": 0,
			"y": 0,
			"z": -23
		},
		"kinds": [
			"w_demon",
			"w_butcher",
			"w_fiend",
			"w_hollow"
		],
		"mul": 1.4,
		"tight": 1
	},
	{
		"id": "in4",
		"zone": "infinity",
		"at": {
			"x": -46,
			"y": 0,
			"z": -30
		},
		"kinds": [
			"w_demon",
			"w_hollow"
		],
		"mul": 1.45,
		"tight": 1
	},
	{
		"id": "lord",
		"zone": "infinity",
		"at": {
			"x": 0,
			"y": 0,
			"z": -78
		},
		"kinds": [
			"w_lord"
		],
		"once": 1,
		"great": 1,
		"tight": 1,
		"card": [
			"O Senhor do Castelo Infinito",
			"Ele esperava por três"
		],
		"give": {
			"relic": "Corda do castelo infinito",
			"pts": 3,
			"souls": 1500,
			"mats": {
				"amber": 3,
				"horn": 3
			}
		}
	},
	{
		"id": "keeper",
		"zone": "land",
		"at": {
			"x": -92,
			"y": 0,
			"z": -196
		},
		"kinds": [
			"w_keeper"
		],
		"once": 1,
		"great": 1,
		"card": [
			"O Coveiro",
			"Ele ainda os conta"
		],
		"give": {
			"seed": 1,
			"pts": 2
		}
	},
	{
		"id": "knight",
		"zone": "land",
		"at": {
			"x": 246,
			"y": 0,
			"z": -28
		},
		"kinds": [
			"w_knight"
		],
		"once": 1,
		"great": 1,
		"card": [
			"O Cavaleiro Congelado",
			"Jurado a um rei que ninguém lembra"
		],
		"give": {
			"relic": "Último suspiro do cavaleiro",
			"pts": 2
		}
	},
	{
		"id": "antler",
		"zone": "land",
		"at": {
			"x": -130,
			"y": 0,
			"z": 172
		},
		"kinds": [
			"w_antler"
		],
		"once": 1,
		"great": 1,
		"night": 1,
		"card": [
			"O Galhado",
			"Conte as árvores de novo"
		],
		"give": {
			"relic": "Veludo do Galhado",
			"pts": 2
		}
	},
	{
		"id": "tu0",
		"zone": "tunnel",
		"at": {
			"x": -16,
			"y": 0,
			"z": -40
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 1
	},
	{
		"id": "tu1",
		"zone": "tunnel",
		"at": {
			"x": 10,
			"y": 0,
			"z": -88
		},
		"kinds": [
			"w_hollow",
			"w_wraith"
		],
		"mul": 1
	},
	{
		"id": "tu2",
		"zone": "tunnel",
		"at": {
			"x": 20,
			"y": 0,
			"z": -90
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 1
	},
	{
		"id": "ho0",
		"zone": "hollow",
		"at": {
			"x": -22,
			"y": 0,
			"z": 92
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "ho1",
		"zone": "hollow",
		"at": {
			"x": 8,
			"y": 0,
			"z": 71
		},
		"kinds": [
			"w_hollow"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "ho2",
		"zone": "hollow",
		"at": {
			"x": -38,
			"y": 0,
			"z": 61
		},
		"kinds": [
			"w_wraith",
			"w_wraith"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "ho3",
		"zone": "hollow",
		"at": {
			"x": -41,
			"y": 0,
			"z": 65
		},
		"kinds": [
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "ho4",
		"zone": "hollow",
		"at": {
			"x": 31,
			"y": 0,
			"z": 50
		},
		"kinds": [
			"w_hollow"
		],
		"mul": 1.15,
		"tight": 1
	},
	{
		"id": "ho5",
		"zone": "hollow",
		"at": {
			"x": 58,
			"y": 0,
			"z": 56
		},
		"kinds": [
			"w_hollow",
			"w_wraith"
		],
		"mul": 1.15,
		"tight": 1
	}
]
const LOOT = [
	[
		"k1",
		"land",
		{
			"x": -236,
			"y": 0,
			"z": 210
		},
		{
			"recipe": "oleo"
		}
	],
	[
		"k2",
		"land",
		{
			"x": 280,
			"y": 0,
			"z": 140
		},
		{
			"recipe": "frasco"
		}
	],
	[
		"k3",
		"land",
		{
			"x": -70,
			"y": 0,
			"z": 140
		},
		{
			"recipe": "isca"
		}
	],
	[
		"k4",
		"land",
		{
			"x": -350,
			"y": 0,
			"z": -164
		},
		{
			"bornal": 1
		}
	],
	[
		"s1",
		"land",
		{
			"x": -9,
			"y": 0,
			"z": 422
		},
		{
			"note": "start"
		}
	],
	[
		"s2",
		"land",
		{
			"x": 7,
			"y": 0,
			"z": 407
		},
		{
			"mats": {
				"steel": 2
			}
		}
	],
	[
		"s3",
		"land",
		{
			"x": 26,
			"y": 0,
			"z": 330
		},
		{
			"souls": 60
		}
	],
	[
		"s4",
		"land",
		{
			"x": -34,
			"y": 0,
			"z": 300
		},
		{
			"mats": {
				"steel": 1,
				"bone": 1
			}
		}
	],
	[
		"f1",
		"land",
		{
			"x": -278,
			"y": 0,
			"z": 220
		},
		{
			"note": "farm1"
		}
	],
	[
		"f2",
		"land",
		{
			"x": -226,
			"y": 0,
			"z": 156
		},
		{
			"note": "farm2"
		}
	],
	[
		"f3",
		"land",
		{
			"x": -202,
			"y": 0,
			"z": 204
		},
		{
			"mats": {
				"steel": 2
			}
		}
	],
	[
		"f4",
		"land",
		{
			"x": -280,
			"y": 0,
			"z": 134
		},
		{
			"relic": "Aliança dos Snape",
			"souls": 80
		}
	],
	[
		"f5",
		"land",
		{
			"x": -322,
			"y": 0,
			"z": 212
		},
		{
			"mats": {
				"steel": 2,
				"bone": 1
			}
		}
	],
	[
		"f6",
		"land",
		{
			"x": -246,
			"y": 0,
			"z": 130
		},
		{
			"souls": 120
		}
	],
	[
		"f7",
		"land",
		{
			"x": -304,
			"y": 0,
			"z": 242
		},
		{
			"seed": 1
		}
	],
	[
		"c1",
		"land",
		{
			"x": -318,
			"y": 0,
			"z": -160
		},
		{
			"note": "castle"
		}
	],
	[
		"c2",
		"land",
		{
			"x": -364,
			"y": 0,
			"z": -198
		},
		{
			"mats": {
				"steel": 3
			}
		}
	],
	[
		"c3",
		"land",
		{
			"x": -300,
			"y": 0,
			"z": -214
		},
		{
			"relic": "Pálpebra de latão"
		}
	],
	[
		"c4",
		"land",
		{
			"x": -318,
			"y": 0,
			"z": -220
		},
		{
			"note": "castle2"
		}
	],
	[
		"c5",
		"land",
		{
			"x": -342,
			"y": 0,
			"z": -142
		},
		{
			"mats": {
				"bone": 2,
				"steel": 1
			}
		}
	],
	[
		"n1",
		"land",
		{
			"x": 267,
			"y": 0,
			"z": 110
		},
		{
			"note": "snow"
		}
	],
	[
		"n2",
		"land",
		{
			"x": 326,
			"y": 0,
			"z": 124
		},
		{
			"mats": {
				"frost": 2
			}
		}
	],
	[
		"n3",
		"land",
		{
			"x": 312,
			"y": 0,
			"z": 64
		},
		{
			"relic": "Cotovia congelada"
		}
	],
	[
		"n4",
		"land",
		{
			"x": 248,
			"y": 0,
			"z": 88
		},
		{
			"mats": {
				"frost": 1,
				"steel": 2
			}
		}
	],
	[
		"n5",
		"land",
		{
			"x": 356,
			"y": 0,
			"z": 118
		},
		{
			"souls": 180
		}
	],
	[
		"n6",
		"land",
		{
			"x": 304,
			"y": 0,
			"z": 168
		},
		{
			"seed": 1
		}
	],
	[
		"u1",
		"land",
		{
			"x": 268,
			"y": 0,
			"z": -144
		},
		{
			"note": "city"
		}
	],
	[
		"u2",
		"land",
		{
			"x": 290,
			"y": 0,
			"z": -208
		},
		{
			"mats": {
				"horn": 2
			}
		}
	],
	[
		"u3",
		"land",
		{
			"x": 208,
			"y": 0,
			"z": -250
		},
		{
			"relic": "Auréola rachada"
		}
	],
	[
		"u4",
		"land",
		{
			"x": 278,
			"y": 0,
			"z": -274
		},
		{
			"mats": {
				"amber": 1
			}
		}
	],
	[
		"u5",
		"land",
		{
			"x": 220,
			"y": 0,
			"z": -190
		},
		{
			"mats": {
				"horn": 1,
				"steel": 2
			}
		}
	],
	[
		"r1",
		"land",
		{
			"x": 48,
			"y": 0,
			"z": -8
		},
		{
			"note": "ring"
		}
	],
	[
		"r2",
		"land",
		{
			"x": 118,
			"y": 0,
			"z": -92
		},
		{
			"mats": {
				"amber": 1
			}
		}
	],
	[
		"r3",
		"land",
		{
			"x": -122,
			"y": 0,
			"z": -110
		},
		{
			"mats": {
				"amber": 1
			}
		}
	],
	[
		"r4",
		"land",
		{
			"x": -84,
			"y": 0,
			"z": -34
		},
		{
			"seed": 1
		}
	],
	[
		"r5",
		"land",
		{
			"x": 92,
			"y": 0,
			"z": -240
		},
		{
			"relic": "Farpa dourada"
		}
	],
	[
		"r6",
		"land",
		{
			"x": -70,
			"y": 0,
			"z": -262
		},
		{
			"mats": {
				"amber": 1,
				"bone": 2
			}
		}
	],
	[
		"w1",
		"land",
		{
			"x": -108,
			"y": 0,
			"z": 296
		},
		{
			"mats": {
				"bone": 2
			}
		}
	],
	[
		"w2",
		"land",
		{
			"x": -60,
			"y": 0,
			"z": 128
		},
		{
			"note": "wood"
		}
	],
	[
		"w3",
		"land",
		{
			"x": -176,
			"y": 0,
			"z": 20
		},
		{
			"souls": 150
		}
	],
	[
		"w4",
		"land",
		{
			"x": 120,
			"y": 0,
			"z": 220
		},
		{
			"mats": {
				"steel": 2
			}
		}
	],
	[
		"w5",
		"land",
		{
			"x": 150,
			"y": 0,
			"z": 20
		},
		{
			"souls": 140
		}
	],
	[
		"w6",
		"land",
		{
			"x": -226,
			"y": 0,
			"z": 286
		},
		{
			"pts": 1,
			"souls": 60
		}
	],
	[
		"w7",
		"land",
		{
			"x": 196,
			"y": 0,
			"z": 300
		},
		{
			"pts": 1
		}
	],
	[
		"w8",
		"land",
		{
			"x": 390,
			"y": 0,
			"z": -60
		},
		{
			"pts": 1,
			"mats": {
				"frost": 1
			}
		}
	],
	[
		"w9",
		"land",
		{
			"x": -420,
			"y": 0,
			"z": 40
		},
		{
			"pts": 1,
			"mats": {
				"bone": 1
			}
		}
	],
	[
		"t1",
		"tunnel",
		{
			"x": -10.5,
			"y": 0,
			"z": -39
		},
		{
			"note": "crypt"
		}
	],
	[
		"t2",
		"tunnel",
		{
			"x": -21,
			"y": 0,
			"z": -38
		},
		{
			"relic": "Dente do primeiro Snape",
			"mats": {
				"bone": 3
			}
		}
	],
	[
		"h1",
		"hollow",
		{
			"x": -60,
			"y": 0,
			"z": 90
		},
		{
			"relic": "Brasa violeta"
		}
	],
	[
		"h2",
		"hollow",
		{
			"x": 61,
			"y": 0,
			"z": 59
		},
		{
			"mats": {
				"steel": 4,
				"amber": 1
			}
		}
	],
	[
		"h3",
		"hollow",
		{
			"x": 46,
			"y": 0,
			"z": 89
		},
		{
			"note": "hollow"
		}
	],
	[
		"q1",
		"land",
		{
			"x": -150,
			"y": 0,
			"z": 731
		},
		{
			"note": "tower"
		}
	],
	[
		"q2",
		"land",
		{
			"x": -185,
			"y": 0,
			"z": 697
		},
		{
			"mats": {
				"steel": 3
			}
		}
	],
	[
		"q3",
		"land",
		{
			"x": 62,
			"y": 0,
			"z": 706
		},
		{
			"note": "oak"
		}
	],
	[
		"q4",
		"land",
		{
			"x": 30,
			"y": 0,
			"z": 640
		},
		{
			"note": "hunt"
		}
	],
	[
		"q5",
		"land",
		{
			"x": -104,
			"y": 0,
			"z": 808
		},
		{
			"mats": {
				"bone": 3
			}
		}
	],
	[
		"q6",
		"land",
		{
			"x": 138,
			"y": 0,
			"z": 748
		},
		{
			"souls": 220
		}
	],
	[
		"q7",
		"land",
		{
			"x": -4,
			"y": 0,
			"z": 1004
		},
		{
			"note": "shrine"
		}
	],
	[
		"q8",
		"land",
		{
			"x": 262,
			"y": 0,
			"z": 1285
		},
		{
			"relic": "Moeda do lago parado"
		}
	],
	[
		"q9",
		"land",
		{
			"x": 246,
			"y": 0,
			"z": 1140
		},
		{
			"seed": 1
		}
	],
	[
		"q10",
		"land",
		{
			"x": -62,
			"y": 0,
			"z": 1112
		},
		{
			"mats": {
				"steel": 2,
				"amber": 1
			}
		}
	],
	[
		"q11",
		"land",
		{
			"x": 372,
			"y": 0,
			"z": 906
		},
		{
			"pts": 1,
			"mats": {
				"frost": 2
			}
		}
	],
	[
		"q12",
		"land",
		{
			"x": -244,
			"y": 0,
			"z": 1098
		},
		{
			"pts": 1,
			"mats": {
				"horn": 2
			}
		}
	],
	[
		"q13",
		"land",
		{
			"x": 108,
			"y": 0,
			"z": 1252
		},
		{
			"souls": 160
		}
	],
	[
		"a1",
		"land",
		{
			"x": 16154,
			"y": 0,
			"z": -12935.5
		},
		{
			"note": "school1"
		}
	],
	[
		"a2",
		"land",
		{
			"x": 16205,
			"y": 0,
			"z": -13020
		},
		{
			"note": "school2"
		}
	],
	[
		"a3",
		"land",
		{
			"x": 16284,
			"y": 0,
			"z": -13020
		},
		{
			"pts": 1,
			"souls": 200
		}
	],
	[
		"a4",
		"land",
		{
			"x": 16006,
			"y": 0,
			"z": -12876
		},
		{
			"mats": {
				"steel": 3
			}
		}
	],
	[
		"a5",
		"land",
		{
			"x": 16246,
			"y": 0,
			"z": -13016
		},
		{
			"seed": 1
		}
	],
	[
		"a6",
		"land",
		{
			"x": 16728,
			"y": 0,
			"z": -13000.000000000002
		},
		{
			"note": "wood2"
		}
	],
	[
		"a7",
		"land",
		{
			"x": 16802,
			"y": 0,
			"z": -13068.000000000002
		},
		{
			"mats": {
				"amber": 1,
				"bone": 2
			}
		}
	],
	[
		"e1",
		"land",
		{
			"x": 16080.000000000002,
			"y": 0,
			"z": -14866.600000000002
		},
		{
			"note": "forge1"
		}
	],
	[
		"e2",
		"forja",
		{
			"x": -41,
			"y": 0,
			"z": -49.4
		},
		{
			"note": "forge2"
		}
	],
	[
		"e3",
		"forja",
		{
			"x": 41,
			"y": 0,
			"z": -49.5
		},
		{
			"mats": {
				"steel": 5
			}
		}
	],
	[
		"e4",
		"forja",
		{
			"x": 0,
			"y": 0,
			"z": -131
		},
		{
			"pts": 2,
			"souls": 400
		}
	],
	[
		"y1",
		"land",
		{
			"x": 17620,
			"y": 0,
			"z": -6864
		},
		{
			"note": "giza1"
		}
	],
	[
		"y2",
		"giza",
		{
			"x": 9,
			"y": 0,
			"z": 118
		},
		{
			"note": "giza2"
		}
	],
	[
		"y3",
		"giza",
		{
			"x": 37,
			"y": 0,
			"z": 59.5
		},
		{
			"mats": {
				"amber": 2
			}
		}
	],
	[
		"y4",
		"giza",
		{
			"x": -11,
			"y": 0,
			"z": 76
		},
		{
			"mats": {
				"bone": 4
			},
			"souls": 200
		}
	],
	[
		"y5",
		"land",
		{
			"x": 17535,
			"y": 0,
			"z": -7210
		},
		{
			"pts": 1,
			"souls": 300
		}
	],
	[
		"i1",
		"infinity",
		{
			"x": -43,
			"y": 0,
			"z": -27
		},
		{
			"note": "endless"
		}
	],
	[
		"i2",
		"infinity",
		{
			"x": -49,
			"y": 0,
			"z": -33
		},
		{
			"relic": "Cravelha do alaúde do senhor",
			"mats": {
				"amber": 2
			},
			"pts": 1
		}
	]
]
const NOTES = {
	"wire": {
		"name": "Riscado numa chapa de latão",
		"text": "\"A bobina de cá ainda pega. O mecanismo de lá nunca foi ligado a ela. Cobre não atravessa pedra, e ninguém derrubou a parede.\""
	},
	"iron": {
		"name": "Riscado na pedra da margem",
		"text": "\"A grade desce até onde quem boia alcança. O fundo ninguém gradeou.\""
	},
	"start": {
		"name": "Pregado na bancada",
		"text": "Quem acendeu esta forja pretendia voltar. \"A árvore estava aqui antes das covas. Enterramos os mortos em volta para ela ter companhia.\""
	},
	"farm1": {
		"name": "Uma página do almanaque Snape",
		"text": "\"Terceira semana. As vacas não chegam perto do celeiro. O pai diz que porta é porta. Olhei pela fresta e lá dentro já era noite.\""
	},
	"farm2": {
		"name": "A lousa de uma criança",
		"text": "\"Temos que ficar em casa quando o fogo não solta fumaça. O fogo não é nosso.\""
	},
	"grave": {
		"name": "Uma lápide sem nome",
		"text": "\"CAVE EM OUTRO LUGAR\", com a mesma letra de todas as outras lápides. A terra ao lado está mais fofa."
	},
	"crypt": {
		"name": "Giz na parede do túnel",
		"text": "\"Fizeram a lâmina crescer dele enquanto ele ainda falava. Ela lembra que já foi um homem. Não deixe que tenha sede.\""
	},
	"castle": {
		"name": "Ordens para a casa das máquinas",
		"text": "\"Primeiro o SINO, para que escute. Depois a ENGRENAGEM, para que gire. Por último o OLHO, para que veja quem o acordou. Fora de ordem, ele manda alguém perguntar.\""
	},
	"castle2": {
		"name": "Um relatório que ninguém buscou",
		"text": "\"O elevador desce onze andares. Nós construímos nove. Cortem a força, disse Salazar, e desceu sozinho para explicar o motivo a eles.\""
	},
	"snow": {
		"name": "Congelado num batente",
		"text": "\"Quatro fogos nos quatro cantos, e o poço do meio volta a correr. Deixe um apagar e o frio vem ver.\""
	},
	"city": {
		"name": "Pintado no muro de fora",
		"text": "\"ELE TOMA UM E MANDA DOIS EMBORA. NÃO SABE O QUE FAZER COM TRÊS.\""
	},
	"ring": {
		"name": "Um marco quebrado",
		"text": "\"Até a Árvore, a pé, uma hora.\" Riscaram a hora, e depois o pé."
	},
	"hollow": {
		"name": "Talhado na rocha violeta",
		"text": "\"Ele pediu uma espada capaz de acabar com uma guerra. Deram a ele uma guerra capaz de acabar com uma espada. Está de joelhos lá desde então.\""
	},
	"tower": {
		"name": "Uma tabela de preços cheia de emendas",
		"text": "\"Aço por peso, osso por unidade. Corações de gelo, quando houver. Compro o que você trouxer. Não pergunto de onde veio, e você não pergunta o que há lá em cima.\""
	},
	"oak": {
		"name": "Entalhado rente a uma raiz",
		"text": "\"Um corte só. Quem fez não terminou de derrubar a árvore, e não tentou de novo. Desde então caçamos em volta dela e nada se aproxima.\""
	},
	"hunt": {
		"name": "A contagem de um caçador",
		"text": "\"Nove lobos. Dois do outro tipo. O outro tipo anda até a pedra azul à noite, como se alguém tocasse o sino do jantar.\""
	},
	"shrine": {
		"name": "Cinzelado no anel de fora",
		"text": "\"TEM PORTA E NÃO TEM LADO DE FORA. ELES ESPERAM DESDE A PRIMEIRA SALA. NÃO ENTRE COM FOME, E NÃO ENTRE SOZINHO.\""
	},
	"endless": {
		"name": "Uma folha de papel de arroz",
		"text": "\"O senhor dedilha uma corda e as salas trocam de lugar. Ando há um mês. Passei quatro vezes pela minha própria lanterna, e numa delas outra pessoa a tinha acendido.\""
	},
	"school1": {
		"name": "Uma folha presa num livro da biblioteca",
		"text": "\"O relógio da torre foi acertado pela última vez no dia da invasão. Ninguém subiu para corrigir. Os alunos chegam na hora assim mesmo.\""
	},
	"school2": {
		"name": "Um bilhete na mesa do diretor",
		"text": "\"Se perguntarem pela floresta, diga que está fechada. Se perguntarem por quê, diga que quem fechou foi ela.\""
	},
	"wood2": {
		"name": "Pregado na porta da cabana",
		"text": "\"Abóboras: não regar à noite. Lampiões: não apagar o último. Se ouvir chamarem o seu nome pelas árvores, conte quantos você é e volte para dentro.\""
	},
	"forge1": {
		"name": "Gravado na borda da bigorna",
		"text": "\"O martelo é de quem aguenta o silêncio depois da batida.\""
	},
	"forge2": {
		"name": "Um desenho sobre a mesa de moldes",
		"text": "Rodas dentro de rodas, e no meio um círculo sem nada escrito. Na margem: \"Não fomos nós que acendemos. Só construímos em volta.\""
	},
	"giza1": {
		"name": "O caderno de um escavador",
		"text": "\"O corredor desce mais do que a planta permite. Largamos as cordas na bifurcação. Quem subiu ouviu passos no andar de cima, e não havia andar de cima.\""
	},
	"giza2": {
		"name": "Raspado no granito",
		"text": "\"Ele não está aqui. Nunca esteve. A tampa foi aberta por dentro.\""
	},
	"wood": {
		"name": "Casca de árvore, riscada por dentro",
		"text": "\"Ele tem galhada. Fica onde ficam as árvores. Conte as árvores, depois conte de novo.\""
	},
	"cache": {
		"name": "Riscado no verso de um mapa",
		"text": "\"Não levei para casa. Onde a estrada da neve passa perto de uma pedra em pé, sozinha, cave do lado que o sol bate.\""
	},
	"cache_1": {
		"name": "Riscado no verso de um mapa",
		"text": "\"Não levei para casa. Em As Planícies Verdes há uma pedra em pé, sozinha, com uma faixa vermelha. Cave ao pé dela.\""
	},
	"cache_2": {
		"name": "Riscado no verso de um mapa",
		"text": "\"Não levei para casa. Em A Mata Fechada há uma pedra em pé, sozinha, com uma faixa vermelha. Cave ao pé dela.\""
	},
	"cache_3": {
		"name": "Riscado no verso de um mapa",
		"text": "\"Não levei para casa. Em As Encostas Brancas há uma pedra em pé, sozinha, com uma faixa vermelha. Cave ao pé dela.\""
	},
	"cache_4": {
		"name": "Riscado no verso de um mapa",
		"text": "\"Não levei para casa. Em O Anel Partido há uma pedra em pé, sozinha, com uma faixa vermelha. Cave ao pé dela.\""
	}
}
const REGION = {
	"start": "Onde a estrada acaba",
	"farm": "Ninguém recolheu a colheita",
	"castle": "Algo lá embaixo está acordado",
	"snow": "Caiu numa noite só",
	"city": "Toma um e manda dois embora",
	"ruins": "Tudo isto já foi um jardim só",
	"tower": "Ele compra, vende e não desce",
	"oak": "Nada cresce perto, e nada vem",
	"shrine": "A porta está na luz",
	"hunt": "Ande onde os postes têm marca",
	"ravines": "Só um jeito de atravessar",
	"rift": "O próprio ar está fechado",
	"meadow": "Vasto, e verde demais",
	"white": "Siga as estacas",
	"wood": "Silencioso demais",
	"heath": "Vento, e pedras que já foram muros",
	"g:M-04": "As aulas nunca pararam",
	"g:M-05": "Quem entra é contado",
	"g:M-17": "O fogo é mais velho que a montanha",
	"g:T-07": "Três sombras, e uma só porta"
}
const RELICS = {
	"cotovia": [
		"Cotovia congelada",
		"Uma aparada perfeita esfria o inimigo."
	],
	"palpebra": [
		"Pálpebra de latão",
		"Um tilintar baixo avisa que há um corvo de ferro por perto."
	],
	"alianca": [
		"Aliança dos Snape",
		"Os heróis fora do seu controle recuperam vida aos poucos."
	],
	"anel": [
		"Anel daquele que observava",
		"O choque de poderes fica mais fácil de vencer."
	],
	"aureola": [
		"Auréola rachada",
		"Levantar-se na luta devolve mais vida."
	],
	"brasa": [
		"Brasa violeta",
		"O golpe pesado deixa o inimigo queimando."
	],
	"chave": [
		"Chave reserva de Salazar",
		"Cada baú traz um material a mais."
	],
	"corda": [
		"Corda do castelo infinito",
		"Viaje para um acampamento aceso de qualquer lugar, fora de luta (na pausa)."
	],
	"cravelha": [
		"Cravelha do alaúde do senhor",
		"As ferramentas recarregam 20% mais rápido."
	],
	"dente": [
		"Dente do primeiro Snape",
		"Derrubar um inimigo devolve um pouco de vida."
	],
	"farpa": [
		"Farpa dourada",
		"Cada gole do frasco cura mais."
	],
	"moeda": [
		"Moeda do lago parado",
		"Inimigos derrubados dão 15% mais almas."
	],
	"veludo": [
		"Veludo do Galhado",
		"Os inimigos demoram mais a notar vocês."
	],
	"agua": [
		"Água que nunca congelou",
		"Beber do frasco fica mais rápido."
	],
	"suspiro": [
		"Último suspiro do cavaleiro",
		"Com pouca vida, os golpes batem mais forte."
	],
	"amuleto": [
		"Amuleto do feiticeiro",
		"Golpes e poderes vindos de longe machucam menos."
	],
	"talisma": [
		"Talismã da caça",
		"Os inimigos deixam material com mais frequência."
	]
}
const HORSES = [
	[
		-16.21061832313753,
		-2056.483604453294
	],
	[
		1065.7706337940438,
		-3070.3954928631633
	],
	[
		-1408.804066406574,
		-3014.7563324828093
	],
	[
		-3186.1518910808245,
		-1711.5340040178392
	],
	[
		-2356.1910014651153,
		438.4824300772473
	],
	[
		-730.8884491506304,
		3289.056599962836
	],
	[
		-179.01939913378112,
		4638.627295166309
	],
	[
		1940.1478898209573,
		2892.9808257424115
	],
	[
		2886.3550695403633,
		1633.1713743353453
	],
	[
		1721.6855640536571,
		254.97417417829084
	],
	[
		1686.7140461156303,
		-683.2426373987917
	],
	[
		-1589.2895743807512,
		-629.8179468780022
	],
	[
		-172.59940426590472,
		3186.4730237918534
	],
	[
		-1760.6099171533272,
		5971.425080904919
	],
	[
		-2519,
		-3219
	],
	[
		-2839,
		-549
	],
	[
		1823,
		-2090
	],
	[
		-97,
		-3474
	],
	[
		-1284,
		2618
	],
	[
		-1709,
		1010
	],
	[
		-1124,
		4574
	],
	[
		989,
		3984
	],
	[
		1970,
		2278
	],
	[
		2892,
		638
	],
	[
		34,
		350
	],
	[
		-20,
		322
	],
	[
		6,
		228
	],
	[
		-96,
		202
	],
	[
		-226,
		206
	],
	[
		112,
		160
	],
	[
		228,
		132
	],
	[
		-12,
		74
	],
	[
		-282,
		56
	],
	[
		-176,
		-82
	],
	[
		252,
		-72
	],
	[
		180,
		-104
	],
	[
		-86,
		-240
	],
	[
		92,
		-236
	],
	[
		10,
		618
	],
	[
		-92,
		712
	],
	[
		150,
		724
	],
	[
		-12,
		940
	]
]
const ANIMALS = {
	"deer": {
		"h": 0.86,
		"l": 0.52,
		"w": 0.21,
		"n": 0.5,
		"run": 9.5,
		"shy": 26,
		"n_": [
			2,
			5
		]
	},
	"stag": {
		"h": 1,
		"l": 0.6,
		"w": 0.25,
		"n": 0.56,
		"run": 9.5,
		"shy": 26,
		"n_": [
			1,
			2
		]
	},
	"sheep": {
		"h": 0.5,
		"l": 0.46,
		"w": 0.27,
		"n": 0.2,
		"run": 4.6,
		"shy": 7,
		"n_": [
			4,
			8
		]
	},
	"cow": {
		"h": 0.82,
		"l": 0.84,
		"w": 0.36,
		"n": 0.34,
		"run": 3.6,
		"shy": 4,
		"n_": [
			2,
			5
		]
	},
	"goat": {
		"h": 0.56,
		"l": 0.42,
		"w": 0.18,
		"n": 0.3,
		"run": 7.5,
		"shy": 16,
		"n_": [
			3,
			5
		]
	},
	"white": {
		"h": 0.56,
		"l": 0.42,
		"w": 0.2,
		"n": 0.3,
		"run": 7.5,
		"shy": 16,
		"n_": [
			3,
			5
		]
	},
	"boar": {
		"h": 0.42,
		"l": 0.56,
		"w": 0.25,
		"n": 0.16,
		"run": 7,
		"shy": 12,
		"n_": [
			2,
			4
		]
	},
	"fox": {
		"h": 0.3,
		"l": 0.34,
		"w": 0.11,
		"n": 0.17,
		"run": 8,
		"shy": 18,
		"n_": [
			1,
			2
		]
	},
	"wfox": {
		"h": 0.3,
		"l": 0.34,
		"w": 0.12,
		"n": 0.17,
		"run": 8,
		"shy": 18,
		"n_": [
			1,
			2
		]
	},
	"hare": {
		"h": 0.14,
		"l": 0.2,
		"w": 0.1,
		"n": 0.1,
		"run": 9,
		"shy": 11,
		"n_": [
			2,
			4
		],
		"hop": 1
	},
	"crab": {
		"h": 0.1,
		"l": 0.12,
		"w": 0.16,
		"n": 0.06,
		"run": 3,
		"shy": 5,
		"n_": [
			4,
			7
		],
		"side": 1
	},
	"duck": {
		"h": -0.02,
		"l": 0.3,
		"w": 0.16,
		"n": 0.22,
		"run": 2.6,
		"shy": 9,
		"n_": [
			3,
			6
		],
		"swim": 1
	},
	"crow": {
		"h": 0,
		"bird": 1,
		"c": "#17161c",
		"s": 0.5,
		"n_": [
			6,
			10
		]
	},
	"gull": {
		"h": 0,
		"bird": 1,
		"c": "#c9ccd0",
		"s": 0.62,
		"n_": [
			6,
			11
		],
		"high": 1
	},
	"swallow": {
		"h": 0,
		"bird": 1,
		"c": "#23293a",
		"s": 0.3,
		"n_": [
			8,
			12
		],
		"high": 1
	},
	"crane": {
		"h": 0,
		"bird": 1,
		"c": "#d4d6d2",
		"s": 1.15,
		"n_": [
			3,
			6
		]
	},
	"sparrow": {
		"h": 0,
		"bird": 1,
		"c": "#6d5742",
		"s": 0.26,
		"n_": [
			7,
			12
		]
	},
	"vulture": {
		"h": 0,
		"bird": 1,
		"c": "#2a211c",
		"s": 1.1,
		"n_": [
			3,
			5
		],
		"high": 1
	},
	"bat": {
		"h": 0,
		"bird": 1,
		"c": "#141018",
		"s": 0.36,
		"n_": [
			7,
			12
		],
		"high": 1
	},
	"owl": {
		"h": 0,
		"bird": 1,
		"c": "#8a7c68",
		"s": 0.7,
		"n_": [
			1,
			2
		]
	}
}
const ENEMIES = {
	"w_wraith": {
		"body": "thrall",
		"tint": [
			0.05,
			0.035,
			0.1,
			0.96
		],
		"mist": "#6a4ad8",
		"souls": 22,
		"moves": [
			[
				"swing",
				2.9,
				3
			],
			[
				"jab",
				3.1,
				2
			],
			[
				"ram",
				5.6,
				2
			],
			[
				"slam",
				2.6,
				1
			]
		],
		"rush": "ram",
		"drop": [
			[
				"steel",
				0.3,
				1
			],
			[
				"bone",
				0.2,
				1
			]
		]
	},
	"w_hollow": {
		"body": "cultist",
		"mist": "#3ce0a0",
		"souls": 38,
		"moves": [
			[
				"strings",
				2.8,
				3
			],
			[
				"lunge",
				6,
				2
			],
			[
				"fang",
				2.6,
				1
			]
		],
		"rush": "lunge",
		"drop": [
			[
				"steel",
				0.4,
				1
			],
			[
				"bone",
				0.3,
				1
			]
		]
	},
	"w_rime": {
		"body": "trooper",
		"tint": [
			0.62,
			0.84,
			1.05,
			0.35
		],
		"mist": "#bfeaff",
		"souls": 34,
		"moves": [
			[
				"thrust",
				3.8,
				3
			],
			[
				"sweep",
				3.3,
				3
			],
			[
				"chop",
				2.7,
				2
			],
			[
				"ram",
				6.4,
				2
			]
		],
		"rush": "ram",
		"drop": [
			[
				"frost",
				0.3,
				1
			],
			[
				"steel",
				0.35,
				1
			]
		]
	},
	"w_frozen": {
		"body": "soldier",
		"tint": [
			0.42,
			0.74,
			1.1,
			0.82
		],
		"mist": "#9fe4ff",
		"souls": 48,
		"moves": [
			[
				"thrust",
				4,
				3
			],
			[
				"sweep",
				3.5,
				3
			],
			[
				"chop",
				2.9,
				2
			],
			[
				"ram",
				6.4,
				2
			]
		],
		"rush": "ram",
		"drop": [
			[
				"frost",
				0.5,
				1
			],
			[
				"steel",
				0.4,
				1
			]
		]
	},
	"w_fiend": {
		"body": "soldier",
		"tint": [
			0.8,
			0.13,
			0.07,
			0.86
		],
		"mist": "#ff5a1c",
		"souls": 58,
		"moves": [
			[
				"thrust",
				4,
				3
			],
			[
				"sweep",
				3.5,
				3
			],
			[
				"chop",
				2.9,
				2
			],
			[
				"ram",
				6.4,
				2
			]
		],
		"rush": "ram",
		"drop": [
			[
				"horn",
				0.5,
				1
			],
			[
				"steel",
				0.4,
				1
			]
		]
	},
	"w_butcher": {
		"body": "headsman",
		"tint": [
			0.72,
			0.16,
			0.1,
			0.5
		],
		"mist": "#ff5a1c",
		"souls": 160,
		"moves": [
			[
				"held",
				2.8,
				2
			],
			[
				"exhale",
				4.5,
				2
			],
			[
				"surge",
				2.6,
				2
			]
		],
		"rush": "held",
		"drop": [
			[
				"horn",
				1,
				2
			],
			[
				"steel",
				1,
				2
			]
		]
	},
	"w_demon": {
		"body": "claw",
		"tint": [
			0.55,
			0.05,
			0.09,
			0.8
		],
		"mist": "#ff2a4a",
		"souls": 120,
		"moves": [
			[
				"rake",
				2.9,
				3
			],
			[
				"frenzy",
				2.9,
				2
			],
			[
				"slam",
				2.8,
				1
			],
			[
				"pounce",
				7,
				2
			]
		],
		"rush": "pounce",
		"drop": [
			[
				"horn",
				0.7,
				1
			],
			[
				"bone",
				0.5,
				1
			]
		]
	},
	"w_lord": {
		"body": "royal",
		"tint": [
			0.46,
			0.1,
			0.62,
			0.8
		],
		"mist": "#ff3a6a",
		"great": 1,
		"souls": 2000,
		"moves": [
			[
				"combo",
				2.8,
				3
			],
			[
				"lunge",
				5.5,
				2
			],
			[
				"step",
				3.6,
				3
			]
		],
		"rush": "lunge",
		"drop": [
			[
				"amber",
				1,
				3
			],
			[
				"horn",
				1,
				4
			]
		]
	},
	"w_keeper": {
		"body": "headsman",
		"tint": [
			0.92,
			0.74,
			0.38,
			0.42
		],
		"mist": "#ffd27a",
		"great": 1,
		"souls": 700,
		"moves": [
			[
				"held",
				2.8,
				2
			],
			[
				"exhale",
				4.5,
				2
			],
			[
				"surge",
				2.6,
				2
			]
		],
		"rush": "held",
		"drop": [
			[
				"amber",
				1,
				2
			],
			[
				"steel",
				1,
				4
			]
		]
	},
	"w_knight": {
		"body": "royal",
		"tint": [
			0.5,
			0.78,
			1.12,
			0.55
		],
		"mist": "#c8f0ff",
		"great": 1,
		"souls": 800,
		"moves": [
			[
				"combo",
				2.8,
				3
			],
			[
				"lunge",
				5.5,
				2
			],
			[
				"step",
				3.6,
				2
			]
		],
		"rush": "lunge",
		"drop": [
			[
				"amber",
				1,
				1
			],
			[
				"frost",
				1,
				4
			]
		]
	},
	"w_antler": {
		"body": "claw",
		"mist": "#ff5a3a",
		"great": 1,
		"souls": 750,
		"moves": [
			[
				"rake",
				2.9,
				3
			],
			[
				"frenzy",
				2.9,
				2
			],
			[
				"slam",
				2.8,
				2
			],
			[
				"pounce",
				7,
				2
			]
		],
		"rush": "pounce",
		"drop": [
			[
				"amber",
				1,
				1
			],
			[
				"bone",
				1,
				5
			]
		]
	}
}
const LOOT_SECRET = [
	{
		"souls": 120
	},
	{
		"mats": {
			"steel": 3
		}
	},
	{
		"mats": {
			"bone": 2
		}
	},
	{
		"souls": 200
	},
	{
		"mats": {
			"amber": 1
		}
	},
	{
		"piece": 1
	},
	{
		"mats": {
			"frost": 2
		}
	},
	{
		"souls": 160
	},
	{
		"mats": {
			"horn": 2
		}
	},
	{
		"souls": 100,
		"mats": {
			"steel": 1
		}
	},
	{
		"pts": 1,
		"souls": 80
	},
	{
		"mats": {
			"steel": 3
		}
	},
	{
		"mats": {
			"bone": 2
		}
	},
	{
		"souls": 220
	},
	{
		"mats": {
			"amber": 1
		}
	},
	{
		"souls": 140
	},
	{
		"mats": {
			"frost": 2
		}
	},
	{
		"souls": 180
	},
	{
		"mats": {
			"horn": 2
		}
	},
	{
		"mats": {
			"steel": 2,
			"bone": 1
		}
	}
]
const TITHE = {
	"10": {
		"pts": 1
	},
	"20": {
		"mats": {
			"steel": 4
		}
	},
	"30": {
		"piece": 1
	},
	"40": {
		"pts": 1
	},
	"50": {
		"seed": 1
	},
	"60": {
		"mats": {
			"amber": 2
		}
	},
	"70": {
		"piece": 1
	},
	"80": {
		"pts": 2
	},
	"90": {
		"mats": {
			"horn": 4,
			"frost": 4
		}
	},
	"100": {
		"seed": 1,
		"pts": 3,
		"souls": 1000
	},
	"110": {
		"mats": {
			"horn": 4
		}
	},
	"120": {
		"pts": 1
	},
	"130": {
		"mats": {
			"amber": 3
		}
	},
	"140": {
		"pts": 2
	},
	"150": {
		"seed": 1,
		"pts": 2,
		"souls": 1500
	}
}
const PIT = {
	"z0": -163,
	"z1": -150,
	"x": 12,
	"path": [
		[
			-7,
			-149.4
		],
		[
			-7,
			-154
		],
		[
			5,
			-155.5
		],
		[
			5,
			-160
		],
		[
			-3,
			-160.5
		],
		[
			-3,
			-163.6
		]
	],
	"back": [
		-7,
		-147.5
	]
}
const ATTR = {
	"power": {
		"name": "Força",
		"text": "Cada golpe fica 4% mais forte e gasta a guarda mais depressa."
	},
	"vigor": {
		"name": "Vigor",
		"text": "7% mais vida."
	},
	"agility": {
		"name": "Agilidade",
		"text": "Golpes e passos mais rápidos, e esquivas que gastam menos fôlego."
	},
	"spirit": {
		"name": "Espírito",
		"text": "6% mais aura a cada golpe, e tiros mais fortes."
	}
}
const TREE = {
	"art2": {
		"name": "Segunda Arte",
		"text": "Abre um segundo espaço de habilidade.",
		"cost": 1
	},
	"art3": {
		"name": "Terceira Arte",
		"text": "Abre o terceiro espaço de habilidade.",
		"cost": 2,
		"need": [
			"art2"
		]
	},
	"might": {
		"name": "Mão Pesada",
		"text": "Golpes 10% mais fortes.",
		"cost": 1
	},
	"breaker": {
		"name": "Quebra-Guarda",
		"text": "Golpes gastam a guarda 25% mais depressa.",
		"cost": 1,
		"need": [
			"might"
		]
	},
	"grit": {
		"name": "Couro Grosso",
		"text": "14% mais vida.",
		"cost": 1
	},
	"stand": {
		"name": "Último Fôlego",
		"text": "Uma vez entre descansos, um golpe que o derrubaria o deixa de pé.",
		"cost": 2,
		"need": [
			"grit"
		]
	},
	"bond": {
		"name": "Ombro a Ombro",
		"text": "Enquanto você joga com outro, ele bate 40% mais forte e sofre um terço a menos de dano.",
		"cost": 1
	},
	"entrance": {
		"name": "Entrada Triunfal",
		"text": "Assumir o controle dele numa luta arremessa quem estiver por perto.",
		"cost": 1,
		"need": [
			"bond"
		]
	},
	"thunder": {
		"name": "Trovão em Resposta",
		"text": "Uma aparada perfeita faz cair raios em todos os inimigos ao redor.",
		"cost": 2,
		"who": "shinkai",
		"need": [
			"might"
		]
	},
	"rot": {
		"name": "O Que Fica Para Trás",
		"text": "Quem ele derruba deixa uma poça de ácido.",
		"cost": 2,
		"who": "thomas",
		"need": [
			"might"
		]
	},
	"tail": {
		"name": "Vento a Favor",
		"text": "Quem ele derruba devolve aura e um pouco de vida.",
		"cost": 2,
		"who": "mikhail",
		"need": [
			"might"
		]
	}
}
const MATS = {
	"steel": "Aço velho",
	"bone": "Osso de cova",
	"frost": "Coração de gelo",
	"horn": "Chifre de demônio",
	"amber": "Âmbar dourado"
}
const STEPS = [
	{
		"steel": 3,
		"souls": 100
	},
	{
		"steel": 5,
		"souls": 220
	},
	{
		"steel": 7,
		"bone": 3,
		"souls": 420
	},
	{
		"steel": 9,
		"frost": 2,
		"amber": 1,
		"souls": 700
	},
	{
		"steel": 12,
		"horn": 3,
		"amber": 2,
		"souls": 1100
	}
]
const MAKE = {
	"geada": {
		"frost": 5,
		"steel": 6,
		"souls": 400
	},
	"chifre": {
		"horn": 5,
		"steel": 6,
		"souls": 600
	}
}
const PRICE = {
	"steel": 60,
	"bone": 80,
	"frost": 150,
	"horn": 190,
	"amber": 340
}
const STOCK = {
	"geada": 1600,
	"chifre": 2100
}
const WARES = {
	"Amuleto do feiticeiro": 900,
	"Talismã da caça": 650
}
const BREW = {
	"frasco": {
		"name": "Frasco de Geada",
		"cost": {
			"frost": 1
		},
		"text": "Atirado na água, faz uma placa de gelo para pisar. Numa luta, esfria a arma: quem apanha fica lento."
	},
	"oleo": {
		"name": "Óleo de Cova",
		"cost": {
			"bone": 2
		},
		"text": "No archote aceso, a chuva não o apaga. Numa luta, a arma pega fogo por pouco tempo."
	},
	"isca": {
		"name": "Isca de Chifre",
		"cost": {
			"horn": 1,
			"bone": 1
		},
		"text": "Atirada, chama para si quem estiver perto. Um deles fica por lá e deixa o bando."
	}
}
const BLANK = {
	"v": 1,
	"begun": 0,
	"lead": "",
	"camp": "start",
	"camps": [
		"start"
	],
	"time": 0.4,
	"played": 0,
	"souls": 0,
	"drop": null,
	"pts": 2,
	"flask": 1,
	"flasks": 1,
	"flaskBase": 1,
	"at": {
		"shinkai": {
			"power": 0,
			"vigor": 0,
			"agility": 0,
			"spirit": 0
		},
		"thomas": {
			"power": 0,
			"vigor": 0,
			"agility": 0,
			"spirit": 0
		},
		"mikhail": {
			"power": 0,
			"vigor": 0,
			"agility": 0,
			"spirit": 0
		}
	},
	"skills": {
		"shinkai": [],
		"thomas": [],
		"mikhail": []
	},
	"gear": {},
	"mats": {
		"steel": 2,
		"bone": 0,
		"frost": 0,
		"horn": 0,
		"amber": 0
	},
	"items": [],
	"recipes": [],
	"use": {},
	"bornal": 0,
	"plus": {},
	"relics": [],
	"notes": [],
	"taken": [],
	"flags": {},
	"seen": {},
	"kills": 0
}
