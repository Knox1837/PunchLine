extends Node
## Sound effects. Works out what to play from the sim; never writes to it.

const Moves := preload("res://scripts/sim/moves.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")

const DIR := "res://assets/audio/sfx/"
const VOICES := 16        # sounds that can overlap before the oldest is cut
const SWISH_LEAD := 4     # ticks before contact that a swing is heard

# cue: [volume in dB, files to pick from, pitch (1 if left out)]
const CUES := {
	"zap": [-7.0, ["zap_1", "zap_2"]],
	"thunder": [-1.0, ["thunder"]],
	"swish": [-7.0, ["swish_1", "swish_2", "swish_3"]],
	"punch": [-3.0, ["punch_1", "punch_2", "punch_3", "punch_4"]],
	"kick": [-4.0, ["kick_1", "kick_2", "kick_3", "kick_4"]],
	"heavy": [-2.0, ["heavy_1", "heavy_2", "heavy_3"]],
	"block": [-3.0, ["block"]],
	"parry": [-3.0, ["parry"]],
	"dash": [-9.0, ["dash"]],
	"jump": [-15.0, ["swish_1", "swish_2"]],
	"land": [-12.0, ["land"]],
	"slam": [-4.0, ["land"]],
	"burst": [-4.0, ["burst"]],
	"ko": [0.0, ["ko"]],
	"heartbeat": [-1.0, ["land"], 0.5],   # the Eclipse holding its breath
	"blast": [-6.0, ["blast"]],
	"laser": [-5.0, ["laser"]],
	"beam": [-10.0, ["beam"]],
	"throw_bomb": [-3.0, ["throw_bomb"]],
	"power_hit": [-4.0, ["power_hit"]],
	"explosion": [0.0, ["explosion"]],
	"snow_throw": [-9.0, ["swish_1", "swish_2", "swish_3"]],
	"snow_hit": [-5.0, ["land"]],
	"snow_splat": [-16.0, ["land"]],
	"weapon_throw": [-6.0, ["swish_1", "swish_2", "swish_3"]],
	"weapon_hit": [-3.0, ["punch_1", "punch_2", "punch_3", "punch_4"]],
	"slash": [-3.0, ["punch_1", "punch_2", "punch_3", "punch_4"]],
	"blade": [-5.0, ["swish_1", "swish_2", "swish_3"], 1.45],   # a swing, thinner and higher
	"substitute": [-5.0, ["dash"]],
	"warp": [-6.0, ["dash"], 1.3],
	"clone_spawn": [-5.0, ["dash"]],
	"clone_end": [-11.0, ["dash"]],
	"clone_hit": [-8.0, ["punch_1", "punch_2", "punch_3", "punch_4"], 1.3],   # a hit on a shadow: lighter
}

# Ki move: [cue, tick it is heard on] (see powers.gd).
const POWERS := {
	"blast": ["blast", 8],
	# Volt (see volt.gd).
	"spark": ["zap", 6],
	"flash_step": ["zap", 6],
	"rising_arc": ["zap", 8],
	"thunderclap": ["thunder", 10],
	"volt_cyclone": ["zap", 5],
	"electric_cage": ["thunder", 14],
	"spear_throw": ["zap", 1],
	"thunder_dragon": ["thunder", 20],
	"thunder_drop": ["thunder", 40],
	"laser": ["laser", 8],
	"kame_fire": ["beam", 0],
	"bomb_throw": ["throw_bomb", 0],
}
# Ki move: [volume in dB, file] looped for as long as the move lasts. The
# Kamehameha ones stay low, under the voice.
const LOOPS := {
	"powerup": [-8.0, "aura_loop"],
	"spear_charge": [-10.0, "charge_loop"],
	"bomb_charge": [-8.0, "charge_loop"],
	"kame_charge": [-16.0, "charge_loop"],
	"kame_fire": [-14.0, "beam_loop"],
	"laser": [-12.0, "beam_loop"],
	"rasengan_form": [-9.0, "charge_loop"],
	"volcano": [-6.0, "beam_loop"],
}

var streams := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var last_beat: Array = ["", ""]
var last_hp: Array = [100, 100]
var last_boom: Dictionary = {}
var loops: Array[AudioStreamPlayer] = []
var looping: Array = ["", ""]

func _init() -> void:
	for cue in CUES:
		for file in CUES[cue][1]:
			streams[file] = load(DIR + file + ".ogg")
	for move in LOOPS:
		var file: String = LOOPS[move][1]
		streams[file] = load(DIR + file + ".ogg")
		streams[file].loop = true

