extends RefCounted
## What the combo list shows for each fighter. A row is [input, name, the demo's
## script, the demo's setup, what the demo must be seen to do] (see
## combo_demo.gd). In an input, {p} {k} {j} {b} {s} stand for the punch, kick,
## jump, block and Ki keys as they are bound. "Toward" and "away" are relative to
## the opponent.

const Roster := preload("res://scripts/sim/roster.gd")
const Registry := preload("res://scripts/fighters/registry.gd")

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

const AIR_INPUTS := ["{p}", "{k}", "toward + {p}", "toward + {k}", "away + {k}", "away + {p}"]
const AIR_KEYS := ["punch", "kick", "toward+punch", "toward+kick", "away+kick", "away+punch"]
const AIR_MOVES := ["air_punch", "air_kick", "air_rush", "air_spin", "air_flip", "air_slam"]
const AIR_NOTES := ["", "", " (carries you both)", "", " (lifts you both)", " (ends the combo)"]

const AIR_COMBOS := [
	["away + {k}, {j}, then {p}  {k}  away + {p}", "Starter", "away+kick jump punch kick away+punch", "", "air_slam"],
	["away + {k}, {j}, then {p} {k} toward+{p} toward+{k} {p} {k} away+{p}", "Long", "away+kick jump punch kick toward+punch toward+kick punch kick away+punch", "", "air_slam"],
	["{p} {p} {p}, {j}, then {p} toward+{k} away+{k} toward+{p} away+{p}", "High", "punch punch punch jump punch toward+kick away+kick toward+punch away+punch", "", "air_slam"],
]

## [[section title, [row, ...]], ...] for one fighter, with Blue's keys written
## into the inputs and the fighter's own move names into what the demo must do.
static func for_kit(id: String, controls) -> Array:
	var swap: Dictionary = Roster.get_kit(id).swap
	var fighter: GDScript = Registry.KITS[id]
	var air: Array = []
	for n in AIR_INPUTS.size():
		air.append([AIR_INPUTS[n], fighter.AIR_NAMES[n] + AIR_NOTES[n], "away+kick jump " + AIR_KEYS[n], "", AIR_MOVES[n]])
	var out: Array = [
		["Air combos", air],
		["Air combos to try", AIR_COMBOS],
		["Ground combos", STRINGS if fighter.STRINGS.is_empty() else fighter.STRINGS],
		["Specials", fighter.SPECIALS],
		["Basics", BASICS],
	]
	var words := {}
	for pair in [["p", "punch"], ["k", "kick"], ["j", "jump"], ["b", "block"], ["s", "ki"]]:
		words[pair[0]] = controls.key_name(0, pair[1])
	var own := func(wanted: String) -> String:
		return " ".join(Array(wanted.split(" ")).map(func(move): return swap.get(move, move)))
	return out.map(func(section): return [section[0], section[1].map(func(row):
		return [row[0].format(words), row[1], row[2], row[3], own.call(row[4])])])
