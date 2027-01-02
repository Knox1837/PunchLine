extends "res://scripts/fighters/fighter_kit.gd"
## Kicker: its numbers, its select card and its combo list.

const KIT := {
	"name": "Kicker",
	"hp": 90,
	"ki": true,       # Temper, kept where Ki is
	"kicker": true,
	"sword": false,
	"swap": {"jab": "snap", "cross": "high_snap", "kick": "side_kick", "uppercut": "rising_heel",
		"spin": "turning_kick", "elbow": "skip_knee", "knee": "wheel_kick", "hammer": "scorpion", "flip": "handspring",
		"rush": "scissor", "slide": "grinder_slide", "roundhouse": "spin_hook", "sweep": "grinder", "axe": "axe_kick",
		"air_punch": "bicycle", "air_kick": "pinwheel", "air_slam": "air_heel", "air_rush": "knee_drive"},
	"pouch": 0, "refill": 0, "pouch_dmg": 0, "pouch_chip": 0, "air_jumps": 0,
}

const CARD := {
	"color": Color("6ee06e"),
	"blurb": "All legs, spins under shots",
	"ratings": [3, 4, 4, 3],   # speed, power, reach, air: out of 5
}

const AIR_NAMES := ["Bicycle", "Pinwheel", "Knee drive", "Air spin", "Air flip", "Heel Drop: slam"]

const SPECIALS := [
	["{b} + {j}", "Leap", "block+jump", "gap=260", "leap"],
	["{k} during a Leap", "Heel Drop", "block+jump kick@30", "gap=250", "heel_drop"],
	["toward + {s}", "Barrage", "toward+ki", "gap=80 meter=60", "barrage"],
	["{s}", "Cyclone", "ki", "gap=80 meter=60", "cyclone"],
	["{s} in the air", "Guillotine", "jump ki@14", "gap=80 meter=60", "guillotine"],
	["{b} + {s}, full meter", "Eclipse (finisher)", "block+ki", "meter=100", "eclipse"],
	["away + {s}", "Ricochet", "away+ki", "gap=250 meter=60", "ricochet"],
	["away + {s}, wall behind", "Wall Ricochet (30 Ki)", "away+ki", "gap=250 meter=60 wall", "ricochet"],
	["{j} after a Ricochet hits (15 Ki)", "Ricochet chase", "away+ki jump kick punch? away+punch?", "gap=250 meter=100", "ricochet"],
	["away + {s} in the air", "Air Ricochet", "jump away+ki@14", "gap=200 meter=60", "ricochet"],
	["{s} while being hit", "Combo breaker", "ki!", "meter=100 " + BREAKER, "burst"],
]

# Its own ground strings.
const STRINGS := [
	["{p}  {p}  {p}", "Rising Heel (launches)", "punch punch punch", "", "uppercut"],
	["{p}  {p}  {k}", "Spinning Hook (knocks away)", "punch punch kick", "", "roundhouse"],
	["{p}  {k}", "Coffee Grinder (trips)", "punch kick", "", "sweep"],
	["{k}  {k}  {k}", "Axe Kick (slams)", "kick kick kick", "", "axe"],
	["{k}  {k}  {p}", "Scorpion (pops up)", "kick kick punch", "gap=60", "hammer"],
	["toward + {p}  {k}  {p}", "Skip Knee, Wheel Kick, Scorpion", "toward+punch kick punch", "", "hammer"],
	["toward + {k}  {k}", "Wheel Kick into Axe Kick", "toward+kick kick", "", "axe"],
	["dash + {p}  {p}", "Scissor Kick, Rising Heel", "dash punch punch", "gap=130", "uppercut"],
	["away + {k}", "Handspring kick", "away+kick", "", "flip"],
]
