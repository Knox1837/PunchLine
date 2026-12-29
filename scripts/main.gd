extends Node2D

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const AI := preload("res://scripts/ai.gd")

const KEYS := [
	{"left": KEY_A, "right": KEY_D, "jump": KEY_W, "block": KEY_S, "punch": KEY_F, "kick": KEY_G, "ki": KEY_H},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "jump": KEY_UP, "block": KEY_DOWN, "punch": KEY_K, "kick": KEY_L, "ki": KEY_SEMICOLON},
]
const COLORS := [Color("1d5fd1"), Color("d1321d")]

var sim := Sim.new()
var bot := AI.new()
var use_ai := false

func _ready() -> void:
	Engine.physics_ticks_per_second = 60

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	if key.physical_keycode == KEY_R:
		sim.reset()
	elif key.physical_keycode == KEY_P:
		use_ai = not use_ai

func _physics_process(_delta: float) -> void:
	tick()
	queue_redraw()

## One tick of the game: read input, step the rules.
func tick() -> void:
	sim.step([_input_for(0), _input_for(1)])

func _input_for(i: int) -> Dictionary:
	if i == 1 and use_ai:
		return bot.read(sim.fighters[1], sim.fighters[0], sim)
	var out := Sim.no_input()
	for action in out:
		out[action] = Input.is_physical_key_pressed(KEYS[i][action])
	return out

func _draw() -> void:
	draw_rect(Rect2(0, Sim.FLOOR + 3, Sim.WIDTH, 4), Color("333333"))
	for i in 2:
		var p = sim.fighters[i]
		var x := 530.0 if i == 1 else 20.0
		draw_rect(Rect2(x, 20, 350, 18), Color("cccccc"))
		draw_rect(Rect2(x, 20, 3.5 * p.hp, 18), COLORS[i])
		draw_rect(Rect2(x, 40, 350, 8), Color("cccccc"))
		draw_rect(Rect2(x, 40, 3.5 * p.ki, 8), Color("f0a000"))
		_stickman(p, COLORS[i])
		_power_fx(p, COLORS[i])
	_world_fx()
	var red := "computer" if use_ai else "keyboard"
	_text("Blue: keyboard   Red: %s   |   P: computer opponent   R: restart" % red, 485, 14)
	_text("Blue: A D W S, F G H(ki)     Red: arrows, K L ;(ki)", 508, 14)
	if sim.winner != "":
		_text(sim.winner + "! Press R", 180, 40)

func _text(text: String, y: float, size: int) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, Sim.WIDTH, size, Color("111111"))

func _stickman(p, color: Color) -> void:
	# Mirror the drawing when facing left; feet sit on the floor line at height y
	draw_set_transform(Vector2(p.x, Sim.FLOOR - p.y), 0.0, Vector2(p.face, 1))
	var c := Color("f0a000") if p.state == "hitstun" else color
	var ext := 0.0
	if p.move == "jab" or p.move == "kick":
		ext = sin(PI * minf(1.0, p.t / (float(Moves.MOVES[p.move].startup) * 2.0)))
	var swing := 14.0
	if p.y > 0.0:
		swing = 12.0
	elif p.state == "normal" and p.vx != 0.0:
		swing = sin(p.walk) * 18.0

	draw_arc(Vector2(0, -105), 14, 0, TAU, 32, c, 6)
	_limb(c, [Vector2(0, -91), Vector2(0, -45)])
	_limb(c, [Vector2(0, -45), Vector2(-swing, 0)])
	var foot := Vector2(20 + 55 * ext, -20 - 30 * ext) if p.move == "kick" else Vector2(swing, 0)
	_limb(c, [Vector2(0, -45), foot])

	if p.blocking:
		_limb(c, [Vector2(0, -80), Vector2(22, -65), Vector2(24, -100)])
		_limb(c, [Vector2(0, -80), Vector2(16, -55), Vector2(30, -90)])
	else:
		_limb(c, [Vector2(0, -80), Vector2(-16, -60), Vector2(-4, -48)])
		if p.move == "jab":
			_limb(c, [Vector2(0, -80), Vector2(18 + 37 * ext, -74 - 6 * ext)])
		else:
			_limb(c, [Vector2(0, -80), Vector2(18, -62), Vector2(30, -80)])
	draw_set_transform(Vector2.ZERO)

func _power_fx(p, color: Color) -> void:
	var at := Vector2(p.x, Sim.FLOOR - p.y - 70)
	var hands := at + Vector2(p.face * 30, 0)
	var glow := Color(color.lightened(0.4), 0.7)
	match p.move:
		"powerup":
			draw_arc(at, 60 + 5 * sin(sim.tick * 0.4), 0, TAU, 32, Color("f0a000"), 4)
		"kame_charge":
			draw_circle(hands, 6 + 18 * p.charge, glow)
		"kame_fire":
			var end := hands + Vector2(p.face * minf(p.t * 25.0, Sim.WIDTH), 0)
			draw_line(hands, end, glow, 24 + 30 * p.charge)
			draw_line(hands, end, Color.WHITE, 8)
		"bomb_charge":
			draw_circle(Vector2(p.x, Sim.FLOOR - 200), 10 + 50 * p.charge, glow)

func _world_fx() -> void:
	for q in sim.projectiles:
		draw_circle(Vector2(q.x, Sim.FLOOR - q.y), 10, COLORS[q.owner].lightened(0.3))
	if not sim.laser.is_empty():
		var a: Vector2 = sim.laser.a
		var b: Vector2 = sim.laser.b
		draw_line(Vector2(a.x, Sim.FLOOR - a.y), Vector2(b.x, Sim.FLOOR - b.y), Color.RED, 5)
	if not sim.bomb.is_empty():
		draw_circle(Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 60, Color(0.3, 0.6, 1.0, 0.8))
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		sim.boom.ttl -= 1
		draw_circle(Vector2(sim.boom.x, Sim.FLOOR), 6.0 * (20 - sim.boom.ttl), Color(0.4, 0.7, 1.0, 0.5))

func _limb(color: Color, points: Array) -> void:
	draw_polyline(PackedVector2Array(points), color, 6.0, true)
