extends RefCounted
## Ki power visuals. Drawing only: call from a CanvasItem's _draw().
## Flicker comes from _noise(), so a given tick always looks the same.

const KI := Color("38b6ff")
const SPIRIT := Color("5ad1ff")

# CC0 textures from Kenney's Particle Pack (assets/fx/LICENSE.txt). They are
# light on black, so the *_glow functions must be drawn with additive blending.
const TEX := {
	"orb": preload("res://assets/fx/circle_05.png"),
	"ring": preload("res://assets/fx/circle_03.png"),
	"swirl": preload("res://assets/fx/twirl_01.png"),
	"vortex": preload("res://assets/fx/twirl_02.png"),
	"flame": preload("res://assets/fx/flame_02.png"),
	"flame_b": preload("res://assets/fx/flame_04.png"),
	"jet": preload("res://assets/fx/muzzle_02.png"),
	"spark": preload("res://assets/fx/spark_01.png"),
	"spark_b": preload("res://assets/fx/spark_04.png"),
	"arc": preload("res://assets/fx/spark_07.png"),
	"star": preload("res://assets/fx/star_06.png"),
	"streak": preload("res://assets/fx/trace_01.png"),
	"burn": preload("res://assets/fx/scorch_01.png"),
	"smoke": preload("res://assets/fx/smoke_09.png"),
	"debris": preload("res://assets/fx/dirt_02.png"),
	"light": preload("res://assets/fx/light_01.png"),
}

## Draws a texture centred on at, turned by the given angle.
static func _sprite(ci: CanvasItem, name: String, at: Vector2, size: Vector2, color: Color, turn := 0.0) -> void:
	if size.x < 1.0 or size.y < 1.0 or color.a <= 0.01:
		return
	var corners := PackedVector2Array()
	for c in [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]:
		corners.append(at + (c * size).rotated(turn))
	ci.draw_polygon(corners, PackedColorArray([color]),
		PackedVector2Array([Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]), TEX[name])

static func _square(side: float) -> Vector2:
	return Vector2(side, side)

static func blast_glow(ci: CanvasItem, at: Vector2, dir: float, color: Color, tick: int) -> void:
	_sprite(ci, "orb", at, _square(78.0), Color(color, 0.9))
	# The jet texture points up; its tip trails behind the ball.
	var flick := 1.0 + 0.2 * _noise(tick)
	_sprite(ci, "jet", at - Vector2(dir * 40.0, 0), Vector2(52.0, 112.0 * flick), color, -dir * PI / 2.0)
	_sprite(ci, "swirl", at, _square(54.0), Color(color.lightened(0.4), 0.9), tick * 0.4 * dir)

