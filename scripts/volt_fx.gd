extends RefCounted
## Volt's lightning. Drawing only: nothing here changes the fight.
## Bolts are redrawn in a new shape every other tick, so they crackle.

const Moves := preload("res://scripts/sim/moves.gd")
const Volt := preload("res://scripts/sim/volt.gd")

const OUTER := Color("2f7dff")
const MID := Color("7df9ff")
const CORE := Color(1, 1, 1)

static func _noise(n: float) -> float:
	return fposmod(sin(n * 12.9898) * 43758.5453, 1.0)

## A forked line: split at the midpoint, push it sideways, and repeat.
static func _path(a: Vector2, b: Vector2, spread: float, seed_n: float) -> PackedVector2Array:
	var pts := PackedVector2Array([a, b])
	var push := spread
	for level in 4:
		var next := PackedVector2Array([pts[0]])
		for n in pts.size() - 1:
			var side := (pts[n + 1] - pts[n]).orthogonal().normalized()
			next.append((pts[n] + pts[n + 1]) * 0.5 + side * (_noise(seed_n + level * 31.7 + n * 7.3) - 0.5) * push)
			next.append(pts[n + 1])
		pts = next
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

## Four pillars with arcs between them. alpha fades the telegraph in.
static func cage(ci: CanvasItem, x: float, floor_y: float, tick: int, alpha := 1.0) -> void:
	var tops: Array = []
	for side in [-48.0, -18.0, 18.0, 48.0]:
		var foot := Vector2(x + side, floor_y)
		var top := foot - Vector2(0, 150.0)
		bolt(ci, foot, top, 3.0, tick / 2 + side, alpha, 1)
		tops.append(top)
	for n in 3:
		bolt(ci, tops[n], tops[n + 1], 2.0, tick / 2 + n * 13, alpha, 0)
		var drop := Vector2(0, 40.0 + 80.0 * _noise(floorf(tick / 4.0) + n))
		bolt(ci, tops[n] + drop, tops[n + 1] + drop, 1.4, tick / 2 + n * 29, alpha * 0.8, 0)

## The Thunder Spear: one long, thin shaft with a bright point.
static func spear(ci: CanvasItem, at: Vector2, dir: float, tick: int) -> void:
	var tail := at - Vector2(dir * 190.0, 0)
	bolt(ci, tail, at, 1.6, tick / 2, 0.7, 3)
	ci.draw_line(at - Vector2(dir * 90.0, 0), at + Vector2(dir * 26.0, 0), MID, 7.0, true)
	ci.draw_line(at - Vector2(dir * 70.0, 0), at + Vector2(dir * 30.0, 0), CORE, 3.0, true)

## The Thunder Dragon: a waving body of bolts behind a horned, open-jawed head.
static func dragon(ci: CanvasItem, at: Vector2, dir: float, tick: int) -> void:
	var last := at
	for n in range(1, 8):
		var next := at + Vector2(-dir * 34.0 * n, sin(tick * 0.35 - n * 0.9) * 24.0)
		bolt(ci, last, next, 9.0 - n, tick / 2 + n, 1.0, 1)
		last = next
	for jaw in [-1.0, 1.0]:
		bolt(ci, at, at + Vector2(dir * 48.0, jaw * 30.0), 5.0, tick / 2 + jaw * 7, 1.0, 0)
		bolt(ci, at, at + Vector2(-dir * 30.0, -34.0 + jaw * 9.0), 2.5, tick / 2 + jaw * 19, 1.0, 0)
	ci.draw_circle(at, 17.0, Color(MID, 0.75))
	ci.draw_circle(at + Vector2(dir * 6.0, -6.0), 5.0, CORE)
	crackle(ci, at, 80.0, 70.0, 6, 1.6, tick)
