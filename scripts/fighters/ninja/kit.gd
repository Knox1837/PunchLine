extends "res://scripts/fighters/fighter_kit.gd"
## Ninja: its numbers, its select card and its combo list.

const KIT := {
	"name": "Ninja",
	"hp": 90,
	"ki": false,
	"sword": true,
	"swap": {
		"jab": "slash", "cross": "cut", "uppercut": "rising", "elbow": "draw_cut", "hammer": "cleave",
		"rush": "dash_cut", "air_punch": "air_slash", "air_slam": "air_cleave", "air_rush": "air_lunge",
	},
	"pouch": 1,
	"refill": 600,
	"pouch_dmg": 16,
	"pouch_chip": 3,
	"air_jumps": 1,
}

const CARD := {
	"color": Color("a970ff"),
	"blurb": "Katana, kunai and double jump",
	"ratings": [3, 3, 4, 4],   # speed, power, reach, air: out of 5
}

const AIR_NAMES := ["Air slash", "Air kick", "Air lunge", "Air spin", "Air flip", "Air cleave: slam"]

const SPECIALS := [
	["{s}", "Kunai and shuriken volley", "ki", "gap=300", "kunai_throw"],
	["{s} after a kunai lands", "Teleport behind them", "ki ki?", "gap=300", "warp"],
	["{j} twice, then {s}", "Petal Rain", "jump jump@16 ki", "gap=100", "petal_rain rain_hit"],
	["toward + {s}", "Flash Cut", "toward+ki", "gap=200 meter=100", "flash_cut"],
	["away + {s}, full gauge", "Shadow Clone", "away+ki wait@40 punch punch punch", "gap=70 meter=100", "clone"],
	["{b} + {s}, then {p}", "Rasengan", "block+ki punch", "meter=100", "rasengan"],
	["{j} in the air", "Double jump", "jump jump@16", "gap=200", "jump"],
	["{s} while being hit", "Substitution", "ki!", BREAKER, "substitute"],
]

const STRINGS := []   # the shared ones
