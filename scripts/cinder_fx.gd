extends RefCounted
## Cinder's look: a scarf that burns, an ember in the chest and the fire of its
## powers. Drawing only: nothing here changes the fight.

const Moves := preload("res://scripts/sim/moves.gd")
const Anim := preload("res://scripts/anim.gd")

const DEEP := Color("c81e0a")
const FLAME := Color("ff7a1a")
const BRIGHT := Color("ffd23f")
const SCARF_LINKS := 10

## The scarf, drawn behind the figure: it streams against the way Cinder moves,
## and in a Scarf Whip it lashes out to the full reach of the hit.
static func scarf(on: CanvasItem, p, neck: Vector2, tick: int, alpha: float) -> void:
	var whip := 0.0
	if p.state == "attack" and p.move == "scarf_whip":
		var ph := Anim.phase(Moves.MOVES.scarf_whip, p.t)
		whip = smoothstep(0.5, 1.0, ph) * (1.0 - smoothstep(2.0, 2.8, ph))
	var points := PackedVector2Array([neck])
	for n in range(1, SCARF_LINKS):
		var k := float(n) / (SCARF_LINKS - 1)
		var wave := sin(tick * 0.35 - n * 0.9) * (2.0 + n * 0.9)
		var trail := Vector2(-p.face * n * 6.5 - p.vx * n * 0.9, wave + n * 2.2 + p.vy * n * 0.7)
		var lash := Vector2(p.face * k * float(Moves.MOVES.scarf_whip.reach), sin(k * PI) * -26.0)
		points.append(neck + trail.lerp(lash, whip))
	for n in SCARF_LINKS - 1:
		var k := float(n) / (SCARF_LINKS - 1)
		on.draw_line(points[n], points[n + 1], Color(DEEP.lerp(FLAME, k), alpha), 11.0 - 8.0 * k, true)
		_flame(on, points[n + 1], 2.0 + 5.0 * k * (1.0 + whip), tick + n * 3, alpha * 0.75)

## The ember in the chest, brighter with Heat, and the flames a hot fighter gives off.
static func heat(on: CanvasItem, p, neck: Vector2, hip: Vector2, feet: Array, tick: int, alpha: float) -> void:
	var h: float = p.ki / 100.0
	var core := neck.lerp(hip, 0.35)
	var beat := 1.0 + 0.2 * sin(tick * (0.1 + 0.4 * h))
	on.draw_circle(core, (5.0 + 8.0 * h) * beat, Color(FLAME, (0.2 + 0.4 * h) * alpha))
	on.draw_circle(core, (2.5 + 2.5 * h) * beat, Color(BRIGHT, alpha))
	if h >= 0.6:
		for n in feet.size():
			_flame(on, feet[n], 5.0 + 6.0 * (h - 0.6), tick + n * 7, alpha)
	if h >= 1.0:
		for n in 4:
			_flame(on, neck + Vector2(sin(tick * 0.2 + n * 2.1) * 24.0, fposmod(n * 31.0 - tick * 2.0, 80.0) - 20.0), 4.0, tick + n, 0.8 * alpha)

## The fire of the dash and of each power. `floor_y` is the stage floor.
static func powers(on: CanvasItem, p, floor_y: float, tick: int) -> void:
	var at := Vector2(p.x, floor_y - p.y - 60.0)
	if p.flare > 0:
		for n in 7:
			var back := Vector2(-p.flare_dir * (18.0 + n * 16.0), sin(tick * 0.9 + n * 1.7) * 7.0)
			_flame(on, at + back, 15.0 - n * 1.7, tick + n, 0.85 - n * 0.1)
	if p.state != "attack":
		return
	var mv: Dictionary = Moves.MOVES[p.move]
	var ph := Anim.phase(mv, p.t)
	if p.move == "fire_pillar" and ph >= 0.9 and ph < 2.6:
		var fade := 1.0 - smoothstep(1.8, 2.6, ph)
		var base := Vector2(p.x + p.face * 55.0, floor_y)
		for layer in [[46.0, DEEP], [30.0, FLAME], [13.0, BRIGHT]]:
			var wide: float = layer[0] * (1.0 + 0.1 * sin(tick * 0.9 + layer[0]))
			on.draw_rect(Rect2(base.x - wide * 0.5, floor_y - 190.0, wide, 190.0), Color(layer[1], 0.7 * fade))
		for n in 6:
			_flame(on, base + Vector2(sin(n * 2.3) * 20.0, -fposmod(n * 37.0 + tick * 7.0, 190.0)), 10.0, tick + n, fade)
	elif p.move == "comet" and ph >= 0.8:
		var way := Vector2(-p.face * 0.65, -0.76)
		for n in 7:
			_flame(on, at + Vector2(p.face * 30.0, 30.0) + way * n * 17.0, 17.0 - n * 2.0, tick + n, 0.9 - n * 0.1)
	elif p.move == "supernova" and ph < 1.0:
		# Drawing in: embers fall toward the chest.
		for n in 12:
			var d := Vector2.from_angle(n * TAU / 12.0 + tick * 0.05) * 90.0 * (1.0 - fposmod(ph * 2.0 + n * 0.13, 1.0))
			_flame(on, at + d, 5.0, tick + n, 0.9)
	elif p.move == "supernova" and ph < 2.6:
		var k := (ph - 1.0) / 1.6
		var r := 30.0 + 150.0 * minf(1.0, k * 2.2)
		on.draw_circle(at, r, Color(FLAME, 0.35 * (1.0 - k)))
		on.draw_circle(at, r * 0.55, Color(BRIGHT, 0.5 * (1.0 - k)))
		on.draw_arc(at, r, 0.0, TAU, 48, Color(1, 1, 1, 1.0 - k), 5.0)
		for n in 16:
			_flame(on, at + Vector2.from_angle(n * TAU / 16.0) * r, 11.0 * (1.0 - k), tick + n, 1.0 - k)

## A small tongue of fire, pointing up and flickering.
static func _flame(on: CanvasItem, at: Vector2, size: float, tick: int, alpha: float) -> void:
	if size < 1.0 or alpha <= 0.0:
		return
	var lick := 1.6 + 0.6 * sin(tick * 0.7)
	var sway := sin(tick * 0.45) * size * 0.4
	on.draw_circle(at, size * 0.75, Color(FLAME, alpha * 0.8))
	on.draw_colored_polygon(PackedVector2Array([at + Vector2(-size * 0.7, 0), at + Vector2(sway, -size * lick), at + Vector2(size * 0.7, 0)]), Color(FLAME, alpha * 0.8))
	on.draw_circle(at, size * 0.35, Color(BRIGHT, alpha))
