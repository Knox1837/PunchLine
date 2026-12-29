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
var shown: Array = [{}, {}]
var sparks: Array = []
var rings: Array = []
var last_hp: Array = [100, 100]
var shake := 0.0

func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	var w := get_window()
	w.content_scale_size = Vector2i(900, 520)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	w.size = Vector2i(1350, 780)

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
	_effects()

func _input_for(i: int) -> Dictionary:
	if i == 1 and use_ai:
		return bot.read(sim.fighters[1], sim.fighters[0], sim)
	var out := Sim.no_input()
	for action in out:
		out[action] = Input.is_physical_key_pressed(KEYS[i][action])
	return out

# Poses, facing right, feet at (0, 0): [neck, hip, hand1, hand2, foot1, foot2]
const POSES := {
	"idle": [2, -92, 0, -48, 24, -82, 12, -74, 20, 0, -18, 0],
	"block": [-4, -88, -4, -46, 18, -98, 20, -80, 22, 0, -20, 0],
	"jab": [14, -90, 4, -48, 66, -90, 0, -72, 28, 0, -24, 0],
	"cross": [20, -88, 8, -46, 6, -76, 72, -86, 30, 0, -28, 0],
	"uppercut": [8, -102, 4, -56, -8, -60, 30, -142, 22, 0, -16, -6],
	"kick": [-12, -90, 0, -50, 14, -74, -28, -70, 74, -58, -6, 0],
	"roundhouse": [-24, -88, -2, -50, -40, -80, 6, -60, 82, -92, -8, 0],
	"sweep": [-6, -58, -6, -26, -34, -20, 14, -50, 84, -6, -20, 0],
	"spin": [-18, -92, 0, -52, -38, -96, 30, -70, -2, 0, 78, -80],
	"axe": [-10, -94, 0, -52, -30, -80, 20, -76, 52, -140, -10, 0],
	"air_kick": [-10, -90, 0, -48, -30, -96, 18, -72, 70, -24, -10, -26],
	"cast": [10, -86, 0, -44, 52, -72, 50, -62, 30, 0, -28, 0],
	"charge": [-6, -82, -6, -42, -34, -52, -28, -46, 26, 0, -30, 0],
	"raise": [0, -94, 0, -50, 14, -152, -14, -152, 20, 0, -20, 0],
	"hurt": [-24, -84, -4, -46, -40, -100, -6, -110, 16, 0, -28, 0],
}
const CLIP := {"blast": "cast", "laser": "block", "kame_fire": "cast", "kame_charge": "charge",
	"powerup": "charge", "bomb_charge": "raise", "bomb_throw": "cast"}

func _target(p) -> Array:
	var name := "idle"
	if p.state in ["hitstun", "launched", "down"]:
		name = "hurt"
	elif p.blocking or p.state == "blockstun":
		name = "block"
	elif p.move != "":
		name = CLIP.get(p.move, p.move)
	var pose: Array = POSES.get(name, POSES.idle).duplicate()
	if name == "idle":
		var step := sin(p.walk) * 20.0 if p.vx != 0.0 else 0.0
		pose[1] += sin(sim.tick * 0.08) * 2.0
		pose[8] += step
		pose[10] -= step
	return pose

func _effects() -> void:
	shake *= 0.85
	for i in 2:
		var p = sim.fighters[i]
		var goal := _target(p)
		if shown[i].is_empty():
			shown[i] = {"p": goal}
		for j in 12:
			shown[i].p[j] = lerpf(shown[i].p[j], goal[j], 0.45)
		var lost: int = last_hp[i] - p.hp
		if lost > 0:
			shake = minf(18.0, 3.0 + lost * 0.8)
			for n in 8 + lost:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
				sparks.append({"at": Vector2(p.x, Sim.FLOOR - p.y - 75), "v": v, "life": 18})
		last_hp[i] = p.hp
	for ev in sim.events:
		if ev.type == "hit" and ev.get("parried", false):
			var at := Vector2(ev.x, Sim.FLOOR - ev.y)
			rings.append({"at": at, "life": 14})
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)
				sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			shake = maxf(shake, 4.0)
	for q in sparks:
		q.at += q.v
		q.v *= 0.88
		q.life -= 1
	sparks = sparks.filter(func(q): return q.life > 0)
	for r in rings:
		r.life -= 1
	rings = rings.filter(func(r): return r.life > 0)

func _draw() -> void:
	draw_set_transform(Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake)
	# Night sky in bands, moon, hills, ground.
	for n in 14:
		draw_rect(Rect2(-20, n * 32 - 20, 940, 53), Color("0b0d26").lerp(Color("7a3b69"), n / 13.0))
	draw_circle(Vector2(720, 110), 46, Color("ffe9b0"))
	for n in 6:
		draw_circle(Vector2(n * 190 - 30, 520), 170, Color("1c1638"))
	draw_rect(Rect2(-20, Sim.FLOOR, 940, 140), Color("141024"))
	draw_line(Vector2(-20, Sim.FLOOR), Vector2(920, Sim.FLOOR), Color("ff9e64"), 3)
	for i in 2:
		_fighter(i)
	_world_fx()
	for q in sparks:
		var c := Color(0.6, 0.95, 1.0, q.life / 14.0) if q.get("cool", false) else Color(1.0, 0.85, 0.3, q.life / 18.0)
		draw_line(q.at, q.at - q.v * 2.5, c, 3)
	for r in rings:
		var k: float = 1.0 - r.life / 14.0
		draw_arc(r.at, 12.0 + k * 40.0, 0.0, TAU, 32, Color(0.7, 1.0, 1.0, 1.0 - k), 3.0)
	draw_set_transform(Vector2.ZERO)
	_hud()