func _ready() -> void:
	# Loud sounds overlap; the limiter keeps the sum from distorting.
	AudioServer.add_bus_effect(0, AudioEffectHardLimiter.new(), 0)
	for n in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		loops.append(player)

## Call once per tick.
func update(sim) -> void:
	for cue in cues(sim):
		_play(cue)
	for i in 2:
		_loop(i, sim.fighters[i].move)

## Starts, swaps or stops a fighter's hum as its move changes.
func _loop(i: int, move: String) -> void:
	if move == looping[i]:
		return
	looping[i] = move
	loops[i].stop()
	if LOOPS.has(move):
		loops[i].stream = streams[LOOPS[move][1]]
		loops[i].volume_db = LOOPS[move][0]
		loops[i].play()

func _exit_tree() -> void:
	AudioServer.remove_bus_effect(0, 0)

func _play(cue: String) -> void:
	var player := players[next]
	next = (next + 1) % VOICES
	player.stream = streams[CUES[cue][1].pick_random()]
	player.volume_db = CUES[cue][0]
	# A little pitch drift keeps repeated hits from sounding mechanical.
	player.pitch_scale = randf_range(0.93, 1.07) * (CUES[cue][2] if CUES[cue].size() > 2 else 1.0)
	player.play()

## The cues for the tick the sim has just run.
func cues(sim) -> Array[String]:
	var out: Array[String] = []
	var struck := [false, false]
	for ev in sim.events:
		match ev.type:
			"hit":
				out.append(_hit_cue(ev))
				if not ev.blocked and Volt.is_volt(sim.fighters[ev.i]):
					out.append("zap")
				struck[1 - ev.i] = true
			"land":
				out.append("slam" if ev.hard else "land")
			"tech", "stale":
				out.append("parry")
			"jump", "dash", "burst", "ko":
				out.append(ev.type)
			"volcano_cast":
				out.append("burst")
			"volcano_fire":
				out.append("explosion")
			"eclipse_rise":
				out.append("burst")
			"eclipse_hit":
				out.append("swish")
				out.append("kick")
				struck[1 - ev.i] = true
			"eclipse_beat":
				out.append("heartbeat")
			"eclipse_punch_hit":
				out.append("explosion")
				out.append("thunder")
				struck[1 - ev.i] = true
			"overdrive":
				out.append("burst")
			"recover":
				out.append("jump")
			"hazard_erupt":
				out.append("explosion")
			"snow_throw", "snow_splat":
				out.append(ev.type)
			"snow_hit":
				out.append("block" if ev.blocked else "snow_hit")
				struck[ev.i] = true
			"weapon_throw", "substitute", "warp", "clone_spawn", "clone_end", "clone_hit":
				out.append(ev.type)
			"mark_impact", "mark_strike":
				out.append("power_hit")
				struck[ev.i] = true
			"mark_warp":
				out.append("warp")
			"rain_cast":
				out.append("burst")
			"rain_fall":
				out.append("weapon_throw")
			"weapon_hit":
				out.append("block" if ev.blocked else "weapon_hit")
				struck[ev.i] = true
			"rain_hit":
				out.append("weapon_hit")
				struck[ev.i] = true
	for i in 2:
		var p = sim.fighters[i]
		# Hit-stop repeats a tick, so only a change of move or time counts.
		var beat := "%s %d" % [p.move, p.t]
		if beat != last_beat[i]:
			last_beat[i] = beat
			_move_cues(p, out)
		# Ki damage has no event: it is any health lost without a strike.
		# (A new match can start a fighter on less health than the last one ended on.)
		if sim.tick > 1 and p.hp < last_hp[i] and not struck[i]:
			out.append("power_hit" if p.state in ["hitstun", "launched"] else "block")
		last_hp[i] = p.hp
	if not sim.boom.is_empty() and not is_same(sim.boom, last_boom):
		out.append("explosion")
	last_boom = sim.boom
	return out

func _hit_cue(ev: Dictionary) -> String:
	if ev.get("parried", false):
		return "parry"
	if ev.blocked:
		return "block"
	if ev.heavy:
		return "heavy"
	if Moves.MOVES[ev.move].get("sword", false):
		return "slash"
	return "kick" if Moves.MOVES[ev.move].limb.begins_with("f") else "punch"

func _move_cues(p, out: Array[String]) -> void:
	if p.state == "attack" and p.t == maxi(0, int(Moves.MOVES[p.move].startup) - SWISH_LEAD):
		out.append("blade" if Moves.MOVES[p.move].get("sword", false) else "swish")
	elif POWERS.has(p.move) and p.t == POWERS[p.move][1]:
		out.append(POWERS[p.move][0])
