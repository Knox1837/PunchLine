extends "res://scripts/fighters/fighter_kit.gd"
## Brawler: its numbers, its select card and its combo list.

const KIT := {
	"name": "Brawler",
	"hp": 100,
	"ki": true,       # builds Ki, spends it on powers and on the combo breaker
	"sword": false,   # carries a katana: its punches are cuts
	"swap": {},       # shared move: the move this character does instead
	"pouch": 0,       # kunai carried; each comes back on its own timer
	"refill": 0,      # ticks until a thrown pouch kunai is replaced
	"pouch_dmg": 0,   # a pouch kunai is lighter than one picked up
	"pouch_chip": 0,
	"air_jumps": 0,   # jumps it can make before landing again
}

const CARD := {
	"color": Color("ff9a3c"),
	"blurb": "Fists and Ki powers",
	"ratings": [3, 4, 3, 2],   # speed, power, reach, air: out of 5
}

const AIR_NAMES := ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"]

const SPECIALS := [
	["tap {s}", "Ki blast", "ki", "gap=300 meter=100", "blast"],
	["hold {s}, release", "Kamehameha", "ki*70", "gap=300 meter=100", "kame_fire"],
	["hold {j} + {s}", "Laser eyes", "jump+ki*60", "gap=280 meter=60", "laser"],
	["{j} + {s}, full meter", "Volcano Beam", "jump+ki", "gap=240 meter=100", "volcano"],
	["hold {b} + {s}", "Power up", "block+ki*70", "gap=260 meter=0", "powerup"],
	["away + {s}, full meter", "Spirit Bomb", "away+ki*80", "gap=320 meter=100", "bomb_throw"],
	["{s} while being hit", "Combo breaker", "ki!", "meter=100 " + BREAKER, "burst"],
]

const STRINGS := []   # the shared ones
