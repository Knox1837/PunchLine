extends "res://scripts/fighters/fighter_kit.gd"
## Volt: its numbers, its select card and its combo list.

const KIT := {
	"name": "Volt",
	"hp": 85,
	"ki": true,       # its meter is Static, kept where Ki is
	"static": true,   # filled only by landing hits, and drains when it backs off
	"sword": false,
	"swap": {"elbow": "thunder_fist", "uppercut": "volt_upper"},
	"pouch": 0,
	"refill": 0,
	"pouch_dmg": 0,
	"pouch_chip": 0,
	"air_jumps": 0,
}

const CARD := {
	"color": Color("5fe3ff"),
	"blurb": "Fast hits charge lightning",
	"ratings": [4, 3, 3, 3],   # speed, power, reach, air: out of 5
}

const AIR_NAMES := ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"]

const SPECIALS := [
	["tap {s}", "Spark Shot", "ki", "gap=300 meter=60", "spark"],
	["toward + {s}", "Flash Step", "toward+ki", "gap=260 meter=60", "flash_step"],
	["{b} + {s}", "Rising Arc", "block+ki", "meter=60", "rising_arc"],
	["{s} during a combo", "Chain Rush (Marked foe)", "kick ki@16", "meter=80", "chain_rush"],
	["away + {s}, full meter", "Thunder Drop", "away+ki", "gap=240 meter=100", "thunder_drop"],
	["{s} in the air", "Volt Cyclone", "jump ki@12", "meter=60", "volt_cyclone"],
	["{b} + {k}", "Thunderclap", "block+kick", "meter=60", "thunderclap"],
	["{b} + {p}", "Electric Cage", "block+punch", "gap=220 meter=60", "electric_cage"],
	["hold {s}, release", "Thunder Spear", "ki*50", "gap=320 meter=60", "spear_throw"],
	["{b} + away + {s}", "Thunder Dragon", "block+away+ki", "gap=260 meter=80", "thunder_dragon"],
	["{s} while being hit", "Discharge", "ki!", "meter=80 " + BREAKER, "burst"],
]

const STRINGS := []   # the shared ones
