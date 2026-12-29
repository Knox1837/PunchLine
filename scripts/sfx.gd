extends Node
## Sound effects. Works out what to play from the sim; never writes to it.

const Moves := preload("res://scripts/sim/moves.gd")

const DIR := "res://assets/audio/sfx/"
const VOICES := 16        # sounds that can overlap before the oldest is cut
const SWISH_LEAD := 4     # ticks before contact that a swing is heard

# cue: [volume in dB, files to pick from]
const CUES := {
	"swish": [-13.0, ["swish_1", "swish_2", "swish_3"]],
	"punch": [-4.0, ["punch_1", "punch_2", "punch_3", "punch_4"]],
	"kick": [-3.0, ["kick_1", "kick_2", "kick_3", "kick_4"]],
	"heavy": [0.0, ["heavy_1", "heavy_2", "heavy_3"]],
	"block": [-3.0, ["block"]],
	"parry": [-3.0, ["parry"]],
	"dash": [-9.0, ["dash"]],
	"jump": [-15.0, ["swish_1", "swish_2"]],
	"land": [-12.0, ["land"]],
	"slam": [-4.0, ["land"]],
	"burst": [-4.0, ["burst"]],
	"ko": [0.0, ["ko"]],
}

var streams := {}
var players: Array[AudioStreamPlayer] = []
var next := 0
var last_beat: Array = ["", ""]

func _init() -> void:
	for cue in CUES:
		for file in CUES[cue][1]:
			streams[file] = load(DIR + file + ".ogg")

func _ready() -> void:
	for n in VOICES:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)

## Call once per tick.
func update(sim) -> void:
	for cue in cues(sim):
		_play(cue)

func _play(cue: String) -> void:
	var player := players[next]
	next = (next + 1) % VOICES
	player.stream = streams[CUES[cue][1].pick_random()]
	player.volume_db = CUES[cue][0]
	# A little pitch drift keeps repeated hits from sounding mechanical.
	player.pitch_scale = randf_range(0.93, 1.07)
	player.play()

## The cues for the tick the sim has just run.
func cues(sim) -> Array[String]:
	var out: Array[String] = []
	for ev in sim.events:
		match ev.type:
			"hit":
				out.append(_hit_cue(ev))
			"land":
				out.append("slam" if ev.hard else "land")
			"tech":
				out.append("parry")
			"jump", "dash", "burst", "ko":
				out.append(ev.type)
	for i in 2:
		var p = sim.fighters[i]
		# Hit-stop repeats a tick, so only a change of move or time counts.
		var beat := "%s %d" % [p.move, p.t]
		if beat != last_beat[i]:
			last_beat[i] = beat
			_move_cues(p, out)
	return out

func _hit_cue(ev: Dictionary) -> String:
	if ev.get("parried", false):
		return "parry"
	if ev.blocked:
		return "block"
	if ev.heavy:
		return "heavy"
	return "kick" if Moves.MOVES[ev.move].limb.begins_with("f") else "punch"

func _move_cues(p, out: Array[String]) -> void:
	if p.state == "attack" and p.t == maxi(0, int(Moves.MOVES[p.move].startup) - SWISH_LEAD):
		out.append("swish")