static func charge_glow(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_sprite(ci, "orb", at, _square(r * 6.0), Color(KI, 0.85))
	_sprite(ci, "vortex", at, _square(r * 5.0), Color(KI, 0.9), -tick * 0.22)
	_sprite(ci, "spark", at, _square(r * 4.5), Color(0.75, 0.93, 1.0, 0.8), floorf(tick / 3.0) * 2.1)
	_sprite(ci, "star", at, _square(r * 3.5), Color(1, 1, 1, 0.8), tick * 0.05)

static func beam_glow(ci: CanvasItem, from: Vector2, dir: float, length: float, width: float, tick: int, color := KI) -> void:
	var mid := from + Vector2(dir * length * 0.5, 0)
	_sprite(ci, "streak", mid, Vector2(width * 5.0, length * 1.15), Color(color, 0.7), PI / 2.0)
	_sprite(ci, "arc", mid, Vector2(length, width * 2.6 * (1.0 if tick % 4 < 2 else -1.0) + 2.0 * width), Color(0.6, 0.85, 1.0, 0.65))
	var end := from + Vector2(dir * length, 0)
	_sprite(ci, "light", end, _square(width * 2.8), Color(color, 0.9), tick * 0.2)
	_sprite(ci, "flame", end, _square(width * 3.2), Color(color, 0.8), tick * 0.35 * dir)
	_sprite(ci, "orb", from, _square(width * 1.8), Color(color, 0.55))
	_sprite(ci, "star", from, _square(width * 2.6), Color(0.85, 0.96, 1.0, 0.6), tick * 0.09)

static func bomb_glow(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_sprite(ci, "orb", at, _square(r * 4.0), Color(SPIRIT, 0.4))
	_sprite(ci, "light", at, _square(r * 2.6), Color(0.6, 0.9, 1.0, 0.3), tick * 0.04)
	_sprite(ci, "vortex", at, _square(r * 3.4), Color(SPIRIT, 0.65), tick * 0.12)
	_sprite(ci, "spark_b", at, _square(r * 3.6), Color(0.8, 0.95, 1.0, 0.55), floorf(tick / 4.0) * 1.9)

static func explosion_glow(ci: CanvasItem, ground: Vector2, k: float, tick: int) -> void:
	var fade := 1.0 - k
	var grow := 1.0 - fade * fade
	var heart := ground + Vector2(0, -50)
	_sprite(ci, "orb", heart, _square(160.0 + 420.0 * grow), Color(SPIRIT, fade))
	_sprite(ci, "star", heart, _square(200.0 + 360.0 * grow), Color(1, 1, 1, fade * fade), k)
	_sprite(ci, "ring", ground, Vector2(120.0 + 520.0 * grow, 30.0 + 110.0 * grow), Color(0.7, 0.92, 1.0, fade))
	_sprite(ci, "smoke", heart, _square(90.0 + 270.0 * grow), Color(0.35, 0.5, 0.75, fade * 0.8), k * 1.5)
	_sprite(ci, "flame_b", heart, _square(90.0 + 220.0 * grow), Color(SPIRIT, fade), -k * 2.0 + tick * 0.05)
	_sprite(ci, "debris", ground + Vector2(0, -40.0 - 90.0 * grow), _square(120.0 + 260.0 * grow), Color(0.8, 0.75, 1.0, fade))

## Flames of energy streaming up around a fighter who is gathering Ki.
static func aura_glow(ci: CanvasItem, feet: Vector2, color: Color, strength: float, tick: int) -> void:
	_sprite(ci, "orb", feet + Vector2(0, -70), Vector2(130.0, 210.0), Color(color, 0.1 + 0.15 * strength))
	for n in 5:
		var k := fposmod(tick * 0.045 + n * 0.2, 1.0)
		var side := -1.0 if n % 2 == 0 else 1.0
		var at := feet + Vector2(side * (24.0 + 10.0 * sin(n * 2.4 + tick * 0.11)), -15.0 - 130.0 * k)
		_sprite(ci, "flame" if n % 2 == 0 else "flame_b", at, Vector2(40.0, 76.0) * (0.7 + strength) * (1.0 - k * 0.5),
			Color(color, (1.0 - k) * (0.4 + 0.3 * strength)), sin(n + tick * 0.2) * 0.4)
	_sprite(ci, "ring", feet, Vector2(100.0 + 40.0 * strength, 24.0), Color(color, 0.8))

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
static func beam(ci: CanvasItem, from: Vector2, dir: float, length: float, width: float, tick: int, color := KI) -> void:
	var end := from + Vector2(dir * length, 0)
	var steps := maxi(2, int(length / 20.0))
	var haze := Color(0.15, 0.45, 1.0, 0.35) if color == KI else Color(color.darkened(0.25), 0.35)
	for layer in [[0.85, haze, 9.0], [0.55, color, 6.0], [0.24, Color("e8fbff"), 3.0]]:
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
	_burst(ci, from, width * 0.35, width * 0.95, 8, tick * 0.3, tick, Color(color, 0.7))
	_burst(ci, from, width * 0.2, width * 0.55, 6, -tick * 0.4, tick + 9.0, Color.WHITE)

## Where two beams press against each other.
static func clash(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_burst(ci, at, r * 0.7, r * 1.9, 13, tick * 0.13, floorf(tick / 2.0), Color(1.0, 0.8, 1.0, 0.45))
	_burst(ci, at, r * 0.5, r * 1.3, 9, -tick * 0.19, floorf(tick / 2.0) + 20.0, Color.WHITE)
	for n in 3:
		var k := fposmod(tick * 0.05 + n / 3.0, 1.0)
		_ellipse(ci, at, r * (0.4 + k), r * (1.2 + 3.0 * k), 0.0, Color(1, 1, 1, 0.8 * (1.0 - k)), 4.0 * (1.0 - k) + 1.0)
	for n in 6:
		var a := _noise(floorf(tick / 2.0) + n * 11.0) * TAU
		_bolt(ci, at, at + Vector2.from_angle(a) * r * 3.2, r * 0.9, tick + n * 5.0, Color(1.0, 0.95, 1.0), 2.0)

static func clash_glow(ci: CanvasItem, at: Vector2, r: float, tick: int) -> void:
	_sprite(ci, "orb", at, _square(r * 7.0), Color(0.75, 0.55, 1.0, 0.6))
	_sprite(ci, "star", at, _square(r * 8.0), Color(1, 1, 1, 0.8), tick * 0.03)
	_sprite(ci, "spark_b", at, _square(r * 6.0), Color(0.9, 0.8, 1.0, 0.8), floorf(tick / 3.0) * 1.7)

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

## The held eye beam: a thick, flat red blast with a hot core, hammering what it meets.
static func optic(ci: CanvasItem, a: Vector2, b: Vector2, tick: int) -> void:
	var w := 18.0 + 3.0 * sin(tick * 1.7)
	ci.draw_line(a, b, Color(0.85, 0.0, 0.05, 0.4), w * 1.6)
	ci.draw_line(a, b, Color(1.0, 0.08, 0.08), w)
	ci.draw_line(a, b, Color(1.0, 0.55, 0.45), w * 0.45)
	ci.draw_line(a, b, Color.WHITE, 2.0)
	# Rings of force running down the beam.
	var line := b - a
	var side := line.normalized().orthogonal()
	for n in 6:
		var k := fposmod(tick * 0.06 + n / 6.0, 1.0)
		var at := a + line * k
		ci.draw_line(at - side * w * 0.8, at + side * w * 0.8, Color(1.0, 0.75, 0.7, 0.7), 2.0)
	ci.draw_circle(a, 9.0, Color(1.0, 0.3, 0.25))
	for n in 10:
		var d := Vector2.from_angle(n * TAU / 10.0 + tick * 0.4)
		ci.draw_line(b + d * 8.0, b + d * (24.0 + (n + tick) % 4 * 6.0), Color(1.0, 0.7, 0.4), 3.0)
	ci.draw_circle(b, w * 0.7, Color(1.0, 0.9, 0.8))

static func optic_glow(ci: CanvasItem, a: Vector2, b: Vector2, tick: int) -> void:
	var line := b - a
	_sprite(ci, "streak", a + line * 0.5, Vector2(110.0, line.length() * 1.1), Color(1.0, 0.1, 0.1), line.angle() + PI / 2.0)
	_sprite(ci, "star", a, _square(75.0), Color(1.0, 0.3, 0.3), tick * 0.1)
	_sprite(ci, "orb", b, _square(110.0 + 12.0 * sin(tick * 0.9)), Color(1.0, 0.35, 0.2))

## Lava colours, outermost first.
const LAVA := [Color("7a0a00"), Color("d62800"), Color("ff6a00"), Color("ffc21f"), Color("fff6c8")]

## The floor cracks and glows from `edge` to the wall before the eruption.
static func volcano_warning(ci: CanvasItem, edge: float, dir: int, floor_y: float, k: float, tick: int) -> void:
	var far := 1220.0 if dir > 0 else -320.0
	var left := minf(edge, far)
	var wide := absf(far - edge)
	var pulse := 0.5 + 0.5 * sin(tick * 0.8)
	ci.draw_rect(Rect2(left, -20.0, wide, floor_y + 20.0), Color(1.0, 0.25, 0.0, 0.08 + 0.2 * k * pulse))
	ci.draw_rect(Rect2(left, floor_y, wide, 18.0), Color(1.0, 0.35, 0.0, 0.5 + 0.5 * pulse))
	ci.draw_line(Vector2(edge, -20.0), Vector2(edge, floor_y), Color(1.0, 0.8, 0.2, 0.9), 4.0)

## The beam from the eyes, and the eruption that fills everything past `edge`.
static func volcano(ci: CanvasItem, eye: Vector2, edge: float, dir: int, floor_y: float, t: int, tick: int) -> void:
	var far := 1220.0 if dir > 0 else -320.0
	var grow := minf(1.0, t / 8.0)
	var fade := minf(1.0, (90 - t) / 12.0)
	var front := lerpf(edge, far, grow)
	# A wall of fire in layers, each with its own churning edge.
	for n in 3:
		var pts := PackedVector2Array([Vector2(edge, floor_y + 20.0)])
		for s in 13:
			var x := lerpf(edge, front, s / 12.0)
			var y := 40.0 + n * 110.0 + 45.0 * sin(tick * 0.35 + s * 1.7 + n * 2.0)
			pts.append(Vector2(x, y if s > 0 else floor_y - 100.0 + n * 25.0))
		pts.append(Vector2(front, floor_y + 20.0))
		if absf(front - edge) > 4.0:
			ci.draw_colored_polygon(pts, Color(LAVA[n], 0.75 * fade))
	# The beam itself, thick and widening from the eyes to the wall.
	for n in 5:
		var half := (130.0 - n * 27.0) * grow * fade * (1.0 + 0.08 * sin(tick * 1.3 + n))
		var end := Vector2(front, floor_y - 90.0)
		if half > 1.0:
			ci.draw_colored_polygon(PackedVector2Array([eye + Vector2(0, -half * 0.08), end + Vector2(0, -half),
				end + Vector2(0, half), eye + Vector2(0, half * 0.08)]), Color(LAVA[n], 0.95 * fade))
	# Molten rock thrown up out of the floor.
	for n in 40:
		var k := fposmod(n * 0.618 + tick * (0.018 + (n % 5) * 0.004), 1.0)
		var x := lerpf(edge, front, fposmod(n * 0.7548, 1.0)) + sin(n + tick * 0.1) * 14.0
		var y := floor_y - k * (180.0 + (n % 7) * 45.0)
		var r := (11.0 - (n % 4) * 2.0) * (1.0 - k) * fade
		ci.draw_circle(Vector2(x, y), r + 2.0, Color(LAVA[1], fade))
		ci.draw_circle(Vector2(x, y), r, Color(LAVA[3], fade))
	ci.draw_rect(Rect2(minf(edge, front), floor_y - 6.0, absf(front - edge), 26.0), Color(LAVA[3], fade))

static func volcano_glow(ci: CanvasItem, eye: Vector2, edge: float, dir: int, floor_y: float, t: int, tick: int) -> void:
	var far := 1220.0 if dir > 0 else -320.0
	var fade := minf(1.0, (90 - t) / 12.0)
	_sprite(ci, "star", eye, _square(150.0), Color(1.0, 0.6, 0.2, fade), tick * 0.2)
	for n in 6:
		var x := lerpf(edge, far, n / 5.0)
		var at := Vector2(x, floor_y - 40.0 - 20.0 * sin(tick * 0.4 + n))
		_sprite(ci, "burn", at, _square(230.0), Color(1.0, 0.4, 0.05, 0.6 * fade), tick * 0.15 + n)
		_sprite(ci, "orb", at, _square(160.0), Color(1.0, 0.55, 0.1, 0.5 * fade))

## Behind the caster in the cutscene: dark red, rays closing in, embers rising.
static func volcano_backdrop(ci: CanvasItem, t: int, k: float) -> void:
	ci.draw_rect(Rect2(0, 0, 900, 520), Color(0.09 + 0.2 * k, 0.01, 0.0))
	var mid := Vector2(450, 260)
	for n in 28:
		var d := Vector2.from_angle(n * TAU / 28.0 + t * 0.004)
		var from := 150.0 + fposmod(n * 97.0 - t * 9.0, 260.0)
		ci.draw_line(mid + d * from, mid + d * (from + 190.0), Color(LAVA[1 + n % 3], 0.3 + 0.4 * k), 3.0 + n % 3 * 2.0)
	for n in 50:
		var y := 540.0 - fposmod(n * 71.0 + t * (3.0 + n % 4), 580.0)
		var x := fposmod(n * 0.7548777, 1.0) * 900.0 + sin(t * 0.08 + n) * 12.0
		ci.draw_circle(Vector2(x, y), 2.0 + n % 3, Color(LAVA[2 + n % 2], 0.8))

## The eyes charging up, on the additive layer.
static func volcano_eyes(ci: CanvasItem, at: Vector2, dir: int, k: float, t: int) -> void:
	var r := 60.0 + 200.0 * k * k
	_sprite(ci, "orb", at, _square(r), Color(1.0, 0.35, 0.05, 0.8))
	_sprite(ci, "star", at, _square(r * 1.3), Color(1.0, 0.75, 0.3), t * 0.12)
	_sprite(ci, "streak", at + Vector2(dir * r * 0.5, 0), Vector2(30.0 + 30.0 * k, r * 2.4), Color(1.0, 0.5, 0.1, k), PI / 2.0)
