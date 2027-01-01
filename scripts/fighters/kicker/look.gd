extends RefCounted
## What only the Kicker wears and leaves behind: shoes, hair, mirror and the wind of his moves.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const Anim := Screen.Anim
const Moves := Screen.Moves
const Figure := preload("res://scripts/view/figure.gd")

const KICK_GOLD := Color("ffd23f")
const KICK_HAIR := Color("a24a2c")
const KICK_INK := Color("0a0814")


## Ricochet's push off thin air: rings draw in while he coils, then burst.
static func draw_wind(game: Screen, p) -> void:
	if p.state == "power" and p.move == "rico_back" and p.rico_cling > 0:
		var k: float = p.rico_cling / float(p.RICO_CLING)
		var at := Vector2(p.x - p.face * 22.0, Sim.FLOOR - p.y - 45.0)
		for n in 3:
			var q := fposmod(k * 2.0 + n / 3.0, 1.0)
			wind_ring(game, at, 100.0 * (1.0 - q) + 14.0, Color(0.75, 0.95, 1.0, q), 2.0 + 4.0 * k)
	elif p.state == "attack" and p.move == "ricochet" and p.t < 24:
		var k: float = p.t / 24.0
		var at := Vector2(p.rico_from.x - p.face * 22.0, Sim.FLOOR - p.rico_from.y - 45.0)
		for n in 3:
			var r: float = 30.0 + (150.0 - n * 40.0) * sqrt(k)
			wind_ring(game, at + Vector2(p.face * n * 40.0 * k, 0.0), r, Color(0.85, 0.97, 1.0, 1.0 - k), 12.0 * (1.0 - k) + 1.0)
		for n in 9:
			var d := Vector2.from_angle(PI * (0.6 + n * 0.1))   # streaks thrown backwards
			d.x *= p.face
			game.draw_line(at + d * (40.0 + 150.0 * k), at + d * (80.0 + 170.0 * k), Color(1, 1, 1, 1.0 - k), 3.0)


## A circle seen almost edge on, facing along the stage.
static func wind_ring(game: Screen, at: Vector2, r: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for n in 33:
		var a := n * TAU / 32.0
		pts.append(at + Vector2(cos(a) * r * 0.35, sin(a) * r))
	game.draw_polyline(pts, color, width)


## The huge crescent a dropping heel paints.
static func crescent(game: Screen, p) -> void:
	if p.state != "attack" or p.move != "guillotine":
		return
	var ph: float = Anim.phase(Moves.MOVES[p.move], p.t)
	if ph < 0.75 or ph > 2.0:
		return
	var at := Vector2(p.x, Sim.FLOOR - p.y - 55.0)
	var from := -PI * 0.65 if p.face > 0 else -PI * 0.35
	var to := PI * 0.2 if p.face > 0 else -PI * 1.2
	var fade: float = 1.0 - maxf(0.0, ph - 1.0) * 0.7
	game.draw_arc(at, 92.0, from, to, 24, Color(Color("ff8a3d"), 0.5 * fade), 22.0, true)
	game.draw_arc(at, 98.0, from, to, 24, Color(Color("ffd23f"), 0.9 * fade), 8.0, true)


## A gold shoe on the end of a leg: flat on the floor, or pointed along a kick.
static func shoe(game: Screen, leg: PackedVector2Array, face: float, ground: float, color: Color, toe := Vector2.ZERO) -> void:
	var foot: Vector2 = leg[-1]
	var shin: Vector2 = foot - leg[-2]
	# A back foot on the ground still points its toes forward.
	var planted := foot.y >= ground - 2.0 and shin.x * face < 0.0
	var dir := Vector2(face, 0.0) if planted or absf(shin.x) < absf(shin.y) else shin.normalized()
	if toe != Vector2.ZERO:   # turning over: the way the toes point is given
		dir = Vector2(toe.x * face, toe.y)
	var pts := PackedVector2Array([foot - dir * 3.0, foot + dir * 11.0])
	Figure.stroke(game, pts, Color(KICK_INK, color.a), 15.0)
	Figure.stroke(game, pts, color, 9.0)


static func hair(game: Screen, head: Vector2, face: float, tilt: float, alpha: float, color := KICK_HAIR) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(13, -7), Vector2(17, -17), Vector2(5, -21), Vector2(-8, -20), Vector2(-23, -13), Vector2(-16, -10), Vector2(-21, 1), Vector2(-13, -2), Vector2(-9, -9), Vector2(3, -10)]:
		var r: Vector2 = v.rotated(tilt)
		pts.append(head + Vector2(r.x * face, r.y))
	game.draw_colored_polygon(pts, Color(color, alpha))
	pts.append(pts[0])
	game.draw_polyline(pts, Color(KICK_INK, alpha), 2.5, true)


## The Kicker's round hand mirror, held at `hand`. `angle` spins it about the
## middle of the glass, where he looks back out of it in `tint`, and `size`
## shrinks it about the same point when it is far away.
static func mirror(game: Screen, hand: Vector2, face: float, angle: float, tint: Color, size := 1.0) -> void:
	var middle := Vector2(3.0, -19.0)
	var at := func(x: float, y: float) -> Vector2:
		var v := (Vector2(x, y) - middle).rotated(angle) * size + middle
		return hand + Vector2(v.x * face, v.y)
	var grip := PackedVector2Array([at.call(0, 6), at.call(2.5, -4)])
	Figure.stroke(game, grip, KICK_INK, 9.0 * size)
	Figure.stroke(game, grip, KICK_GOLD, 5.0 * size)
	for knob in [[at.call(0, 7), 3.5], [at.call(2.5, -4), 3.5], [at.call(3, -35), 3.0]]:
		game.draw_circle(knob[0], (knob[1] + 1.8) * size, KICK_INK)
		game.draw_circle(knob[0], knob[1] * size, KICK_GOLD)
	var c: Vector2 = at.call(3, -19)
	Figure.oval(game, c, 13.5 * size, 16.5 * size, KICK_INK)
	Figure.oval(game, c, 12.0 * size, 15.0 * size, KICK_GOLD)
	Figure.oval(game, c, 9.5 * size, 12.5 * size, KICK_GOLD.darkened(0.35))
	Figure.oval(game, c, 8.5 * size, 11.5 * size, Color("a9cfe6"))
	var h := c + Vector2(-0.5 * face, 2.0) * size
	game.draw_circle(h, 4.8 * size, tint.lightened(0.15))
	var tuft := [Vector2(-5, -2), Vector2(-2, -7), Vector2(5, -6), Vector2(3, -3)]
	game.draw_colored_polygon(PackedVector2Array(tuft.map(func(v): return h + Vector2(v.x * face, v.y) * size)), KICK_HAIR)
	game.draw_line(h + Vector2(-3 * face, 0) * size, h + Vector2(-0.5 * face, 0) * size, Color.WHITE, 1.5 * size)
	game.draw_line(c + Vector2(-5.5, -1.7) * size, c + Vector2(-0.9, -8.3) * size, Color(1, 1, 1, 0.9), 1.5 * size, true)
