extends "res://scripts/view/stage_view.gd"
## The combo list's demonstration: the game's own drawing of a match that
## combo_demo.gd is playing, with no sound, menus or rounds of its own.

const Demo := preload("res://scripts/game/combo_demo.gd")

var demo := Demo.new()
var seen_run := 0

func _ready() -> void:
	_add_glow_layer()

func play(id: String, steps: String, options: String) -> void:
	demo.play(id, steps, options)
	_match_demo()

func _match_demo() -> void:
	if seen_run == demo.runs:
		return
	sim = demo.sim
	_new_round()
	# _new_round starts the fighters over; put them where the demo wants them.
	demo.restart()
	seen_run = demo.runs
	sim = demo.sim
	last_hp = sim.fighters.map(func(f): return f.hp)
	_camera(true)

func _physics_process(_delta: float) -> void:
	if demo.sim == null:
		return
	var frozen: bool = sim.freeze > 0
	demo.step()
	_match_demo()
	_react(frozen)
	queue_redraw()
