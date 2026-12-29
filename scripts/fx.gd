extends RefCounted
## Ki power visuals. Drawing only: call from a CanvasItem's _draw().
## Flicker comes from _noise(), so a given tick always looks the same.

const KI := Color("38b6ff")
const SPIRIT := Color("5ad1ff")

static func _noise(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

static func _bolt(ci: CanvasItem, a: Vector2, b: Vector2, jag: float, seed_n: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array([a])
	var side := (b - a).orthogonal().normalized()
	var steps := maxi(3, int(a.distance_to(b) / 18.0))
	for n in range(1, steps):
		pts.append(a.lerp(b, float(n) / steps) + side * (_noise(seed_n + n * 7.3) - 0.5) * jag)
	pts.append(b)
	ci.draw_polyline(pts, Color(color, color.a * 0.4), width * 3.0)
	ci.draw_polyline(pts, color, width)

static func _ellipse(ci: CanvasItem, at: Vector2, rx: float, ry: float, tilt: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for n in 33:
		var a := n * TAU / 32.0
		pts.append(at + Vector2(cos(a) * rx, sin(a) * ry).rotated(tilt))
	ci.draw_polyline(pts, color, width, true)

## A closed outline with spikes of uneven length. depth limits how far it reaches below at.
static func _burst(ci: CanvasItem, at: Vector2, inner: float, outer: float, spikes: int, turn: float, seed_n: float, color: Color, depth := INF) -> void:
	var squash := minf(1.0, depth / (outer * 1.2))
	var pts := PackedVector2Array()
	for n in spikes * 2:
		var r := inner if n % 2 == 1 else outer * (0.7 + 0.5 * _noise(seed_n + n))
		var v := Vector2.from_angle(n * PI / spikes + turn) * r
		if v.y > 0.0:
			v.y *= squash
		pts.append(at + v)
	ci.draw_colored_polygon(pts, color)

## Streaks of energy falling into a point.
static func _gather(ci: CanvasItem, at: Vector2, reach: float, count: int, color: Color, tick: int) -> void:
	for n in count:
		var k := fposmod(tick * 0.06 + _noise(n * 3.1), 1.0)
		var dir := Vector2.from_angle(_noise(n * 9.7) * TAU + k)
		var r := reach * (1.0 - k)
		ci.draw_line(at + dir * r, at + dir * (r + 6.0 + 14.0 * k), Color(color, k), 2.0)

## Flying ki blast: a comet of flame with a spinning crescent shell.
static func blast(ci: CanvasItem, at: Vector2, dir: float, color: Color, tick: int) -> void:
	var r := 12.0
	for layer in [[1.35, Color(color, 0.4)], [1.0, color], [0.55, Color.WHITE]]:
		var s: float = layer[0] * r
		var pts := PackedVector2Array()
		for n in 9:
			var a := -PI / 2.0 + n * PI / 8.0
			pts.append(Vector2(cos(a), sin(a)) * s)
		# Tail tongues: only their length flickers, so the outline never crosses itself.
		var tail := [[0.8, 0.8], [3.2, 0.55], [1.5, 0.3], [4.6, 0.0], [1.5, -0.3], [3.2, -0.55], [0.8, -0.8]]
		for n in tail.size():
			var flick := 0.7 + 0.6 * _noise(tick * 1.7 + n)
			pts.append(Vector2(-tail[n][0] * flick, tail[n][1]) * s)
		for n in pts.size():
			pts[n] = at + Vector2(pts[n].x * dir, pts[n].y)
		ci.draw_colored_polygon(pts, layer[1])
	for n in 3:
		var a := tick * 0.45 * dir + n * TAU / 3.0
		ci.draw_arc(at, r * 1.8, a, a + 1.1, 8, Color(color.lightened(0.5), 0.9), 2.5, true)
	for n in 5:
		var k := fposmod(tick * 0.13 + n * 0.2, 1.0)
		var p := at + Vector2(-dir * (20.0 + 60.0 * k), (_noise(n * 5.0 + floorf(tick * 0.13 + n * 0.2)) - 0.5) * 34.0)
		ci.draw_line(p, p - Vector2(dir * 9.0, 0), Color(color.lightened(0.4), 1.0 - k), 2.0)

## Kamehameha being charged between the hands.
static func charge(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_gather(ci, at, r * 4.0, 14, Color("bdeaff"), tick)
	_burst(ci, at, r * 0.75, r * 1.7, 9, tick * 0.11, floorf(tick / 2.0), Color(KI, 0.45))
	_burst(ci, at, r * 0.6, r * 1.15, 7, -tick * 0.17, floorf(tick / 2.0) + 40.0, KI)
	for n in 2:
		_ellipse(ci, at, r * 1.6, r * 0.5, tick * 0.19 + n * PI / 2.0, Color(0.8, 0.95, 1.0, 0.8), 2.0)
	for n in 3:
		var a := _noise(floorf(tick / 3.0) + n * 11.0) * TAU
		_bolt(ci, at, at + Vector2.from_angle(a) * r * 2.4, r * 0.8, tick + n, Color(0.85, 0.97, 1.0), 1.5)
	ci.draw_circle(at, r * 0.45, Color.WHITE)

## Kamehameha beam: rippling edges, twin spiral strands and a bow-shaped head.
static func beam(ci: CanvasItem, from: Vector2, dir: float, length: float, width: float, tick: int) -> void:
	var end := from + Vector2(dir * length, 0)
	var steps := maxi(2, int(length / 20.0))
	for layer in [[0.85, Color(0.15, 0.45, 1.0, 0.35), 9.0], [0.55, KI, 6.0], [0.24, Color("e8fbff"), 3.0]]:
		var half: float = maxf(1.5, width * layer[0])
		var top := PackedVector2Array()
		var bottom := PackedVector2Array()
		for n in steps + 1:
			var k := float(n) / steps
			var x := dir * length * k
			var swell := minf(1.0, 0.45 + k * 3.0)
			var ripple: float = layer[2] * (width / 45.0)
			var up := half * swell + ripple * maxf(0.0, sin(n * 1.3 - tick * 0.9))
			var down := half * swell + ripple * maxf(0.0, sin(n * 1.7 - tick * 0.8 + 2.0))
			top.append(from + Vector2(x, -up))
			bottom.append(from + Vector2(x, down))
		bottom.reverse()
		# Rounded nose.
		for nose in [[0.6, -0.6], [0.85, 0.0], [0.6, 0.6]]:
			top.append(end + Vector2(dir * half * nose[0], half * nose[1]))
		ci.draw_colored_polygon(top + bottom, layer[1])
	for strand in 2:
		var pts := PackedVector2Array()
		for n in int(length / 8.0) + 2:
			var x := minf(n * 8.0, length)
			pts.append(from + Vector2(dir * x, sin(x * 0.045 - tick * 0.6 + strand * PI) * width * 0.65))
		ci.draw_polyline(pts, Color(0.8, 0.95, 1.0, 0.75), 3.0, true)
	for n in 4:
		var x := fposmod(tick * 17.0 + n * 225.0, 900.0)
		if x < length:
			_ellipse(ci, from + Vector2(dir * x, 0), width * 0.22, width * 0.95, 0.0, Color(0.75, 0.93, 1.0, 0.55), 2.5)
	# Head: a crescent shock front with flames thrown back off it.
	var face := 0.0 if dir > 0.0 else PI
	for n in 3:
		ci.draw_arc(end - Vector2(dir * n * 12.0, 0), width * (0.75 + n * 0.22), face - 1.25, face + 1.25, 20,
			Color(0.8, 0.96, 1.0, 0.9 - n * 0.28), 7.0 - n * 2.0, true)
	for n in 8:
		var side := 1.0 if n % 2 == 0 else -1.0
		var reach := 0.6 + _noise(tick + n * 3.0)
		var root := end + Vector2(0, side * width * 0.45)
		ci.draw_line(root, root + Vector2(-dir * 60.0, side * 30.0 * (0.3 + n / 8.0)) * reach, Color(0.6, 0.88, 1.0, 0.8), 3.0)
	_burst(ci, from, width * 0.35, width * 0.95, 8, tick * 0.3, tick, Color(KI, 0.7))
	_burst(ci, from, width * 0.2, width * 0.55, 6, -tick * 0.4, tick + 9.0, Color.WHITE)

## Laser eyes: two searing threads, crackling arcs and a burn where they land.
static func laser(ci: CanvasItem, a: Vector2, b: Vector2, ttl: int, tick: int) -> void:
	var k := clampf(ttl / 10.0, 0.0, 1.0)
	var dir := signf(b.x - a.x)
	var eye := a + Vector2(dir * 20.0, 0)
	for n in 2:
		var start := eye + Vector2(dir * n * 7.0, n * 2.0)
		var stop := b + Vector2(0, (n * 2 - 1) * 5.0)
		ci.draw_line(start, stop, Color(1.0, 0.05, 0.1, 0.3 * k), 12.0 * k + 2.0)
		ci.draw_line(start, stop, Color(1.0, 0.15, 0.15, k), 5.0 * k + 1.0, true)
		ci.draw_line(start, stop, Color(1.0, 0.92, 0.9, k), 1.5, true)
		_burst(ci, start, 2.0, 9.0 * k + 3.0, 4, tick * 0.5, tick + n, Color(1.0, 0.5, 0.45, k))
	_bolt(ci, eye, b, 22.0, tick * 1.9, Color(1.0, 0.35, 0.3, 0.8 * k), 1.5)
	_burst(ci, b, 7.0, 30.0 * k + 6.0, 9, tick * 0.4, tick, Color(1.0, 0.3, 0.1, 0.85 * k))
	_burst(ci, b, 4.0, 15.0 * k + 3.0, 6, -tick * 0.6, tick + 5.0, Color(1.0, 0.95, 0.7, k))
	for n in 6:
		var spark := Vector2.from_angle(_noise(n * 4.0 + tick) * TAU) * (18.0 + 34.0 * (1.0 - k))
		ci.draw_line(b + spark * 0.6, b + spark, Color(1.0, 0.7, 0.3, k), 2.0)

## Spirit Bomb: a churning mass with spiral currents and orbiting rings.
static func bomb(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_gather(ci, at, r * 3.2, 22, Color("d6f4ff"), tick)
	for layer in [[1.45, Color(SPIRIT, 0.18), 0.0], [1.15, Color(SPIRIT, 0.45), 2.0], [0.92, Color(0.6, 0.88, 1.0, 0.92), 4.0]]:
		var pts := PackedVector2Array()
		for n in 40:
			var a := n * TAU / 40.0
			var churn := 0.08 * sin(a * 5.0 + tick * 0.21 + layer[2]) + 0.05 * sin(a * 9.0 - tick * 0.33 + layer[2])
			pts.append(at + Vector2.from_angle(a) * r * layer[0] * (1.0 + churn))
		ci.draw_colored_polygon(pts, layer[1])
	for arm in 4:
		var pts := PackedVector2Array()
		for n in 14:
			var k := n / 13.0
			pts.append(at + Vector2.from_angle(arm * TAU / 4.0 + k * 3.4 - tick * 0.14) * r * 0.85 * k)
		ci.draw_polyline(pts, Color(1, 1, 1, 0.85), maxf(1.5, r * 0.09), true)
	for n in 2:
		var tilt := tick * (0.05 if n == 0 else -0.07) + n * 1.6
		_ellipse(ci, at, r * 1.6, r * 0.38, tilt, Color(0.85, 0.97, 1.0, 0.8), 2.0)
		ci.draw_circle(at + Vector2(cos(tick * 0.2 + n * PI) * r * 1.6, sin(tick * 0.2 + n * PI) * r * 0.38).rotated(tilt), 3.5, Color.WHITE)
	for n in 4:
		var a := _noise(floorf(tick / 3.0) + n * 13.0) * TAU
		_bolt(ci, at + Vector2.from_angle(a) * r * 0.9, at + Vector2.from_angle(a + 0.5) * r * 1.75, r * 0.45, tick + n, Color(0.9, 0.98, 1.0), 1.5)
	_burst(ci, at, r * 0.18, r * 0.5, 6, tick * 0.09, floorf(tick / 3.0), Color.WHITE)

## Spirit Bomb landing. k runs from 0 (impact) to 1 (gone); ground is where it hit.
static func explosion(ci: CanvasItem, ground: Vector2, k: float, tick: int) -> void:
	var fade := 1.0 - k
	var grow := 1.0 - fade * fade
	_ellipse(ci, ground, 30.0 + 260.0 * grow, 6.0 + 34.0 * grow, 0.0, Color(0.85, 0.97, 1.0, fade), 9.0 * fade + 1.0)
	_ellipse(ci, ground, 20.0 + 180.0 * grow, 4.0 + 22.0 * grow, 0.0, Color(SPIRIT, fade), 5.0 * fade + 1.0)
	# Pillars of light leaping out of the crater.
	for n in 9:
		var x := (n - 4) * 24.0 * (0.4 + grow)
		var h := (210.0 - absf(n - 4) * 32.0) * grow * (0.7 + 0.5 * _noise(n + floorf(tick / 2.0)))
		var w := 13.0 * fade + 1.0
		ci.draw_colored_polygon(PackedVector2Array([ground + Vector2(x - w, 0), ground + Vector2(x * 1.25, -h - 4.0),
			ground + Vector2(x + w, 0)]), Color(SPIRIT, 0.65 * fade))
	var heart := ground + Vector2(0, -36)
	_burst(ci, heart, 40.0 * grow + 8.0, 140.0 * grow + 16.0, 14, k * 0.8, 3.0, Color(SPIRIT, 0.8 * fade), 36.0)
	_burst(ci, heart, 24.0 * grow + 6.0, 88.0 * grow + 10.0, 11, -k * 1.1, 8.0, Color(1, 1, 1, fade), 36.0)
	for n in 14:
		var v := Vector2((_noise(n * 2.3) - 0.5) * 420.0, -120.0 - _noise(n * 5.7) * 180.0)
		var p := ground + v * k + Vector2(0, 340.0 * k * k)
		if p.y < ground.y:
			var shard := Vector2.from_angle(n + k * 9.0) * (4.0 + 6.0 * _noise(n * 8.0))
			ci.draw_colored_polygon(PackedVector2Array([p + shard, p + shard.rotated(2.4), p + shard.rotated(-2.4)]),
				Color("8d7aa8", minf(1.0, fade * 2.0)))