func _glow(at: Vector2, r: float, color: Color) -> void:
	r *= 1.0 + 0.12 * sin(sim.tick * 0.7)
	for n in 4:
		draw_circle(at, r * (2.0 - n * 0.35), Color(color, 0.12 + n * 0.1))
	draw_circle(at, r * 0.55, Color.WHITE)

func _bend(a: Vector2, b: Vector2, side: float) -> PackedVector2Array:
	var d := b - a
	var mid := a + d * 0.5 + d.orthogonal().normalized() * side * maxf(0.0, 26.0 - d.length() * 0.3)
	return PackedVector2Array([a, mid, b])

func _fighter(i: int) -> void:
	var p = sim.fighters[i]
	if shown[i].is_empty():
		return
	var q: Array = shown[i].p
	var base := Vector2(p.x, Sim.FLOOR - p.y)
	var at := func(j: int) -> Vector2: return base + Vector2(q[j] * p.face, q[j + 1])
	var color: Color = [Color("4cc9ff"), Color("ff5d73")][i]
	var neck: Vector2 = at.call(0)
	var hip: Vector2 = at.call(2)
	draw_circle(Vector2(p.x, Sim.FLOOR + 8), 22, Color(0, 0, 0, 0.3))
	if p.state in ["down", "getup"]:
		neck = base + Vector2(-46 * p.face, -12)
		hip = base + Vector2(0, -12)
	var limbs := [_bend(neck, at.call(6), -p.face), _bend(hip, at.call(10), p.face),
		PackedVector2Array([neck, hip]), _bend(neck, at.call(4), -p.face), _bend(hip, at.call(8), p.face)]
	if p.move in ["powerup", "kame_charge", "bomb_charge"]:
		_glow((neck + hip) * 0.5, 26, Color("ffd23f"))
	# Dark outline first, then the colour.
	for pass_no in 2:
		for n in limbs.size():
			var c := Color("0a0814") if pass_no == 0 else (color.darkened(0.35) if n < 2 else color)
			draw_polyline(limbs[n], c, 14.0 if pass_no == 0 else 8.0, true)
		var head := neck + Vector2(4 * p.face, -16)
		draw_circle(head, 18 if pass_no == 0 else 15, Color("0a0814") if pass_no == 0 else color)
	draw_line(neck + Vector2(8 * p.face, -20), neck + Vector2(17 * p.face, -18), Color.WHITE, 4)
	if p.state == "attack":
		var tip: Vector2 = at.call(8 if p.move in ["kick", "roundhouse", "sweep", "axe", "air_kick"] else 4)
		if p.move == "spin":
			tip = at.call(10)
		elif p.move == "cross" or p.move == "uppercut":
			tip = at.call(6)
		_glow(tip, 7, color)

func _world_fx() -> void:
	for p in sim.fighters:
		var hands := Vector2(p.x + p.face * 52, Sim.FLOOR - p.y - 68)
		if p.move == "kame_charge":
			_glow(hands - Vector2(p.face * 84, -18), 8 + 18 * p.charge, Color("38b6ff"))
		elif p.move == "kame_fire":
			var end := hands + Vector2(p.face * minf(p.t * 25.0, 900.0), 0)
			var w: float = 30 + 30 * p.charge + 5 * sin(sim.tick)
			draw_line(hands, end, Color(0.2, 0.6, 1.0, 0.35), w * 1.7)
			draw_line(hands, end, Color("38b6ff"), w)
			draw_line(hands, end, Color.WHITE, w * 0.45)
			_glow(hands, w * 0.5, Color("38b6ff"))
			_glow(end, w * 0.6, Color("38b6ff"))
	for b in sim.projectiles:
		var at := Vector2(b.x, Sim.FLOOR - b.y)
		var tail := at - Vector2(b.vx * 6.0, 0)
		var c: Color = [Color("38b6ff"), Color("ff4d6d")][b.owner]
		draw_colored_polygon(PackedVector2Array([at + Vector2(0, -12), tail, at + Vector2(0, 12)]), Color(c, 0.6))
		_glow(at, 12, c)
	if not sim.laser.is_empty():
		var a := Vector2(sim.laser.a.x, Sim.FLOOR - sim.laser.a.y)
		var b := Vector2(sim.laser.b.x, Sim.FLOOR - sim.laser.b.y)
		draw_line(a, b, Color(1, 0.1, 0.1, 0.4), 14)
		draw_line(a, b, Color("fff0f0"), 4)
	if not sim.bomb.is_empty():
		_glow(Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 48, Color("5ad1ff"))
	for p in sim.fighters:
		if p.move == "bomb_charge":
			_glow(Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, Color("5ad1ff"))
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		sim.boom.ttl -= 1
		_glow(Vector2(sim.boom.x, Sim.FLOOR - 30), 6.0 * (20 - sim.boom.ttl), Color("5ad1ff"))

func _hud() -> void:
	for i in 2:
		var p = sim.fighters[i]
		var x := 510.0 if i == 1 else 20.0
		var color: Color = [Color("4cc9ff"), Color("ff5d73")][i]
		draw_rect(Rect2(x - 3, 17, 376, 40), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x, 20, 3.7 * p.hp, 20), color)
		draw_rect(Rect2(x, 44, 3.7 * p.ki, 9), Color("ffd23f"))
		if p.combo > 1 and sim.fighters[1 - i].state in ["hitstun", "launched"]:
			_text("%d HIT COMBO" % p.combo, x, 95, 28, Color("ffd23f"), 370)
	_text("A D W S, F G H          P: CPU   R: restart          Arrows, K L ;", 0, 505, 13, Color.WHITE, 900)
	if sim.winner != "":
		_text("K.O.  " + sim.winner + "!  Press R", 0, 200, 46, Color("ffd23f"), 900)

func _text(text: String, x: float, y: float, size: int, color: Color, width: float) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)
