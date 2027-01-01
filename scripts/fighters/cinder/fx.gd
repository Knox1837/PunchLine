extends RefCounted
## Cinder's look: a body of cracked coal wreathed in its own fire, a burning
## scarf, and the light of its powers. Drawing only: nothing here changes the
## fight. Flat shapes go behind the figure; glow() goes on the additive layer.

const Moves := preload("res://scripts/sim/moves.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const FX := preload("res://scripts/view/fx/fx.gd")

# Blue's fire is blue and Red's is orange, so two Cinders stay apart.
const BLUE := {"outer": Color("1440d8"), "mid": Color("28b4ff"), "core": Color("e4fbff"), "coal": Color("0b1230")}
const ORANGE := {"outer": Color("c4170a"), "mid": Color("ff7a12"), "core": Color("fff0a8"), "coal": Color("2a0a06")}
const SCARF_LINKS := 12

static func palette(tint: Color) -> Dictionary:
	return BLUE if tint.b > tint.r else ORANGE

## 0 cold to 1 at full Heat.
static func _heat(p) -> float:
	return clampf(p.ki / 100.0, 0.0, 1.0)

## Which way flames stream: up, and back from where the fighter is going.
static func _rise(p) -> Vector2:
	if p.flare > 0:
		return Vector2(-p.flare_dir, -0.18).normalized()
	return Vector2(-p.vx * 0.11 - p.face * 0.3, -1.0 + clampf(p.vy * 0.07, -0.5, 0.7)).normalized()

## A tongue of fire from base along dir, whipping as it goes.
static func tongue(on: CanvasItem, base: Vector2, dir: Vector2, length: float, width: float, tick: int, seed_n: float, color: Color) -> void:
	if length < 3.0 or width < 1.5 or color.a <= 0.01:
		return
	var side := dir.orthogonal()
	var flick := 0.82 + 0.18 * sin(tick * 0.55 + seed_n * 2.7)
	var left := PackedVector2Array()
	var right := PackedVector2Array()
	for n in 6:
		var k := n / 6.0
		var mid := base + dir * length * flick * k + side * sin(tick * 0.38 - k * 5.0 + seed_n) * width * 0.75 * k
		var half := width * pow(1.0 - k, 0.75) * (1.0 + 0.35 * sin(k * PI))
		left.append(mid + side * half)
		right.append(mid - side * half)
	left.append(base + dir * length * flick + side * sin(tick * 0.38 - 5.0 + seed_n) * width * 0.9)
	right.reverse()
	left.append_array(right)
	on.draw_colored_polygon(left, color)
	on.draw_circle(base, width, color)

## Everything behind the figure: the light on the floor, the wake it leaves, the
## fire streaming off it and the scarf.
static func behind(on: CanvasItem, p, body: Dictionary, wake: Array, pal: Dictionary, floor_y: float, tick: int, alpha: float) -> void:
	var h := _heat(p)
	var rise := _rise(p)
	var neck: Vector2 = body.neck
	var head: Vector2 = body.head
	var limbs: Array = body.limbs
	var hip: Vector2 = limbs[2][1]
	# Light thrown on the floor, fainter the higher up.
	var near := clampf(1.0 - p.y / 260.0, 0.0, 1.0)
	for layer in [[64.0, 0.10], [42.0, 0.16], [22.0, 0.22]]:
		var pool := PackedVector2Array()
		for n in 20:
			pool.append(Vector2(p.x, floor_y + 7.0) + Vector2(cos(n * TAU / 20.0) * layer[0], sin(n * TAU / 20.0) * layer[0] * 0.18) * (0.6 + 0.6 * near))
		on.draw_colored_polygon(pool, Color(pal.mid, layer[1] * near * alpha))
	# Where it has just been keeps burning for a moment.
	for n in range(wake.size() - 1, 0, -1):
		var k := 1.0 - float(n) / wake.size()
		for j in wake[n].size():
			if wake[n][j].distance_to(wake[0][j]) > 12.0:
				tongue(on, wake[n][j], rise, 26.0 * k, 8.0 * k, tick, n + j, Color(pal.outer.lerp(pal.mid, k), 0.55 * k * alpha))
				on.draw_line(wake[n][j], wake[n - 1][j], Color(pal.mid, 0.6 * k * alpha), 7.0 * k, true)
	_pillar(on, p, pal, floor_y, tick, alpha)
	# The roots of the fire: where, how long, how wide.
	var size := 0.8 + 0.55 * h
	var roots := [
		[head + Vector2(-p.face * 4, -6), 58.0, 13.0], [head + Vector2(-p.face * 11, 2), 46.0, 10.0],
		[head + Vector2(p.face * 4, -9), 38.0, 9.0], [neck, 50.0, 13.0], [neck.lerp(hip, 0.55), 38.0, 11.0],
		[limbs[0][2], 30.0, 8.0], [limbs[3][2], 30.0, 8.0], [limbs[1][2], 20.0, 7.0], [limbs[4][2], 20.0, 7.0],
		[limbs[0][1], 22.0, 6.0], [limbs[3][1], 22.0, 6.0],
	]
	for layer in [[1.0, 1.0, pal.outer, 0.92], [0.66, 0.68, pal.mid, 0.95]]:
		for n in roots.size():
			tongue(on, roots[n][0], rise, roots[n][1] * size * layer[0], roots[n][2] * size * layer[1], tick, n * 1.9, Color(layer[2], layer[3] * alpha))
	_scarf(on, p, neck, pal, tick, alpha)

## The body of a Fire Pillar: a thick column of tongues climbing from the floor.
static func _pillar(on: CanvasItem, p, pal: Dictionary, floor_y: float, tick: int, alpha: float) -> void:
	if p.state != "attack" or p.move != "fire_pillar":
		return
	var ph := Anim.phase(Moves.MOVES.fire_pillar, p.t)
	if ph < 0.9 or ph >= 2.6:
		return
	var fade := (1.0 - smoothstep(1.8, 2.6, ph)) * alpha
	var tall := 270.0 * smoothstep(0.9, 1.2, ph)
	var base := Vector2(p.x + p.face * 58.0, floor_y)
	for layer in [[1.0, 44.0, pal.outer, 0.9], [0.82, 30.0, pal.mid, 0.95], [0.55, 14.0, pal.core, 1.0]]:
		for n in 3:
			var side: float = (n - 1) * layer[1] * 0.7
			tongue(on, base + Vector2(side, 0), Vector2.UP, tall * layer[0] * (1.0 if n == 1 else 0.72), layer[1] * (1.0 if n == 1 else 0.7), tick * 2, n * 2.3, Color(layer[2], layer[3] * fade))

## It streams against the way Cinder moves, and in a Scarf Whip lashes out to the
## full reach of the hit.
static func _scarf(on: CanvasItem, p, neck: Vector2, pal: Dictionary, tick: int, alpha: float) -> void:
	var whip := 0.0
	if p.state == "attack" and p.move == "scarf_whip":
		var ph := Anim.phase(Moves.MOVES.scarf_whip, p.t)
		whip = smoothstep(0.5, 1.0, ph) * (1.0 - smoothstep(2.0, 2.8, ph))
	var points := PackedVector2Array([neck])
	for n in range(1, SCARF_LINKS):
		var k := float(n) / (SCARF_LINKS - 1)
		var wave := sin(tick * 0.35 - n * 0.8) * (2.0 + n)
		var trail := Vector2(-p.face * n * 7.5 - p.vx * n * 0.9, wave + n * 1.8 + p.vy * n * 0.7)
		var lash := Vector2(p.face * k * float(Moves.MOVES.scarf_whip.reach), sin(k * PI) * -30.0 + wave * 0.3)
		points.append(neck + trail.lerp(lash, whip))
	var thick := 1.0 + whip * 0.9
	for layer in [[15.0, pal.outer], [9.0, pal.mid], [3.5, pal.core]]:
		for n in SCARF_LINKS - 1:
			var k := float(n) / (SCARF_LINKS - 1)
			on.draw_line(points[n], points[n + 1], Color(layer[1], alpha), layer[0] * (1.0 - k * 0.75) * thick, true)
	for n in range(2, SCARF_LINKS, 2):
		tongue(on, points[n], _rise(p), 16.0 + 22.0 * whip, 4.0 + 4.0 * whip, tick, n, Color(pal.mid, 0.9 * alpha))

## Molten cracks in the coal, and the ember in the chest.
static func cracks(on: CanvasItem, p, body: Dictionary, pal: Dictionary, tick: int, alpha: float) -> void:
	var h := _heat(p)
	var pulse := 0.75 + 0.25 * sin(tick * (0.12 + 0.3 * h))
	for limb in body.limbs:
		on.draw_polyline(limb, Color(pal.mid, pulse * alpha), 3.5, true)
		on.draw_polyline(limb, Color(pal.core, 0.6 * pulse * alpha), 1.2, true)
	for limb in [body.limbs[0], body.limbs[3], body.limbs[1], body.limbs[4]]:
		on.draw_circle(limb[limb.size() - 1], 6.0, Color(pal.mid, alpha))
		on.draw_circle(limb[limb.size() - 1], 3.0, Color(pal.core, alpha))
	var chest: Vector2 = body.neck.lerp(body.limbs[2][1], 0.35)
	on.draw_circle(chest, (6.0 + 4.0 * h) * pulse, Color(pal.mid, alpha))
	on.draw_circle(chest, (3.0 + 2.0 * h) * pulse, Color(pal.core, alpha))

## The head is a ball of fire.
static func head(on: CanvasItem, at: Vector2, pal: Dictionary, alpha: float) -> void:
	on.draw_circle(at, 18.0, Color(pal.coal, alpha))
	on.draw_circle(at, 15.0, Color(pal.outer, alpha))
	on.draw_circle(at + Vector2(0, 1), 12.0, Color(pal.mid, alpha))
	on.draw_circle(at + Vector2(0, 3), 6.5, Color(pal.core, alpha))

## Light, sparks and the fire of the powers, for the additive layer.
static func glow(on: CanvasItem, p, body: Dictionary, pal: Dictionary, floor_y: float, tick: int) -> void:
	var h := _heat(p)
	var rise := _rise(p)
	var turn := rise.angle() + PI / 2.0
	var chest: Vector2 = body.neck.lerp(body.limbs[2][1], 0.35)
	FX._sprite(on, "orb", chest, Vector2(150.0, 190.0) * (0.85 + 0.35 * h), Color(pal.outer, 0.45 + 0.2 * h))
	FX._sprite(on, "orb", body.head, Vector2(70, 70), Color(pal.mid, 0.6))
	# The jet texture is a flame pointing up.
	var flick := 1.0 + 0.16 * FX._noise(tick)
	FX._sprite(on, "jet", body.head + rise * 20.0, Vector2(52.0, 80.0 * flick) * (0.8 + 0.5 * h), Color(pal.mid, 0.75), turn)
	FX._sprite(on, "jet", body.neck + rise * 16.0, Vector2(60.0, 92.0 * flick) * (0.8 + 0.5 * h), Color(pal.outer, 0.6), turn)
	for limb in [body.limbs[0], body.limbs[3], body.limbs[1], body.limbs[4]]:
		var tip: Vector2 = limb[limb.size() - 1]
		FX._sprite(on, "jet", tip + rise * 9.0, Vector2(28.0, 44.0 * flick) * (0.8 + 0.5 * h), Color(pal.mid, 0.75), turn)
		FX._sprite(on, "orb", tip, Vector2(30, 30), Color(pal.mid, 0.6))
	# Embers drifting up.
	for n in 8 + int(16.0 * h):
		var k := fposmod(tick * (0.012 + 0.012 * FX._noise(n)) + FX._noise(n * 7.1), 1.0)
		var at := Vector2(p.x + (FX._noise(n * 3.3) - 0.5) * 84.0 + sin(tick * 0.09 + n) * 8.0, floor_y - p.y - 10.0 - 170.0 * k)
		on.draw_circle(at, 2.6 * (1.0 - k) + 0.6, Color(pal.mid.lerp(pal.core, 1.0 - k), 1.0 - k))
	if h >= 1.0:
		FX._sprite(on, "flame_b", chest, Vector2(190, 210), Color(pal.mid, 0.45), tick * 0.09)
	_glow_powers(on, p, body, pal, floor_y, tick)

static func _glow_powers(on: CanvasItem, p, body: Dictionary, pal: Dictionary, floor_y: float, tick: int) -> void:
	var at := Vector2(p.x, floor_y - p.y - 60.0)
	if p.flare > 0:
		var turn: float = -p.flare_dir * PI / 2.0
		var back := Vector2(-p.flare_dir, 0.0)
		FX._sprite(on, "jet", at + back * 78.0, Vector2(100.0, 190.0), Color(pal.outer, 1.0), turn)
		FX._sprite(on, "jet", at + back * 54.0, Vector2(60.0, 130.0), Color(pal.mid, 1.0), turn)
		FX._sprite(on, "streak", at + back * 130.0, Vector2(60.0, 280.0), Color(pal.mid, 0.9), turn)
		FX._sprite(on, "ring", at + back * 18.0, Vector2(34.0, 130.0), Color(pal.core, p.flare / 10.0))
	if p.state != "attack":
		return
	var ph := Anim.phase(Moves.MOVES[p.move], p.t)
	if p.move == "fire_pillar" and ph >= 0.9 and ph < 2.6:
		var fade := 1.0 - smoothstep(1.8, 2.6, ph)
		var up := smoothstep(0.9, 1.25, ph)
		var base := Vector2(p.x + p.face * 58.0, floor_y)
		var tall := 320.0 * up
		for layer in [[300.0, pal.outer], [190.0, pal.mid]]:
			FX._sprite(on, "jet", base - Vector2(0, tall * 0.4), Vector2(layer[0], tall * 1.15), Color(layer[1], 0.6 * fade))
		for n in 7:
			var k := fposmod(tick * 0.06 + n / 7.0, 1.0)
			FX._sprite(on, "flame" if n % 2 == 0 else "flame_b", base - Vector2(sin(n * 2.4 + tick * 0.2) * 26.0, tall * k), Vector2(100, 100) * (1.0 - k * 0.5), Color(pal.mid, fade * (1.0 - k)), n + tick * 0.15)
		FX._sprite(on, "ring", base, Vector2(200.0 * up, 44.0), Color(pal.mid, fade))
	elif p.move == "comet" and ph >= 0.8:
		var way := Vector2(-p.face * 0.62, -0.78)
		var turn := way.angle() + PI / 2.0
		var foot := at + Vector2(p.face * 34.0, 36.0)
		FX._sprite(on, "jet", foot + way * 80.0, Vector2(130.0, 220.0), Color(pal.outer, 1.0), turn)
		FX._sprite(on, "jet", foot + way * 46.0, Vector2(80.0, 140.0), Color(pal.mid, 1.0), turn)
		FX._sprite(on, "orb", foot, Vector2(110, 110), Color(pal.core, 0.9))
		FX._sprite(on, "swirl", foot, Vector2(90, 90), Color(pal.mid, 1.0), tick * 0.7 * p.face)
	elif p.move == "scarf_whip" and ph >= 0.6 and ph < 2.2:
		var tip := Vector2(p.x + p.face * float(Moves.MOVES.scarf_whip.reach), body.neck.y)
		var fade := 1.0 - smoothstep(1.4, 2.2, ph)
		FX._sprite(on, "orb", tip, Vector2(90, 90), Color(pal.mid, fade))
		FX._sprite(on, "star", tip, Vector2(130, 130), Color(pal.core, fade), tick * 0.2)
		FX._sprite(on, "streak", (body.neck + tip) * 0.5, Vector2(44.0, absf(tip.x - p.x) * 1.2), Color(pal.mid, fade * 0.8), PI / 2.0)
	elif p.move == "supernova" and ph < 1.0:
		# Drawing in: fire falls toward the chest and a white point grows there.
		for n in 14:
			var k := fposmod(ph * 2.4 + n * 0.13, 1.0)
			var d := Vector2.from_angle(n * TAU / 14.0 + tick * 0.06) * 150.0 * (1.0 - k)
			FX._sprite(on, "jet", at + d, Vector2(22.0, 60.0), Color(pal.mid, k), d.angle() - PI / 2.0)
		FX._sprite(on, "orb", at, Vector2(70, 70) * (1.0 + ph * 2.0), Color(pal.core, ph))
		FX._sprite(on, "vortex", at, Vector2(220, 220) * (1.2 - ph * 0.6), Color(pal.mid, ph), -tick * 0.3)
	elif p.move == "supernova" and ph < 2.7:
		var k := (ph - 1.0) / 1.7
		var grow := 1.0 - pow(1.0 - minf(1.0, k * 2.0), 3.0)
		var fade := 1.0 - k
		FX._sprite(on, "orb", at, Vector2.ONE * (140.0 + 420.0 * grow), Color(pal.outer, fade))
		FX._sprite(on, "orb", at, Vector2.ONE * (90.0 + 220.0 * grow), Color(pal.core, fade * fade))
		FX._sprite(on, "star", at, Vector2.ONE * (200.0 + 400.0 * grow), Color(pal.core, fade), k)
		FX._sprite(on, "ring", at, Vector2.ONE * (80.0 + 380.0 * grow), Color(pal.mid, fade))
		FX._sprite(on, "flame_b", at, Vector2.ONE * (100.0 + 330.0 * grow), Color(pal.mid, fade), tick * 0.08)
		FX._sprite(on, "ring", Vector2(p.x, floor_y), Vector2(120.0 + 520.0 * grow, 30.0 + 90.0 * grow), Color(pal.core, fade))
		for n in 18:
			var d := Vector2.from_angle(n * TAU / 18.0) * (40.0 + 200.0 * grow)
			FX._sprite(on, "jet", at + d, Vector2(40.0, 110.0) * fade, Color(pal.mid, fade), d.angle() + PI / 2.0)
