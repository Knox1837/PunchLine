extends "res://scripts/main.gd"
## The combo list's demonstration: the game's own drawing of a match that
## combo_demo.gd is playing, with no sound, menus or rounds of its own.

const Demo := preload("res://scripts/game/combo_demo.gd")

var demo := Demo.new()
var seen_run := 0

func _ready() -> void:
	# None of these are used, and they would never be freed otherwise.
	voice.free()
	sfx.free()
	net.free()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	glow.draw.connect(_draw_glow)
	add_child(glow)
	draw.connect(glow.queue_redraw)
	on_title = true   # no health bars or prompts over the demonstration

func play(id: String, steps: String, options: String) -> void:
	demo.play(id, steps, options)
	_match_demo()

func _match_demo() -> void:
	if seen_run == demo.runs:
		return
	seen_run = demo.runs
	on_title = false
	sim = demo.sim
	_new_round()
	# _new_round starts the fighters over; put them where the demo wants them.
	demo.restart()
	seen_run = demo.runs
	sim = demo.sim
	last_hp = sim.fighters.map(func(f): return f.hp)
	_camera(true)
	on_title = true

func _physics_process(_delta: float) -> void:
	if demo.sim == null:
		return
	var frozen: bool = sim.freeze > 0
	demo.step()
	_match_demo()
	if not frozen:
		_animate()
	_effects()
	_volt_effects()
	queue_redraw()

func _unhandled_input(_event: InputEvent) -> void:
	pass

func _unhandled_key_input(_event: InputEvent) -> void:
	pass
