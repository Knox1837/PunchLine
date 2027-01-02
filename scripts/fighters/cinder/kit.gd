extends "res://scripts/fighters/fighter_kit.gd"
## Cinder: its numbers, its select card and its combo list.

const KIT := {
	"name": "Cinder",
	"hp": 80,
	"ki": true,       # Heat, kept where Ki is
	"heat": true,
	"start_ki": 0.0,
	"gain": 7.0,      # Heat for a hit that lands
	"snap": 1,        # ticks cut from every recovery
	"sword": false,
	"swap": {},
	"pouch": 0,
	"refill": 0,
	"pouch_dmg": 0,
	"pouch_chip": 0,
	"air_jumps": 1,
}

const CARD := {
	"color": Color("ff4326"),
	"blurb": "Fire dashes and air speed",
	"ratings": [5, 2, 3, 5],   # speed, power, reach, air: out of 5
}

const AIR_NAMES := ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"]

const SPECIALS := [
	["{s}", "Scarf Whip (long reach, launches)", "ki", "gap=160", "scarf_whip"],
	["toward + {s}", "Flare Dash", "toward+ki", "gap=360", "dash"],
	["{s} in the air", "Air dash (twice a flight)", "jump ki@14 away+ki@16", "gap=300", "dash"],
	["{j} in the air", "Double jump", "jump jump@16", "gap=200", "jump"],
	["{s} after an air hit", "Dash out of it and keep going", "away+kick jump punch ki? punch", "", "dash air_punch"],
	["{b} + {s}, 30 heat", "Fire Pillar (launches)", "block+ki", "meter=50", "fire_pillar"],
	["{b} + {s} in the air, 25 heat", "Comet dive (ends the combo)", "jump block+ki@16", "gap=90 meter=50", "comet"],
	["away + {s}, full heat", "Supernova", "away+ki", "gap=100 meter=100", "supernova"],
	["{s} while being hit, 35 heat", "Combo breaker", "ki!", "meter=80 " + BREAKER, "burst"],
]

const STRINGS := []   # the shared ones
