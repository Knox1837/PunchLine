extends RefCounted
## What the combo list shows for each fighter. A row is [input, name, the demo's
## script, the demo's setup, what the demo must be seen to do] (see
## combo_demo.gd). In an input, {p} {k} {j} {b} {s} stand for the punch, kick,
## jump, block and Ki keys as they are bound. "Toward" and "away" are relative to
## the opponent.

const Roster := preload("res://scripts/sim/roster.gd")

# [input, name, script, setup, moves or events, using the shared names]
const BASICS := [
	["{p}  /  {k}", "Punch / kick", "punch wait@30 kick", "", "jab kick"],
	["{j}", "Jump", "jump", "", "jump"],
	["hold {b}", "Block (tap just before a hit to parry)", "wait@12 block*50", "foe=punch@22,punch@34", "blockstun"],
	["double-tap toward / away", "Dash / backdash", "dash wait@40 backdash", "gap=320", "dash"],
	["{p} + {k}", "Throw, up close", "punch+kick", "gap=55", "throw"],
	["{j} as you are launched", "Air recovery", "jump!", "foe=away+kick@20", "recover"],
]

const STRINGS := [
	["{p}  {p}  {p}", "Uppercut (launches)", "punch punch punch", "", "uppercut"],
	["{p}  {p}  {k}", "Roundhouse", "punch punch kick", "", "roundhouse"],
	["{p}  {k}", "Sweep", "punch kick", "", "sweep"],
	["{k}  {k}  {k}", "Axe kick", "kick kick kick", "", "axe"],
	["{k}  {k}  {p}", "Hammer", "kick kick punch", "", "hammer"],
	["toward + {p}  {k}  {p}", "Elbow, knee, hammer", "toward+punch kick punch", "", "hammer"],
	["toward + {k}  {k}", "Knee, axe kick", "toward+kick kick", "", "axe"],
	["dash + {p}  {p}", "Rush, uppercut", "dash punch punch", "gap=130", "uppercut"],
	["away + {p}", "Hammer (ground bounce)", "away+punch", "", "hammer"],
	["away + {k}", "Flip kick (launches)", "away+kick", "", "flip"],
]

