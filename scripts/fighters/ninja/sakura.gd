extends RefCounted
## The Ninja's sakura: the petals, the volley's shuriken and ribbons, and the
## Petal Rain's cutscene, floor mark and falling blades. Drawing only.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const Anim := Screen.Anim
const Weapons := Screen.Weapons
const Ninja := Screen.Ninja
const STEEL := Screen.STEEL
const Props := preload("res://scripts/view/props.gd")
const Figure := preload("res://scripts/view/figure.gd")

const PETAL := Color("ff9ec4")
const DUSK := Color("1a0a24")

const FALLING := 18    # blades seen in one Petal Rain
const DROP := 10       # ticks each takes to come down
# The cutscene's silhouette, every joint by hand: knee tucked, one arm out at the
# foe, the other cocked back with the kunai. Facing right, as in anim_data.gd.
const THROW := {
	"neck": Vector2(10, -82), "hip": Vector2(-6, -46),
	"ne": Vector2(-20, -84), "nh": Vector2(-30, -118), "fe": Vector2(34, -76), "fh": Vector2(56, -60),
	"nk": Vector2(24, -50), "nf": Vector2(12, -18), "fk": Vector2(-24, -20), "ff": Vector2(-54, -22),
}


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
	if game.sim.freeze == 0:
		for r in game.sim.rains:
			for n in FALLING:
				if r.t == _lands(n):
					for k in 3:
						_shed(game, Vector2(_mark_x(r, n), Sim.FLOOR - 4.0), Vector2(randf_range(-3.0, 3.0), randf_range(-5.0, -1.5)), 40)
	for ev in game.sim.events:
		if ev.type == "weapon_hit" and ev.get("kind", "") == "volley":
			_burst(game, Vector2(ev.x - ev.dir * 12.0, Sim.FLOOR - ev.y))
		elif ev.type == "rain_hit":
			_burst(game, Vector2(ev.x, Sim.FLOOR - ev.y - 70.0), 28 if ev.final else 8)

static func _shed(game: Screen, at: Vector2, v: Vector2, life: int) -> void:
	game.petals.append({"at": at, "v": v, "life": life, "turn": randf() * TAU, "spin": randf_range(0.12, 0.3)})

static func _burst(game: Screen, at: Vector2, count := 28) -> void:
	for n in count:
		_shed(game, at, Vector2.from_angle(n * TAU / count) * randf_range(3.0, 9.0), 44)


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


## The burst overhead: a ring of blades and petals round a bright centre, with
## the Ninja black against it, about to throw.
static func cut(game: Screen) -> void:
	var i: int = game.sim.cine.owner
	var p = game.sim.fighters[i]
	var t: int = game.sim.cine.t
	var k := t / float(game.sim.cine.len)
	var open := 1.0 - pow(1.0 - k, 3.0)   # fast out, then drifting
	var mid := Vector2(450.0, 262.0)
	game.draw_set_transform(Vector2.ZERO)
	game.draw_rect(Rect2(0, 0, 900, 520), DUSK)
	for n in 24:
		var a := n * TAU / 24.0 + t * 0.02
		game.draw_colored_polygon(PackedVector2Array([mid, mid + Vector2.from_angle(a - 0.05) * 700.0, mid + Vector2.from_angle(a + 0.05) * 700.0]), Color(PETAL, 0.14))
	for n in 6:
		game.draw_circle(mid, (200.0 - n * 26.0) * (0.5 + 0.5 * open), Color(1.0, 0.72, 0.86, 0.17))
	game.draw_circle(mid, 84.0 * (0.5 + 0.5 * open), Color(1.0, 0.95, 0.97, 0.96))
	var ring := lerpf(50.0, 185.0, open)
	for n in 14:
		var d := Vector2.from_angle(n * TAU / 14.0 + t * 0.035)
		game.draw_line(mid + d * ring * 0.55, mid + d * (ring - 30.0), Color(1, 1, 1, 0.45), 2.0)
		Props.kunai(game, mid + d * ring, d, 2.0)
	for n in 42:
		var a := n * TAU / 42.0 - t * 0.03
		var r := ring * (0.78 + 0.17 * (n % 4))
		petal(game, mid + Vector2.from_angle(a) * r, a * 3.0 + t * 0.25, 1.0, 1.6 + 0.5 * (n % 3))
	var figure := Anim.new()
	figure.bones = THROW
	figure.bow = 0.2   # chin down, on the foe below
	figure.silhouette = true
	var size := 2.15 + 0.2 * k
	var on_stage := func(v: Vector2) -> Vector2: return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)
	var held: Vector2 = on_stage.call(THROW.neck.lerp(THROW.hip, 0.6))
	game.draw_set_transform_matrix(Transform2D(0.0, Vector2(size, size), 0.0, mid - held * size))
	Figure.body(game, p, figure, DUSK, 1.0, false)
	game.draw_set_transform(Vector2.ZERO)
	# Three kunai fanned between the fingers, edged in dark to stand off the ring.
	var grip: Vector2 = mid + (on_stage.call(THROW.nh) - held) * size
	for n in 3:
		var d := Vector2(-p.face, -0.45).normalized().rotated((n - 1) * 0.55)
		var at := grip + d * 40.0
		var side := d.orthogonal()
		game.draw_line(grip, at, DUSK, 12.0)
		game.draw_colored_polygon(PackedVector2Array([at + side * 15.0, at + d * 44.0, at - side * 15.0, at - d * 9.0]), DUSK)
		Props.kunai(game, at, d, 2.2)
	game.draw_circle(grip, 12.0, DUSK)
	var bar := 60.0 * minf(1.0, t / 5.0)
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	if t > 6:
		var grow := 1.0 + maxf(0.0, (12 - t) / 10.0)
		game._text("PETAL RAIN", 0, 500, int(40 * grow), PETAL, 900)
	if t < 5:
		game.draw_rect(Rect2(0, 0, 900, 520), Color(1, 1, 1, 1.0 - t / 5.0))


