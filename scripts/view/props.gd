extends RefCounted
## Small things drawn in the world: weapons, balls of energy, smoke, trails and hit flashes.

const Screen := preload("res://scripts/view/screen.gd")
const STEEL := Screen.STEEL
const Anim := Screen.Anim
const Sim := Screen.Sim


static func snowball(game: Screen, at: Vector2, v := Vector2.ZERO) -> void:
	for n in 3:
		game.draw_circle(at - v * (n + 1) * 0.8, 6.0 - n * 1.5, Color(1, 1, 1, 0.3 - n * 0.08))
	game.draw_circle(at, 9.0, Color("9fc6e6"))
	game.draw_circle(at + Vector2(-1.5, -1.5), 7.0, Color.WHITE)


## The Rasengan: a spinning ball of chakra, r across its core.
static func rasengan(game: Screen, at: Vector2, r: float) -> void:
	game.draw_circle(at, r * 1.6, Color(0.3, 0.65, 1.0, 0.25))
	game.draw_circle(at, r, Color("4cb4ff"))
	game.draw_circle(at, r * 0.5, Color(1, 1, 1, 0.9))
	for n in 3:
		var turn: float = game.sim.tick * 0.55 + n * TAU / 3.0
		game.draw_arc(at, r * (0.7 + 0.3 * n), turn, turn + 2.2, 12, Color(0.85, 0.96, 1.0, 0.9), 1.5)


## A kunai with its point along d: ring, wrapped grip, leaf blade.
static func kunai(game: Screen, at: Vector2, d: Vector2, s := 1.0) -> void:
	var n := d.orthogonal() * s
	d *= s
	game.draw_line(at - d * 12.0, at, Color("3a3340"), 4.0 * s)
	game.draw_arc(at - d * 15.0, 3.5 * s, 0.0, TAU, 12, STEEL, 1.5 * s)
	game.draw_colored_polygon(PackedVector2Array([at + n * 4.5, at + d * 16.0, at - n * 4.5, at - d * 2.0]), STEEL)
	game.draw_line(at - d, at + d * 15.0, Color.WHITE, 1.0)


## A katana from the hand that holds it to its point: wrapped grip, guard, blade.
static func katana(game: Screen, hand: Vector2, point: Vector2, alpha := 1.0) -> void:
	var d := (point - hand).normalized()
	var n := d.orthogonal()
	game.draw_line(hand - d * 12.0, hand + d * 5.0, Color(Color("3a3340"), alpha), 5.0)
	game.draw_line(hand + d * 5.0 - n * 5.0, hand + d * 5.0 + n * 5.0, Color(Color("d9b24a"), alpha), 3.0)
	game.draw_line(hand + d * 6.0, point, Color(Color("0a0814"), alpha), 6.0)
	game.draw_line(hand + d * 6.0, point, Color(STEEL, alpha), 3.5)
	game.draw_line(hand + d * 8.0, point - d * 3.0, Color(1, 1, 1, alpha), 1.0)


## The scabbard, from its mouth back along d.
static func scabbard(game: Screen, mouth: Vector2, d: Vector2, alpha := 1.0) -> void:
	var end := mouth + d * Anim.SCABBARD
	game.draw_line(mouth, end, Color(Color("0a0814"), alpha), 10.0)
	game.draw_line(mouth + d, end - d, Color(Color("3a3340"), alpha), 6.0)
	game.draw_line(mouth + d, mouth + d * 5.0, Color(Color("d9b24a"), alpha), 6.0)


## Smoke where a Ninja or its clone appears or vanishes.
static func smoke(game: Screen, at: Vector2) -> void:
	for n in 10:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.5, 3.0) + Vector2(0, -0.8)
		game.puffs.append({"at": at + v * 5.0, "v": v, "life": 26, "r": randf_range(10.0, 20.0)})


static func glow(game: Screen, at: Vector2, r: float, color: Color) -> void:
	r *= 1.0 + 0.12 * sin(game.sim.tick * 0.7)
	for n in 4:
		game.draw_circle(at, r * (2.0 - n * 0.35), Color(color, 0.12 + n * 0.1))
	game.draw_circle(at, r * 0.55, Color.WHITE)


static func trail(game: Screen, pts: Array, color: Color) -> void:
	for n in range(1, pts.size()):
		if pts[n].id != pts[n - 1].id:
			continue
		var k: float = float(n) / pts.size() * pts[n].life / Anim.TRAIL_LIFE
		if pts[n].has("inner"):
			# A blade sweeps a crescent: bright where its point passed, fading toward the hilt.
			var edge := Color(color.lerp(Color.WHITE, 0.5), 0.8 * k)
			var none := Color(color, 0.0)
			game.draw_primitive(PackedVector2Array([pts[n - 1].inner, pts[n - 1].at, pts[n].at, pts[n].inner]), PackedColorArray([none, edge, edge, none]), PackedVector2Array())
			game.draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.9 * k), 3.0 * k + 1.0)
			continue
		game.draw_line(pts[n - 1].at, pts[n].at, Color(color, 0.45 * k), 20.0 * k + 2.0)
		game.draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.7 * k), 7.0 * k + 1.0)


static func draw_impact(game: Screen, m: Dictionary) -> void:
	var k: float = m.life / 9.0
	if m.blocked:
		var facing := PI if m.dir > 0 else 0.0
		game.draw_arc(m.at, 30.0 - 12.0 * k, facing - 1.0, facing + 1.0, 16, Color(0.7, 0.9, 1.0, k), 5.0 * k + 1.0)
		return
	if m.has("cut"):
		# A blade's hit: a streak along the cut that carries on through and thins out.
		var d: Vector2 = m.cut * 52.0 * m.size
		var n: Vector2 = m.cut.orthogonal()
		var mid: Vector2 = m.at + d * (1.0 - k) * 0.5
		mid.y = minf(mid.y, Sim.FLOOR - absf(d.y))   # it stops at the floor
		for pass_no in 2:
			var w: float = (12.0 if pass_no == 0 else 5.0) * k * m.size
			var c := Color(1.0, 0.85, 0.4, 0.7 * k) if pass_no == 0 else Color(1, 1, 1, k)
			game.draw_primitive(PackedVector2Array([mid - d, mid + n * w, mid + d, mid - n * w]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		return
	for n in 8:
		var spoke: Vector2 = Vector2.from_angle(n * TAU / 8.0 + 0.2) * m.size
		var length := 34.0 if n % 2 == 0 else 20.0
		game.draw_line(m.at + spoke * length * (1.0 - k), m.at + spoke * length, Color(1.0, 0.85, 0.4, k), 6.0 * k + 1.0)
	game.draw_circle(m.at, 15.0 * k * m.size, Color(1, 1, 1, k))