const KICKER_STRINGS := [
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

# punch, kick, toward+punch, toward+kick, away+kick, then the slam
const AIR_NAMES := {
	"brawler": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
	"ninja": ["Air slash", "Air kick", "Air lunge", "Air spin", "Air flip", "Air cleave: slam"],
	"volt": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
	"kicker": ["Bicycle", "Pinwheel", "Knee drive", "Air spin", "Air flip", "Heel Drop: slam"],
	"cinder": ["Air punch", "Air kick", "Air rush", "Air spin", "Air flip", "Slam"],
}
const AIR_INPUTS := ["{p}", "{k}", "toward + {p}", "toward + {k}", "away + {k}", "away + {p}"]
const AIR_KEYS := ["punch", "kick", "toward+punch", "toward+kick", "away+kick", "away+punch"]
const AIR_MOVES := ["air_punch", "air_kick", "air_rush", "air_spin", "air_flip", "air_slam"]
const AIR_NOTES := ["", "", " (carries you both)", "", " (lifts you both)", " (ends the combo)"]

const AIR_COMBOS := [
	["away + {k}, {j}, then {p}  {k}  away + {p}", "Starter", "away+kick jump punch kick away+punch", "", "air_slam"],
	["away + {k}, {j}, then {p} {k} toward+{p} toward+{k} {p} {k} away+{p}", "Long", "away+kick jump punch kick toward+punch toward+kick punch kick away+punch", "", "air_slam"],
	["{p} {p} {p}, {j}, then {p} toward+{k} away+{k} toward+{p} away+{p}", "High", "punch punch punch jump punch toward+kick away+kick toward+punch away+punch", "", "air_slam"],
]

const BREAKER := "foe=punch@8,punch@14,punch@14"

const SPECIALS := {
	"brawler": [
		["tap {s}", "Ki blast", "ki", "gap=300 meter=100", "blast"],
		["hold {s}, release", "Kamehameha", "ki*70", "gap=300 meter=100", "kame_fire"],
		["hold {j} + {s}", "Laser eyes", "jump+ki*60", "gap=280 meter=60", "laser"],
		["{j} + {s}, full meter", "Volcano Beam", "jump+ki", "gap=240 meter=100", "volcano"],
		["hold {b} + {s}", "Power up", "block+ki*70", "gap=260 meter=0", "powerup"],
		["away + {s}, full meter", "Spirit Bomb", "away+ki*80", "gap=320 meter=100", "bomb_throw"],
		["{s} while being hit", "Combo breaker", "ki!", "meter=100 " + BREAKER, "burst"],
	],
	"ninja": [
		["{s}", "Throw a kunai", "ki", "gap=300", "kunai_throw"],
		["{s} after a kunai lands", "Teleport to it", "ki ki?", "gap=300", "warp"],
		["toward + {s}", "Flash Cut", "toward+ki", "gap=200 meter=100", "flash_cut"],
		["away + {s}, full gauge", "Shadow Clone", "away+ki wait@40 punch punch punch", "gap=70 meter=100", "clone"],
		["{b} + {s}, then {p}", "Rasengan", "block+ki punch", "meter=100", "rasengan"],
		["{j} in the air", "Double jump", "jump jump@16", "gap=200", "jump"],
		["{s} while being hit", "Substitution", "ki!", BREAKER, "substitute"],
	],
	"volt": [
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
	],
	"kicker": [
		["{b} + {j}", "Leap", "block+jump", "gap=260", "leap"],
		["{k} during a Leap", "Heel Drop", "block+jump kick@30", "gap=250", "heel_drop"],
		["toward + {s}", "Barrage", "toward+ki", "gap=80 meter=60", "barrage"],
		["{s}", "Cyclone", "ki", "gap=80 meter=60", "cyclone"],
		["{s} in the air", "Guillotine", "jump ki@14", "gap=80 meter=60", "guillotine"],
		["{b} + {s}, full meter", "Eclipse (finisher)", "block+ki", "meter=100", "eclipse"],
		["away + {s}, wall behind", "Ricochet", "away+ki", "gap=170 meter=60 wall", "ricochet"],
		["{s} while being hit", "Combo breaker", "ki!", "meter=100 " + BREAKER, "burst"],
	],
	"cinder": [
		["{s}", "Scarf Whip (long reach, launches)", "ki", "gap=160", "scarf_whip"],
		["toward + {s}", "Flare Dash", "toward+ki", "gap=360", "dash"],
		["{s} in the air", "Air dash (twice a flight)", "jump ki@14 away+ki@16", "gap=300", "dash"],
		["{j} in the air", "Double jump", "jump jump@16", "gap=200", "jump"],
		["{s} after an air hit", "Dash out of it and keep going", "away+kick jump punch ki? punch", "", "dash air_punch"],
		["{b} + {s}, 30 heat", "Fire Pillar (launches)", "block+ki", "meter=50", "fire_pillar"],
		["{b} + {s} in the air, 25 heat", "Comet dive (ends the combo)", "jump block+ki@16", "gap=90 meter=50", "comet"],
		["away + {s}, full heat", "Supernova", "away+ki", "gap=100 meter=100", "supernova"],
		["{s} while being hit, 35 heat", "Combo breaker", "ki!", "meter=80 " + BREAKER, "burst"],
	],
}

## [[section title, [row, ...]], ...] for one fighter, with Blue's keys written
## into the inputs and the fighter's own move names into what the demo must do.
static func for_kit(id: String, controls) -> Array:
	var swap: Dictionary = Roster.get_kit(id).swap
	var air: Array = []
	for n in AIR_INPUTS.size():
		air.append([AIR_INPUTS[n], AIR_NAMES[id][n] + AIR_NOTES[n], "away+kick jump " + AIR_KEYS[n], "", AIR_MOVES[n]])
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
	var own := func(wanted: String) -> String:
		return " ".join(Array(wanted.split(" ")).map(func(move): return swap.get(move, move)))
	return out.map(func(section): return [section[0], section[1].map(func(row):
		return [row[0].format(words), row[1], row[2], row[3], own.call(row[4])])])