## The mark on the floor where the blades will land. It stays where it was put.
static func warning(game: Screen) -> void:
	for r in game.sim.rains:
		var k: float = minf(1.0, float(r.t) / Ninja.RAIN_WARN)
		var pulse: float = 0.5 + 0.5 * sin(r.t * (0.25 + 0.5 * k))
		var fade: float = minf(1.0, (Ninja.RAIN_WARN + Ninja.RAIN_FALL - r.t) / 8.0)
		var left := Vector2(r.x - Ninja.RAIN_REACH, Sim.FLOOR)
		var wide: float = Ninja.RAIN_REACH * 2.0
		for n in 5:
			game.draw_rect(Rect2(left.x, Sim.FLOOR - 40.0 * (n + 1), wide, 40.0 * (n + 1)), Color(PETAL, (0.012 + 0.024 * k * pulse) * fade))
		game.draw_rect(Rect2(left, Vector2(wide, 13.0)), Color(PETAL, (0.4 + 0.5 * pulse) * fade))
		game.draw_line(left, left + Vector2(wide, 0.0), Color(1.0, 0.92, 0.96, (0.6 + 0.4 * pulse) * fade), 4.0)
		# Posts at the two ends: past them is safe.
		for end in [left, left + Vector2(wide, 0.0)]:
			game.draw_line(end, end - Vector2(0.0, 26.0), Color(1.0, 0.92, 0.96, 0.8 * fade), 3.0)


## The blades coming down: each curves out from under the burst and sticks.
static func rain(game: Screen) -> void:
	for r in game.sim.rains:
		_strikes(game, r)
		for n in FALLING:
			var lands := _lands(n)
			var u: float = 1.0 - (lands - r.t) / float(DROP)
			if u <= 0.0:
				continue
			var x := _mark_x(r, n)
			var end := Vector2(x, Sim.FLOOR - 10.0)
			if u >= 1.0:
				Props.kunai(game, end + Vector2(0.0, -4.0), Vector2((x - r.x) * 0.002, 1.0).normalized(), 1.2)
				continue
			var start := Vector2(r.x + (x - r.x) * 0.15, Sim.FLOOR - 450.0)
			var bow := Vector2(x + (x - r.x) * 0.7, Sim.FLOOR - 310.0)
			var pts := PackedVector2Array()
			for s in 9:
				var v: float = maxf(0.0, u - s * 0.07)
				pts.append(start.lerp(bow, v).lerp(bow.lerp(end, v), v))
			for s in range(1, pts.size()):
				var tail: float = 1.0 - s / float(pts.size())
				game.draw_line(pts[s - 1], pts[s], Color(PETAL, 0.75 * tail), 8.0 * tail + 1.0)
				game.draw_line(pts[s - 1], pts[s], Color(1, 1, 1, 0.8 * tail), 2.0 * tail)
			Props.kunai(game, pts[0], (pts[0] - pts[1]).normalized(), 1.4)

## The blades that find the foe while it is under them, each timed to a cut.
static func _strikes(game: Screen, r: Dictionary) -> void:
	var foe = game.sim.fighters[1 - r.owner]
	if r.done or absf(foe.x - r.x) > Ninja.RAIN_REACH or foe.invulnerable():
		return
	var chest := Vector2(foe.x, Sim.FLOOR - foe.y - 70.0)
	var first: int = Ninja.RAIN_WARN + Ninja.RAIN_LAND
	var last: int = Ninja.RAIN_WARN + Ninja.RAIN_LAST
	var cuts: Array = range(first, last, Ninja.RAIN_PECK) + [last]
	for n in cuts.size():
		var wait: int = cuts[n] - r.t
		if wait < 0 or wait > 5:
			continue
		# One blade for each cut, three for the last, from one side and the other.
		for k in (3 if cuts[n] == last else 1):
			var d := Vector2((0.35 if (n + k) % 2 == 0 else -0.35) + (k - 1 if cuts[n] == last else 0) * 0.2, 1.0).normalized()
			var at: Vector2 = chest - d * (wait * 55.0 + 16.0)
			game.draw_line(at - d * 90.0, at, Color(PETAL, 0.6), 7.0)
			game.draw_line(at - d * 60.0, at, Color(1, 1, 1, 0.8), 2.0)
			Props.kunai(game, at, d, 1.5)

## The tick of a rain on which blade n reaches the floor.
static func _lands(n: int) -> int:
	return Ninja.RAIN_WARN + Ninja.RAIN_LAND + (n * 7 % FALLING) * (Ninja.RAIN_FALL - Ninja.RAIN_LAND - 4) / (FALLING - 1)

static func _mark_x(r: Dictionary, n: int) -> float:
	return r.x + (fposmod(n * 0.6180339 + 0.1, 1.0) * 2.0 - 1.0) * Ninja.RAIN_REACH * 0.95
