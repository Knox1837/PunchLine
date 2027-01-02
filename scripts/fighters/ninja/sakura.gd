extends RefCounted
## The Ninja's sakura: the petals, and the volley's shuriken and ribbons.
## Drawing only.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const Weapons := Screen.Weapons
const STEEL := Screen.STEEL
const Props := preload("res://scripts/view/props.gd")

const PETAL := Color("ff9ec4")

## Moves the petals on, and sheds more from whatever is flying or has just struck.
static func effects(game: Screen) -> void:
	for q in game.petals:
		q.v.x *= 0.92
		q.v.y = lerpf(q.v.y, 1.1, 0.08)
		q.at += q.v + Vector2(sin(q.turn) * 0.7, 0.0)
		q.at.y = minf(q.at.y, Sim.FLOOR - 2.0)   # they come to rest on the floor
		q.turn += q.spin
		q.life -= 1
	game.petals = game.petals.filter(func(q): return q.life > 0)
	for b in game.sim.thrown:
		if b.kind != "volley":
			continue
		var spots := Weapons.blades(b, true)
		for n in range(1, spots.size()):
			if (game.sim.tick + n) % 2 == 0:
				_shed(game, Vector2(spots[n].x, Sim.FLOOR - spots[n].y), Vector2(signf(b.vx) * 1.5, randf_range(-0.8, 0.4)), 30)
	for ev in game.sim.events:
		if ev.type == "weapon_hit" and ev.get("kind", "") == "volley":
			_burst(game, Vector2(ev.x - ev.dir * 12.0, Sim.FLOOR - ev.y))


static func _shed(game: Screen, at: Vector2, v: Vector2, life: int) -> void:
	game.petals.append({"at": at, "v": v, "life": life, "turn": randf() * TAU, "spin": randf_range(0.12, 0.3)})

static func _burst(game: Screen, at: Vector2) -> void:
	for n in 28:
		_shed(game, at, Vector2.from_angle(n * TAU / 28.0) * randf_range(3.0, 9.0), 44)


static func petals(game: Screen) -> void:
	for q in game.petals:
		petal(game, q.at, q.turn, minf(1.0, q.life / 18.0))

## One petal, turning so that it shows its edge now and then.
static func petal(game: Screen, at: Vector2, a: float, alpha: float, size := 1.0) -> void:
	var wide: float = 0.35 + 0.65 * absf(cos(a * 1.7))
	var pts := PackedVector2Array()
	for v in [Vector2(-6, 0), Vector2(-1, -4), Vector2(5, -3), Vector2(3, 0), Vector2(5, 3), Vector2(-1, 4)]:
		pts.append(at + (Vector2(v.x, v.y * wide) * size).rotated(a))
	game.draw_colored_polygon(pts, Color(PETAL.lerp(Color.WHITE, 0.35 * (1.0 - wide)), alpha))

static func shuriken(game: Screen, at: Vector2, a: float, s := 1.0) -> void:
	var pts := PackedVector2Array()
	for n in 8:
		pts.append(at + Vector2.from_angle(a + n * TAU / 8.0) * (10.0 if n % 2 == 0 else 3.0) * s)
	game.draw_colored_polygon(pts, STEEL)
	pts.append(pts[0])
	game.draw_polyline(pts, Color("3a3340"), 1.5)
	game.draw_circle(at, 2.0 * s, Color("3a3340"))

## The four shuriken fanned behind the kunai in the throwing hand.
static func fan(game: Screen, grip: Vector2, face: int) -> void:
	for n in 4:
		shuriken(game, grip + Vector2(-face * 6.0, 0.0) + Vector2.from_angle(-PI * 0.5 - face * (0.5 + n * 0.5)) * 13.0, n * 0.4, 0.8)


## The volley in flight. The far half of the spiral is drawn behind the kunai and
## dimmer, the near half in front of it.
static func volley(game: Screen, b: Dictionary) -> void:
	var dir: float = signf(b.vx)
	var paths: Array = []   # per blade, newest point first
	for n in Weapons.VOLLEY.size():
		paths.append(PackedVector2Array())
	for k in 15:
		var was := b.duplicate()
		was.age = b.age - k * 0.5
		was.x = b.x - b.vx * k * 0.5
		var spots := Weapons.blades(was, true)
		for n in spots.size():
			paths[n].append(Vector2(spots[n].x, Sim.FLOOR - spots[n].y))
	var fade: float = minf(1.0, b.age / 4.0)
	for near in [false, true]:
		for n in range(1, Weapons.VOLLEY.size()):
			var depth: float = cos(Weapons.spin(b, Weapons.VOLLEY[n]))
			if (depth >= 0.0) != near or paths[n].is_empty():
				continue
			var path: PackedVector2Array = paths[n]
			for s in range(1, path.size()):
				var tail: float = 1.0 - s / float(path.size())
				game.draw_line(path[s - 1], path[s], Color(PETAL, fade * tail * (0.9 if near else 0.4)), fade * tail * (5.0 if near else 3.0) + 0.5)
			game.draw_circle(path[0], 11.0 + 3.0 * depth, Color(PETAL, 0.22 if near else 0.1))
			shuriken(game, path[0], b.age * 0.6 * dir + n, 1.3 + 0.3 * depth)
		if not near:
			var at := Vector2(b.x, Sim.FLOOR - b.base)
			var length: float = minf(110.0, b.age * Weapons.VOLLEY_SPEED)
			var d := Vector2(dir, 0.0)
			game.draw_line(at - d * length, at - d * 14.0, Color(PETAL, 0.35), 9.0)
			game.draw_line(at - d * length * 0.8, at - d * 14.0, Color(1, 1, 1, 0.8), 2.5)
			Props.kunai(game, at, d, 1.6)
