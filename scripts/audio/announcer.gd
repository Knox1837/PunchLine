extends Node
## Calls the rounds. Reads Rounds and never changes it. Each line is a clip in
## assets/audio/announcer; a line with no clip there is simply not spoken.

const Rounds := preload("res://scripts/sim/rounds.gd")
const DIR := "res://assets/audio/announcer/"
const LINES := ["round_1", "round_2", "final_round", "fight", "ko", "perfect"]
# Ticks after the knockout, so "K.O." is heard out first. The knockout plays in
# slow motion, which makes these 30 ticks last 1.5 s.
const PERFECT_AT := 30

var clips := {}
var player := AudioStreamPlayer.new()

func _ready() -> void:
	add_child(player)
	for line in LINES:
		for ext in [".ogg", ".wav", ".mp3"]:
			if ResourceLoader.exists(DIR + line + ext):
				clips[line] = load(DIR + line + ext)
				break

## The line due on this tick, or "".
static func cue(rounds) -> String:
	if rounds.intro == Rounds.INTRO - 1:
		return "final_round" if rounds.title() == "FINAL ROUND" else "round_%d" % rounds.number
	if rounds.intro == 0 and rounds.age == 0 and rounds.since_ko < 0:
		return "fight"
	if rounds.since_ko == 0:
		return "ko"
	if rounds.perfect and rounds.since_ko == PERFECT_AT:
		return "perfect"
	return ""

## Call once per tick.
func update(rounds) -> void:
	var line := cue(rounds)
	if clips.has(line):
		player.stream = clips[line]
		player.play()

func stop() -> void:
	player.stop()
