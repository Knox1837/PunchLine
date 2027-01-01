extends RefCounted
## What the combo list screen shows for each fighter. In an input, {p} {k} {j}
## {b} {s} stand for the punch, kick, jump, block and Ki keys as they are bound.
## "Toward" and "away" are relative to the opponent.

const BASICS := [
	["{p}  /  {k}", "Punch / kick"],
	["{j}", "Jump"],
	["hold {b}", "Block (tap just before a hit to parry)"],
	["double-tap toward / away", "Dash / backdash"],
	["{p} + {k}", "Throw, up close"],
	["{j} as you are launched", "Air recovery"],
]

const STRINGS := [
	["{p}  {p}  {p}", "Uppercut (launches)"],
	["{p}  {p}  {k}", "Roundhouse"],
	["{p}  {k}", "Sweep"],
	["{k}  {k}  {k}", "Axe kick"],
	["{k}  {k}  {p}", "Hammer"],
	["toward + {p}  {k}  {p}", "Elbow, knee, hammer"],
	["toward + {k}  {k}", "Knee, axe kick"],
	["dash + {p}  {p}", "Rush, uppercut"],
	["away + {p}", "Hammer (ground bounce)"],
	["away + {k}", "Flip kick (launches)"],
]

const KICKER_STRINGS := [
	["{p}  {p}  {p}", "Rising Heel (launches)"],
	["{p}  {p}  {k}", "Spinning Hook (knocks away)"],
	["{p}  {k}", "Coffee Grinder (trips)"],
	["{k}  {k}  {k}", "Axe Kick (slams)"],
	["{k}  {k}  {p}", "Scorpion (pops up)"],
	["toward + {p}  {k}  {p}", "Skip Knee, Wheel Kick, Scorpion"],
	["toward + {k}  {k}", "Wheel Kick into Axe Kick"],
	["dash + {p}  {p}", "Scissor Kick, Rising Heel"],
	["away + {k}", "Handspring kick"],
]

# toward+punch, toward+kick, away+kick, then the slam
const AIR_NAMES := {
	"brawler": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
	"ninja": ["Air slash", "Air kick", "Air lunge", "Air spin", "Air flip", "Air cleave: slam"],
	"volt": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
	"kicker": ["Bicycle", "Pinwheel", "Knee drive", "Air spin", "Air flip", "Heel Drop: slam"],
	"cinder": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
}
const AIR_INPUTS := ["{p}", "{k}", "toward + {p}", "toward + {k}", "away + {k}", "away + {p}"]
const AIR_NOTES := ["", "", " (carries you both)", "", " (lifts you both)", " (ends the combo)"]

const AIR_COMBOS := [
	["away + {k}, {j}, then {p}  {k}  away + {p}", "Starter"],
	["away + {k}, {j}, then {p} {k} toward+{p} toward+{k} {p} {k} away+{p}", "Long"],
	["{p} {p} {p}, {j}, then {p} toward+{k} away+{k} toward+{p} away+{p}", "High"],
]

const SPECIALS := {
	"brawler": [
		["tap {s}", "Ki blast"],
		["hold {s}, release", "Kamehameha"],
		["hold {j} + {s}", "Laser eyes"],
		["{j} + {s}, full meter", "Volcano Beam"],
		["hold {b} + {s}", "Power up"],
		["away + {s}, full meter", "Spirit Bomb"],
		["{s} while being hit", "Combo breaker"],
	],
	"ninja": [
		["{s}", "Throw a kunai"],
		["{s} after a kunai lands", "Teleport to it"],
		["toward + {s}", "Flash Cut"],
		["away + {s}, full gauge", "Shadow Clone"],
		["{b} + {s}, then {p}", "Rasengan"],
		["{j} in the air", "Double jump"],
		["{s} while being hit", "Substitution"],
	],
	"cinder": [
		["{s}", "Scarf Whip (long reach, launches)"],
		["toward + {s}", "Flare Dash"],
		["{s} in the air", "Air dash (twice a flight)"],
		["{j} in the air", "Double jump"],
		["{s} after an air hit", "Dash out of it and keep going"],
		["{b} + {s}, 30 heat", "Fire Pillar (launches)"],
		["{b} + {s} in the air, 25 heat", "Comet dive (ends the combo)"],
		["away + {s}, full heat", "Supernova"],
		["{s} while being hit, 35 heat", "Combo breaker"],
	],
	"volt": [
		["tap {s}", "Spark Shot"],
		["toward + {s}", "Flash Step"],
		["{b} + {s}", "Rising Arc"],
		["{s} during a combo", "Chain Rush (Marked foe)"],
		["away + {s}, full meter", "Thunder Drop"],
		["{s} in the air", "Volt Cyclone"],
		["{b} + {k}", "Thunderclap"],
		["{b} + {p}", "Electric Cage"],
		["hold {s}, release", "Thunder Spear"],
		["{b} + away + {s}", "Thunder Dragon"],
		["{s} while being hit", "Discharge"],
	],
	"kicker": [
		["{b} + {j}", "Leap"],
		["{k} during a Leap", "Heel Drop"],
		["toward + {s}", "Barrage"],
		["{s}", "Cyclone"],
		["{s} in the air", "Guillotine"],
		["{b} + {s}, full meter", "Eclipse (finisher)"],
		["away + {s}, wall behind", "Ricochet"],
		["{s} while being hit", "Combo breaker"],
	],
}

## [[section title, [[input, move name], ...]], ...] with Blue's keys written in.
static func for_kit(id: String, controls) -> Array:
	var air: Array = []
	for n in AIR_INPUTS.size():
		air.append([AIR_INPUTS[n], AIR_NAMES[id][n] + AIR_NOTES[n]])
	var out: Array = [
		["Air combos", air],
		["Air combos to try", AIR_COMBOS],
		["Ground combos", KICKER_STRINGS if id == "kicker" else STRINGS],
		["Specials", SPECIALS[id]],
		["Basics", BASICS],
	]
	var words := {}
	for pair in [["p", "punch"], ["k", "kick"], ["j", "jump"], ["b", "block"], ["s", "ki"]]:
		words[pair[0]] = controls.key_name(0, pair[1])
	return out.map(func(section): return [section[0], section[1].map(func(row): return [row[0].format(words), row[1]])])
