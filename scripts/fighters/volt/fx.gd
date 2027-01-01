extends RefCounted
## Volt's lightning. Drawing only: nothing here changes the fight.
## Bolts are redrawn in a new shape every other tick, so they crackle.

const Moves := preload("res://scripts/sim/moves.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")

const OUTER := Color("2f7dff")
const MID := Color("7df9ff")
const CORE := Color(1, 1, 1)

static func _noise(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

## A forked line: split at the midpoint, push it sideways, and repeat.
## The 17 points are filled in place, so a bolt allocates one array, not thirty.
static func _path(a: Vector2, b: Vector2, spread: float, seed_n: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	pts.resize(17)
	pts[0] = a
	pts[16] = b
	var step := 16
	var push := spread
	for level in 4:
		var half := step / 2
		for n in 16 / step:
			var from := pts[n * step]
			var to := pts[n * step + step]
			var side := (to - from).orthogonal().normalized()
			pts[n * step + half] = (from + to) * 0.5 + side * (_noise(seed_n + level * 31.7 + n * 7.3) - 0.5) * push
		step = half
		push *= 0.55
	return pts

## A bolt in three layers (halo, body, white core) with side branches.
static func bolt(ci: CanvasItem, a: Vector2, b: Vector2, width: float, seed_n: float, alpha := 1.0, branches := 2) -> void:
	var reach := a.distance_to(b)
	if reach < 2.0 or alpha <= 0.01:
		return
	var pts := _path(a, b, reach * 0.32, seed_n)
	ci.draw_polyline(pts, Color(OUTER, 0.28 * alpha), width * 4.0, true)
	ci.draw_polyline(pts, Color(MID, 0.85 * alpha), width * 1.7, true)
	ci.draw_polyline(pts, Color(CORE, alpha), maxf(1.0, width * 0.6), true)
	for n in branches:
		var at: int = 2 + int(_noise(seed_n + n * 5.1) * (pts.size() - 5))
		var turn := (_noise(seed_n + n * 9.7) - 0.5) * 2.2
		var tip := pts[at] + (b - a).normalized().rotated(turn) * reach * (0.18 + 0.2 * _noise(seed_n + n))
		bolt(ci, pts[at], tip, width * 0.45, seed_n + 50.0 + n, alpha * 0.8, 0)

## Short arcs jumping about a point.
static func crackle(ci: CanvasItem, at: Vector2, rx: float, ry: float, count: int, width: float, tick: int, seed_n := 0.0, alpha := 1.0) -> void:
	for n in count:
		var s := seed_n + n * 17.0 + floorf(tick / 2.0) * 3.3
		var a := at + Vector2((_noise(s) - 0.5) * rx, (_noise(s + 1.0) - 0.5) * ry)
		var b := a + Vector2.from_angle(_noise(s + 2.0) * TAU) * (10.0 + 18.0 * _noise(s + 3.0))
		bolt(ci, a, b, width, s, alpha, 0)

## Bolts thrown outwards, for impacts and Discharge. k runs from 0 to 1.
static func nova(ci: CanvasItem, at: Vector2, radius: float, count: int, width: float, k: float, tick: int) -> void:
	for n in count:
		var way := Vector2.from_angle(n * TAU / count + _noise(n * 3.1 + floorf(tick / 2.0)) * 0.6)
		bolt(ci, at + way * radius * k * 0.5, at + way * radius * (0.4 + 0.8 * k), width, n * 11.0 + tick / 2, 1.0 - k, 1)

## The bolt from the sky: three strands, branches, and arcs racing along the floor.
static func strike(ci: CanvasItem, x: float, floor_y: float, k: float, tick: int) -> void:
	var fade := 1.0 - k
	var foot := Vector2(x, floor_y)
	var s := floorf(tick / 2.0)
	bolt(ci, Vector2(x - 40.0, -80.0), foot, 11.0 * fade + 1.0, s, fade, 5)
	bolt(ci, Vector2(x + 90.0, -80.0), foot, 4.0 * fade + 1.0, s + 7.0, fade, 3)
	bolt(ci, Vector2(x - 120.0, -80.0), foot, 3.0 * fade + 1.0, s + 13.0, fade, 3)
	for side in [-1.0, 1.0]:
		for n in 3:
			var far := foot + Vector2(side * (60.0 + n * 55.0) * (0.4 + k), -4.0 - 14.0 * _noise(s + n))
			bolt(ci, foot, far, 3.0 * fade + 0.5, s + n * 3.0 + side, fade, 1)
	ci.draw_arc(foot, 20.0 + 190.0 * k, PI, TAU, 40, Color(MID, fade), 5.0 * fade + 1.0, true)

## Where a Thunder Drop is coming: a closing ring and thin leaders from the sky.
static func warning(ci: CanvasItem, x: float, floor_y: float, wide: float, k: float, tick: int) -> void:
	var foot := Vector2(x, floor_y)
	ci.draw_line(foot - Vector2(wide, 0), foot + Vector2(wide, 0), Color(MID, 0.4 + 0.5 * k), 5.0)
	for side in [-1.0, 1.0]:
		var at := foot + Vector2(side * wide * (2.0 - k), 0)
		bolt(ci, at, at + Vector2(0, -22), 2.0, tick / 2 + side, 0.9, 0)
	crackle(ci, foot + Vector2(0, -8), wide * 2.0, 14.0, 3 + int(7.0 * k), 1.5, tick)
	for n in int(1.0 + 3.0 * k):
		var sx := x + (_noise(n * 4.0 + floorf(tick / 3.0)) - 0.5) * wide * 3.0
		bolt(ci, Vector2(sx, -80.0), Vector2(x, floor_y - 260.0 * (1.0 - k)), 1.2, tick / 3 + n, 0.55, 1)

## The Spark Shot: a white heart, arcs whipping round it and a tail.
static func spark(ci: CanvasItem, at: Vector2, dir: float, tick: int) -> void:
	bolt(ci, at - Vector2(dir * 90.0, 0), at, 3.0, tick / 2, 0.85, 2)
	for n in 5:
		var tip := at + Vector2.from_angle(n * TAU / 5.0 + tick * 0.5 * dir) * (20.0 + 9.0 * _noise(tick + n))
		bolt(ci, at, tip, 1.8, tick / 2 + n * 9, 0.9, 0)
	ci.draw_circle(at, 9.0, Color(MID, 0.8))
	ci.draw_circle(at, 5.0, CORE)

## A ring of bolts racing out across the floor from a Thunderclap. k runs from 0 to 1.
static func clap(ci: CanvasItem, at: Vector2, radius: float, k: float, tick: int) -> void:
	var fade := 1.0 - k
	var r := radius * (0.15 + k)
	var ring := PackedVector2Array()
	for n in 49:
		var a := n * TAU / 48.0
		ring.append(at + Vector2(cos(a) * r, sin(a) * r * 0.2))
	ci.draw_polyline(ring, Color(OUTER, 0.5 * fade), 9.0, true)
	ci.draw_polyline(ring, Color(MID, fade), 3.0, true)
	var s := floorf(tick / 2.0)
	for n in 14:
		var a := n * TAU / 14.0
		var foot := at + Vector2(cos(a) * r, sin(a) * r * 0.2)
		bolt(ci, foot, foot + Vector2(0, -(18.0 + 30.0 * fade)), 2.0, s + n * 5.0, fade, 1)

## Rings of current whipping round a Volt Cyclone.
static func cyclone(ci: CanvasItem, at: Vector2, tick: int, k: float) -> void:
	var fade := clampf(minf(k * 6.0, (1.0 - k) * 4.0), 0.0, 1.0)
	for ring in 3:
		var centre := at + Vector2(0, -34.0 + ring * 34.0)
		var rx: float = [62.0, 96.0, 74.0][ring]
		var head := tick * 0.75 + ring * 2.1
		for n in 22:   # a comet tail: thick and white at the front, thin and blue behind
			var a := head - n * 0.2
			var b := a - 0.22
			var w := (1.0 - n / 22.0) * fade
			var from := centre + Vector2(cos(a) * rx, sin(a) * rx * 0.26)
			var to := centre + Vector2(cos(b) * rx, sin(b) * rx * 0.26)
			ci.draw_line(from, to, Color(OUTER, 0.45 * w), 22.0 * w, true)
			ci.draw_line(from, to, Color(MID, w), 9.0 * w, true)
			ci.draw_line(from, to, Color(CORE, w), 3.5 * w, true)
		var tip := centre + Vector2(cos(head) * rx, sin(head) * rx * 0.26)
		bolt(ci, tip, tip + Vector2(cos(head) * 34.0, sin(head) * 14.0 - 12.0), 2.5, tick + ring * 7, fade, 1)

static func _ring(ci: CanvasItem, at: Vector2, rx: float, from: float, to: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for n in 25:
		var a := lerpf(from, to, n / 24.0)
		pts.append(at + Vector2(cos(a) * rx, sin(a) * rx * 0.28))
	ci.draw_polyline(pts, color, width, true)

## The half of the cage behind its prisoner (front = false), or in front of it.
## alpha below 1 is the telegraph: only the circle on the floor.
static func cage(ci: CanvasItem, x: float, floor_y: float, tick: int, front: bool, alpha := 1.0) -> void:
	var foot := Vector2(x, floor_y)
	var top := foot - Vector2(0, 168.0)
	var from := 0.0 if front else PI
	_ring(ci, foot, 62.0, from, from + PI, Color(MID, alpha), 5.0)
	if alpha < 1.0:
		_ring(ci, foot, 62.0 * (2.2 - alpha * 3.0), from, from + PI, Color(OUTER, alpha), 3.0)
		return
	if not front:
		ci.draw_colored_polygon(PackedVector2Array([top + Vector2(-62, 0), top + Vector2(62, 0), foot + Vector2(62, 0), foot + Vector2(-62, 0)]), Color(OUTER, 0.16 + 0.05 * sin(tick * 0.5)))
	_ring(ci, top, 62.0, from, from + PI, Color(OUTER, 0.6), 11.0)
	_ring(ci, top, 62.0, from, from + PI, CORE, 3.0)
	for n in 4:
		var a := from + (n + 0.5) * PI / 4.0
		var off := Vector2(cos(a) * 62.0, sin(a) * 62.0 * 0.28)
		var dim := 1.0 if front else 0.45
		bolt(ci, top + off, foot + off, 4.0 if front else 2.5, tick / 2 + n * 11 + from * 5.0, dim, 0)
		ci.draw_circle(foot + off, 6.0, Color(MID, dim))
	if front:
		for n in 3:
			var y := floor_y - 30.0 - 120.0 * fposmod(tick * 0.03 + n / 3.0, 1.0)
			bolt(ci, Vector2(x - 60.0, y), Vector2(x + 60.0, y + 14.0), 1.6, tick / 2 + n * 31, 0.8, 0)

## The Thunder Spear: a solid tapered shaft and a leaf-shaped head. size 0 to 1.
static func spear(ci: CanvasItem, at: Vector2, dir: float, tick: int, size := 1.0, flying := true) -> void:
	var f := Vector2(dir, 0)
	var u := Vector2(0, 1)
	var long := 70.0 + 80.0 * size
	for layer in [[2.4, Color(OUTER, 0.4)], [1.4, Color(MID, 0.95)], [0.6, CORE]]:
		var w: float = layer[0] * (0.6 + 0.6 * size)
		ci.draw_colored_polygon(PackedVector2Array([at - f * long, at - u * 4.0 * w, at + f * 8.0 - u * 3.0 * w, at + f * 8.0 + u * 3.0 * w, at + u * 4.0 * w]), layer[1])
		ci.draw_colored_polygon(PackedVector2Array([at + f * (44.0 + 6.0 * w), at + f * 10.0 - u * 9.0 * w, at - f * 6.0, at + f * 10.0 + u * 9.0 * w]), layer[1])
	bolt(ci, at - f * long, at + f * 30.0, 1.4, tick / 2, 0.8, 3)
	if flying:
		for n in 3:   # rings torn off the air behind it
			var step := fposmod(tick * 0.12 + n / 3.0, 1.0)
			var centre := at - f * (20.0 + 190.0 * step)
			var pts := PackedVector2Array()
			for m in 25:
				var a := m * TAU / 24.0
				pts.append(centre + Vector2(cos(a) * (5.0 + 6.0 * step), sin(a) * (14.0 + 30.0 * step)))
			ci.draw_polyline(pts, Color(MID, 1.0 - step), 3.0, true)
	else:
		crackle(ci, at, 70.0 + 50.0 * size, 40.0, 3 + int(6.0 * size), 1.5, tick)

## One thick stretch of the dragon's body.
static func _limb(ci: CanvasItem, pts: PackedVector2Array, widths: Array, grow: float, color: Color) -> void:
	for n in pts.size() - 1:
		var w: float = widths[n] * grow
		ci.draw_line(pts[n], pts[n + 1], color, w)
		ci.draw_circle(pts[n + 1], w * 0.5, color)

## A serpent of lightning: a swimming body with a finned spine, behind a horned
## head with open jaws. travel is how far it has flown, so it uncoils as it goes.
static func dragon(ci: CanvasItem, at: Vector2, dir: float, tick: int, travel: float) -> void:
	var body := PackedVector2Array()
	var widths: Array = []
	var parts := clampi(int(travel / 13.0) + 2, 2, 24)
	for n in parts:
		var sway := sin(tick * 0.3 - n * 0.48) * 30.0 * minf(1.0, n / 5.0)
		body.append(at + Vector2(-dir * (20.0 + 14.0 * n), sway))
		widths.append(42.0 * (1.0 - n / 28.0))
	for n in range(2, parts - 1, 2):   # fins along the back
		var lean := Vector2(-dir * 22.0, -(widths[n] * 0.5 + 24.0))
		ci.draw_colored_polygon(PackedVector2Array([body[n] + Vector2(dir * 9, -8), body[n] + lean, body[n] + Vector2(-dir * 9, -8)]), Color(MID, 0.85))
	_limb(ci, body, widths, 1.5, Color(OUTER, 0.3))
	_limb(ci, body, widths, 1.0, Color(OUTER, 0.95))
	_limb(ci, body, widths, 0.62, MID)
	_limb(ci, body, widths, 0.22, CORE)
	for n in range(1, parts - 1, 3):
		bolt(ci, body[n], body[n] + Vector2(-dir * 30.0, 46.0 if n % 2 else -46.0), 2.0, tick / 2 + n, 0.9, 1)
	# The head, drawn facing right and mirrored by dir.
	var p := func(x: float, y: float) -> Vector2: return at + Vector2(x * dir, y)
	var gape := 4.0 * sin(tick * 0.5)
	var upper := PackedVector2Array([p.call(-30, -20), p.call(-4, -36), p.call(16, -28), p.call(34, -30), p.call(64, -18 - gape), p.call(66, -8 - gape), p.call(14, -2), p.call(-30, 4)])
	var lower := PackedVector2Array([p.call(-30, 4), p.call(12, 6), p.call(52, 24 + gape), p.call(44, 32 + gape), p.call(4, 26), p.call(-28, 20)])
	for jaw in [upper, lower]:
		ci.draw_colored_polygon(jaw, MID)
		var rim: PackedVector2Array = jaw.duplicate()
		rim.append(jaw[0])
		ci.draw_polyline(rim, CORE, 3.0, true)
	for tooth in [30.0, 44.0, 56.0]:
		ci.draw_colored_polygon(PackedVector2Array([p.call(tooth - 4, -6 - gape * 0.6), p.call(tooth + 4, -7 - gape * 0.7), p.call(tooth, 6 - gape * 0.6)]), CORE)
	for horn in [[-6.0, -32.0, -58.0, -62.0], [10.0, -28.0, -30.0, -68.0]]:
		ci.draw_colored_polygon(PackedVector2Array([p.call(horn[0] - 8, horn[1]), p.call(horn[2], horn[3]), p.call(horn[0] + 8, horn[1])]), CORE)
	ci.draw_circle(p.call(14, -17), 7.0, Color("0a1a4a"))
	ci.draw_circle(p.call(16, -17), 3.0, Color("ffd23f"))
	for side in [-1.0, 1.0]:   # whiskers streaming back
		bolt(ci, p.call(60, -10 if side < 0 else 24), p.call(-50, side * 66.0 + sin(tick * 0.4) * 10.0), 2.0, tick / 3 + side * 40.0, 0.9, 0)
	bolt(ci, p.call(48, 6), p.call(100, 6), 2.5, tick / 2 + 3, 0.8, 2)
