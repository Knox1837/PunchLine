extends RefCounted
## Plays one row of the combo list on a dummy by pressing keys in a real match,
## so what the list shows is what the rules do. Blue performs, Red receives.
##
## A script is words separated by spaces. Each is keys joined by +, where
## "toward" and "away" are relative to the dummy, pressed as soon as the fighter
## can use them. A suffix changes when:
##   keys@12  12 ticks after the last press     keys*40  held for 40 ticks
##   keys!    while being hit                   keys?    once something has landed
## "dash", "backdash" and "wait@N" do what they say.
##
## The setup is words too: gap=N (apart), meter=N (Ki and shadow), wall (back to
## the wall), ice (the stage snowballs need), foe=script (what the dummy presses).

const Sim := preload("res://scripts/sim/sim.gd")

const REST := 100      # ticks to watch the end before starting over
const PATIENCE := 100  # a key is pressed after this long whether or not it looks right

var sim
var fighter := "brawler"
var words: Array = []
var setup := {}
var at := -1          # the word last pressed
var since := 0        # ticks since then
var rest := 0
var held: Array = []
var hold_left := 0
var queue: Array = []
var foe_at := 0
var foe_since := 0
var runs := 0         # times started, so a viewer knows to clear its effects

func play(id: String, steps: String, options := "") -> void:
	fighter = id
	words = steps.split(" ", false)
	setup = {"gap": 70.0, "meter": -1.0, "wall": false, "ice": false, "foe": []}
	for word in options.split(" ", false):
		if word.begins_with("gap="):
			setup.gap = float(word.substr(4))
		elif word.begins_with("meter="):
			setup.meter = float(word.substr(6))
		elif word.begins_with("foe="):
			setup.foe = Array(word.substr(4).split(",", false))
		else:
			setup[word] = true
	restart()

func restart() -> void:
	sim = Sim.new("ice" if setup.ice else "arena", [fighter, "brawler"])
	var from: float = Sim.LEFT + 80.0 if setup.wall else 450.0 - setup.gap * 0.5
	sim.fighters[0].x = from
	sim.fighters[1].x = from + setup.gap
	if setup.meter >= 0.0:
		sim.fighters[0].ki = setup.meter
		sim.fighters[0].shadow = setup.meter
	at = -1
	since = 0
	rest = 0
	held = []
	hold_left = 0
	queue = []
	foe_at = 0
	foe_since = 0
	runs += 1

## One tick of the match. Starts over once the row has been shown.
func step() -> void:
	if at >= words.size() - 1 and hold_left == 0 and queue.is_empty() and sim.cine.is_empty():
		rest += 1
		if rest > REST:
			restart()
	sim.step([_mine(), _theirs()])

func _mine() -> Dictionary:
	since += 1
	if hold_left > 0:
		hold_left -= 1
		return _keys(held, 0)
	if not queue.is_empty():
		return _keys(queue.pop_front(), 0)
	if at + 1 >= words.size():
		return Sim.no_input()
	var word: String = words[at + 1]
	if not _due(word):
		return Sim.no_input()
	at += 1
	since = 0
	if word.begins_with("wait"):
		return Sim.no_input()
	if word in ["dash", "backdash"]:
		var way := "toward" if word == "dash" else "away"
		queue = [[], [way]]
		return _keys([way], 0)
	if "*" in word:
		held = Array(word.get_slice("*", 0).split("+"))
		hold_left = int(word.get_slice("*", 1)) - 1
		return _keys(held, 0)
	return _keys(Array(word.get_slice("@", 0).trim_suffix("!").trim_suffix("?").split("+")), 0)

## Whether the next word's moment has come.
func _due(word: String) -> bool:
	if "@" in word:
		return since >= int(word.get_slice("@", 1))
	var p = sim.fighters[0]
	if since < 2 or sim.freeze > 0:
		return false
	if since > PATIENCE:
		return true
	if word.ends_with("!"):
		return p.state in ["hitstun", "launched"]
	if word.ends_with("?"):
		return p.warp > 0 or (p.state == "attack" and p.connected)
	var free: bool = p.state in ["normal", "dash"] or (p.state == "air" and p.move == "")
	if word == "jump":
		return free or (p.state == "attack" and p.connected)
	return free or (p.state == "attack" and p.hit_done)

## The dummy presses only what its setup says, each at its own time.
func _theirs() -> Dictionary:
	foe_since += 1
	if foe_at >= setup.foe.size():
		return Sim.no_input()
	var word: String = setup.foe[foe_at]
	if foe_since < int(word.get_slice("@", 1)) or sim.freeze > 0:
		return Sim.no_input()
	foe_at += 1
	foe_since = 0
	return _keys(Array(word.get_slice("@", 0).split("+")), 1)

func _keys(names: Array, i: int) -> Dictionary:
	var out := Sim.no_input()
	var right: bool = sim.fighters[1 - i].x >= sim.fighters[i].x
	for word in names:
		var key: String = word
		if word == "toward":
			key = "right" if right else "left"
		elif word == "away":
			key = "left" if right else "right"
		out[key] = true
	return out