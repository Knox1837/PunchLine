extends RefCounted
## Cutscenes and close-ups.

const Screen := preload("res://scripts/view/screen.gd")
const Powers := Screen.Powers
const Sim := Screen.Sim
const FX := Screen.FX
const TINTS := Screen.TINTS
const Anim := Screen.Anim
const Ninja := Screen.Ninja
const Clash := Screen.Clash
const Figure := preload("res://scripts/view/figure.gd")
const Props := preload("res://scripts/view/props.gd")

## The caster's face, filling the screen.
static func volcano_view(game: Screen) -> Transform2D:
	var p = game.sim.fighters[game.sim.cine.owner]
	var k: float = game.sim.cine.t / float(Powers.VOLCANO_CUT)
	var size := 3.6 + 2.4 * k
	var at := Vector2(450.0 - p.face * 90.0, 270.0)
	at += Vector2(sin(game.sim.cine.t * 2.3), cos(game.sim.cine.t * 1.9)) * 5.0 * k
	return Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - p.y - Powers.EYES) * size)


static func volcano_cut(game: Screen) -> void:
	var i: int = game.sim.cine.owner
	var t: int = game.sim.cine.t
	var k := t / float(Powers.VOLCANO_CUT)
	game.draw_set_transform(Vector2.ZERO)
	FX.volcano_backdrop(game, t, k)
	game.draw_set_transform_matrix(volcano_view(game))
	Figure.fighter(game, i)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * minf(1.0, t / 10.0)
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	if t > 30:
		var grow := 1.0 + maxf(0.0, (42 - t) / 12.0)
		game._text("VOLCANO BEAM", 0, 440, int(58 * grow), Color("ffb01f"), 900)
	game._text("%s HAS FULL KI" % game.sim.fighters[i].title.to_upper(), 0, 40, 20, TINTS[i], 900)


## Flash Cut: the Ninja in close-up over speed lines, sliding the blade from its scabbard.
## The cut itself is left for the stage.
static func flash_cut(game: Screen) -> void:
	var i: int = game.sim.cine.owner
	var p = game.sim.fighters[i]
	var t: int = game.sim.cine.t
	var span: int = game.sim.cine.len
	var k := t / float(span)
	game.draw_set_transform(Vector2.ZERO)
	game.draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.05, 0.12))
	for n in 28:
		var a := n * TAU / 28.0 + 0.1
		var near := 120.0 + 60.0 * fmod(n * 7.0, 5.0) + t * 6.0
		game.draw_line(Vector2(450, 270) + Vector2.from_angle(a) * near, Vector2(450, 270) + Vector2.from_angle(a) * (near + 260.0), Color(TINTS[i], 0.35), 2.0)
	# The crouched figure and its scabbard fill the space between the bars.
	var size := 2.5 + 0.4 * k
	var at := Vector2(450.0 - p.face * 30.0, 252.0)
	game.draw_set_transform_matrix(Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - p.y - 52.0) * size))
	Figure.fighter(game, i)
	# The steel catches the light as it first shows.
	var glint := 1.0 - absf(t - 10.0) / 6.0
	if glint > 0.0:
		var mouth: Vector2 = game.anims[i].joint(p, 2) + Vector2(p.face * (Anim.MOUTH.x + 4.0), Anim.MOUTH.y)
		for spoke in [Vector2(11, 0), Vector2(0, 11), Vector2(3, 3), Vector2(3, -3)]:
			game.draw_line(mouth - spoke * glint, mouth + spoke * glint, Color(1, 1, 1, glint), 1.0)
		game.draw_circle(mouth, 2.0 * glint, Color.WHITE)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * minf(1.0, t / 8.0)
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	if t > span - 24:
		var grow := 1.0 + maxf(0.0, (span - 16 - t) / 16.0)
		game._text("FLASH CUT", 0, 456, int(40 * grow), Color("8fe0ff"), 900)


## A kunai striking home while its thrower holds a Rasengan: the one struck in
## close-up, the blade flying in, then the thrower diving on it from above.
static func kunai_cut(game: Screen) -> void:
	var i: int = game.sim.cine.owner
	var p = game.sim.fighters[1 - i]
	var t: int = game.sim.cine.t
	var from: float = p.face   # the side of the screen the blade comes from
	var since := float(t - Ninja.MARK_IMPACT)
	if t >= Ninja.MARK_STRIKE:
		slam_cut(game)
		bars(game, t)
		return
	var warped := float(t - Ninja.MARK_WARP)
	var dive := clampf(warped / (Ninja.MARK_STRIKE - Ninja.MARK_WARP), 0.0, 1.0)
	game.draw_set_transform(Vector2.ZERO)
	game.draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.05, 0.12).lerp(Color(0.0, 0.2, 0.26), dive))
	# Speed lines run the way the blade flies, then the way the dive falls.
	var run := Vector2(-from, 0.0) if warped < 0.0 else Vector2(from * 0.6, 0.8).normalized()
	for n in 40:
		var start := Vector2(fposmod(n * 263.0, 1300.0) - 200.0, fposmod(n * 97.0, 700.0) - 90.0)
		start += run * t * 60.0
		start = Vector2(fposmod(start.x + 200.0, 1300.0) - 200.0, fposmod(start.y + 90.0, 700.0) - 90.0)
		game.draw_line(start, start + run * (180.0 + 120.0 * dive), Color(TINTS[i].lerp(Color.WHITE, dive * 0.5), 0.35), 2.0 + 2.0 * dive)
	# The camera pulls out and tilts up as the Ninja appears, to show the height.
	var tilt := smoothstep(0.0, 6.0, warped)
	var size := lerpf(2.4 + 0.3 * minf(1.0, t / float(Ninja.MARK_WARP)), 1.5, tilt)
	var chest := Vector2(450.0, lerpf(270.0, 385.0, tilt))
	if since >= 0.0:
		chest.x += sin(t * 2.6) * maxf(0.0, 10.0 - since * 0.6)
	var height: float = game.sim.cine.y
	var view := Transform2D(0.0, Vector2(size, size), 0.0, chest - Vector2(p.x, Sim.FLOOR - p.y - height) * size)
	game.draw_set_transform_matrix(view)
	Figure.fighter(game, 1 - i)
	game.draw_set_transform(Vector2.ZERO)
	var d := Vector2(-from, 0.0)
	# The torso, wherever the flinch has put it.
	var tip: Vector2 = view * game.anims[1 - i].joint(p, 0).lerp(game.anims[1 - i].joint(p, 2), 0.4)
	if since < 0.0:
		var at := tip - d * (-since * 34.0 + 48.0)
		game.draw_line(at - d * 170.0, at - d * 40.0, Color(1, 1, 1, 0.5), 4.0)
		Props.kunai(game, at, d, 3.0)
	else:
		Props.kunai(game, tip - d * 30.0, d, 3.0)
		var k := maxf(0.0, 1.0 - since / 16.0)
		for n in 10:
			var spoke := Vector2.from_angle(n * TAU / 10.0 + 0.15)
			var length := 190.0 if n % 2 == 0 else 110.0
			game.draw_line(tip + spoke * length * (1.0 - k), tip + spoke * length, Color(1.0, 0.85, 0.4, k), 9.0 * k + 1.0)
		game.draw_circle(tip, 46.0 * k, Color(1, 1, 1, k))
	if warped >= 0.0:
		# Out of nowhere, high above and behind, falling faster all the way down.
		var target := tip + Vector2(-from * 20.0, 0.0)
		var start := target + Vector2(-from * 190.0, -190.0)
		var smoke := 1.0 - warped / 10.0
		if smoke > 0.0:
			for n in 9:
				var puff := Vector2.from_angle(n * TAU / 9.0) * (25.0 + warped * 9.0)
				game.draw_circle(start + Vector2(-from * 30.0, -10.0) + puff, 42.0 * smoke, Color(0.8, 0.78, 0.9, 0.8 * smoke))
		# Afterimages first, so the Ninja itself is on top.
		for ghost in [3, 2, 1, 0]:
			var k: float = maxf(0.0, dive - ghost * 0.11)
			var at := start.lerp(target, pow(k, 2.2))
			var orb := posed(game, i, "dive", 2.35, 75.0, size, at, [6, 6, 0.0], 1.0 if ghost == 0 else 0.3 - ghost * 0.07)
			if ghost == 0:
				game.draw_line(orb - (target - start) * 0.45 * dive, orb, Color(0.7, 0.95, 1.0, 0.5 * dive), 30.0 * dive)
				orb_light(game, orb, 26.0 + 34.0 * dive)
				Props.rasengan(game, orb, 14.0 + 10.0 * dive)
	bars(game, t)


## The dive arriving: the one struck slammed flat, the Rasengan grinding into its
## back, and everything bursting outward from there.
static func slam_cut(game: Screen) -> void:
	var i: int = game.sim.cine.owner
	var t: int = game.sim.cine.t
	var from: float = game.sim.fighters[1 - i].face
	var struck := float(t - Ninja.MARK_STRIKE)
	var jolt := Vector2(sin(t * 3.7), cos(t * 4.3)) * maxf(0.0, 16.0 - struck * 0.35)
	# Both are driven down through the first few ticks.
	var drop := clampf(struck / 4.0, 0.0, 1.0)
	var at := Vector2(450.0 - from * 20.0, lerpf(270.0, 340.0, drop)) + jolt
	var ground := at + Vector2(0.0, 55.0)
	game.draw_set_transform(Vector2.ZERO)
	game.draw_rect(Rect2(0, 0, 900, 520), Color(0.0, 0.27, 0.33))
	for n in 72:
		var a := n * TAU / 72.0 + fmod(n * 7.3, 1.0) * 0.1
		var near := 70.0 + fmod(n * 37.0, 110.0) + sin(struck * 0.9 + n * 2.1) * 30.0
		var wide := 0.008 + fmod(n * 0.618, 1.0) * 0.028
		var c := Color(0.8, 1.0, 1.0, 0.85) if n % 3 == 0 else Color(0.15, 0.78, 0.76, 0.8)
		game.draw_primitive(PackedVector2Array([at + Vector2.from_angle(a) * near, at + Vector2.from_angle(a - wide) * 1100.0, at + Vector2.from_angle(a + wide) * 1100.0]),
				PackedColorArray([Color(c, 0.0), c, c]), PackedVector2Array())
	orb_light(game, at, 300.0 + 20.0 * sin(struck * 0.8))
	# Shockwaves race out along the ground.
	game.draw_set_transform(ground, 0.0, Vector2(1.0, 0.26))
	for n in 3:
		var r := fposmod(struck * 26.0 + n * 190.0, 570.0)
		if struck * 26.0 + n * 190.0 >= 190.0 * n:
			game.draw_arc(Vector2.ZERO, 40.0 + r, 0.0, TAU, 64, Color(1, 1, 1, 0.9 * (1.0 - r / 570.0)), 20.0 * (1.0 - r / 570.0) + 3.0)
	game.draw_set_transform(Vector2.ZERO)
	var dust := maxf(0.0, 1.0 - struck / 44.0)
	for n in 16:
		var side := -1.0 if n % 2 == 0 else 1.0
		var out := 50.0 + (n / 2) * 26.0 + struck * (4.0 + n % 5)
		game.draw_circle(ground + Vector2(side * out, -(n % 3) * 12.0), 24.0 + struck * 0.8 + (n % 4) * 7.0, Color(0.85, 0.95, 0.97, 0.55 * dust))
	var size := 2.1 + 0.1 * clampf(struck / 30.0, 0.0, 1.0)
	posed(game, 1 - i, "slammed", PI / 2.0, -90.0, size, at + Vector2(0.0, 24.0), [0, 2, 0.5], 1.0)
	posed(game, i, "dive", 2.35, 75.0, size, at, [6, 6, 0.0], 1.0)
	orb_light(game, at, 62.0)
	Props.rasengan(game, at, 22.0 + 7.0 * clampf(struck / 10.0, 0.0, 1.0) + 2.0 * sin(struck * 2.0))
	for n in 14:
		var a := n * TAU / 14.0 + struck * 0.4
		game.draw_arc(at, 40.0 + 9.0 * (n % 3), a, a + 0.6, 8, Color(0.92, 0.98, 1.0, 0.9), 3.0)
	# Chunks of the floor thrown up.
	for n in 18:
		var v := Vector2((n - 8.5) * 2.4, -9.0 - (n * 5 % 11))
		var chunk := ground + v * struck + Vector2(0.0, 0.3 * struck * struck)
		var spin := n + struck * 0.3
		var r := 5.0 + (n % 4) * 3.0
		game.draw_colored_polygon(PackedVector2Array([chunk + Vector2.from_angle(spin) * r, chunk + Vector2.from_angle(spin + 2.2) * r, chunk + Vector2.from_angle(spin + 4.1) * r]), Color("0a2a33"))


## A fighter in a cutscene's own pose, turned by `turn`, placed so that the point
## `pin` ([joint, joint, share of the way between]) lands at `at` on screen.
## Returns where its free hand is.
static func posed(game: Screen, i: int, pose: String, turn: float, blade: float, size: float, at: Vector2, pin: Array, alpha: float) -> Vector2:
	var p = game.sim.fighters[i]
	var figure := Anim.new()
	figure.pose = Anim.POSES[pose].duplicate()
	figure.rot = turn
	# Diving, the head is raised to keep the eyes on the one below.
	figure.nod = -PI / 2.0 if pose == "dive" else 0.0
	figure.blade = blade
	var held: Vector2 = figure.joint(p, pin[0]).lerp(figure.joint(p, pin[1]), pin[2])
	var view := Transform2D(0.0, Vector2(size, size), 0.0, at - held * size)
	game.draw_set_transform_matrix(view)
	Figure.body(game, p, figure, TINTS[i], alpha, false)
	game.draw_set_transform(Vector2.ZERO)
	return view * figure.joint(p, 6)


## A soft white-blue light around the Rasengan.
static func orb_light(game: Screen, at: Vector2, r: float) -> void:
	for n in 6:
		game.draw_circle(at, r * (1.0 - n * 0.15), Color(0.85, 1.0, 1.0, 0.14))


static func bars(game: Screen, t: int) -> void:
	var bar := 60.0 * minf(1.0, t / 6.0)
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)


static func volcano_glow(game: Screen) -> void:
	var p = game.sim.fighters[game.sim.cine.owner]
	var k: float = game.sim.cine.t / float(Powers.VOLCANO_CUT)
	game.glow.draw_set_transform(Vector2.ZERO)
	var eye: Vector2 = volcano_view(game) * (Vector2(p.x + p.face * 8.0, Sim.FLOOR - p.y - Powers.EYES))
	FX.volcano_eyes(game.glow, eye, p.face, k, game.sim.cine.t)


## 0 = close-up panels off screen, 1 = in place.
static func close_up_slide(game: Screen) -> float:
	return smoothstep(0.0, 12.0, float(game.sim.clash.t - Clash.CUT_IN))


## Maps the stage so fighter i's head and shoulders fill its side of the screen.
static func close_up_view(game: Screen, i: int) -> Transform2D:
	var p = game.sim.fighters[i]
	var size := 3.4
	var at := Vector2(130.0 if p.face > 0 else 770.0, 225.0)
	at.x -= (1.0 - close_up_slide(game)) * 600.0 * p.face
	# A tremor of effort, the same for both layers.
	at += Vector2(sin(game.sim.tick * 2.3 + i), cos(game.sim.tick * 1.9 + i)) * 3.0
	return Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - 82.0) * size)


## Where the beams press together in the close-up.
static func close_up_point(game: Screen) -> Vector2:
	return Vector2(450.0 + 0.6 * (Clash.point(game.sim) - (game.sim.fighters[0].x + game.sim.fighters[1].x) * 0.5), 272.0)


static func close_up_beam(game: Screen, i: int) -> Dictionary:
	var p = game.sim.fighters[i]
	var hands: Vector2 = close_up_view(game, i) * game._hands(p)
	return {"at": hands, "length": maxf(0.0, (close_up_point(game).x - hands.x) * p.face), "width": 80.0 + 6.0 * sin(game.sim.tick + i)}


static func close_up_glow(game: Screen) -> void:
	game.glow.draw_set_transform(Vector2.ZERO)
	for i in 2:
		var p = game.sim.fighters[i]
		var b := close_up_beam(game, i)
		FX.beam_glow(game.glow, b.at, p.face, b.length, b.width, game.sim.tick, game._beam_color(p))
	if close_up_slide(game) >= 1.0:
		FX.clash_glow(game.glow, close_up_point(game), 48.0, game.sim.tick)


## The cutscene: both fighters straining, split across the screen.
static func close_ups(game: Screen) -> void:
	var k := close_up_slide(game)
	for i in 2:
		var left: bool = game.sim.fighters[i].face > 0
		var color: Color = [Color("4cc9ff"), Color("ff5d73")][i]
		game.draw_set_transform(Vector2((1.0 - k) * (-600.0 if left else 600.0), 0))
		var edge := -60.0 if left else 960.0
		game.draw_colored_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(500, 0), Vector2(400, 520), Vector2(edge, 520)]),
			color.darkened(0.78))
		for n in 16:
			var y := 60.0 + n * 26.0
			var run := fposmod(n * 137.0 + game.sim.tick * (14.0 + n % 5 * 5.0), 620.0) - 160.0
			var ends := Vector2(run - 130.0, run) if left else Vector2(1030.0 - run, 900.0 - run)
			# Stop the speed lines at the slanted divider.
			var wall := 500.0 - y * 100.0 / 520.0
			for axis in 2:
				ends[axis] = minf(ends[axis], wall) if left else maxf(ends[axis], wall)
			game.draw_line(Vector2(ends.x, y), Vector2(ends.y, y), Color(color, 0.35), 2.0 + n % 3 * 2.0)
	game.draw_set_transform(Vector2.ZERO)
	game.draw_line(Vector2(500, 0), Vector2(400, 520), Color(1, 1, 1, k), 7.0)
	for i in 2:
		game.draw_set_transform_matrix(close_up_view(game, i))
		Figure.fighter(game, i)
	game.draw_set_transform(Vector2.ZERO)
	for i in 2:
		var p = game.sim.fighters[i]
		var b := close_up_beam(game, i)
		FX.beam(game, b.at, p.face, b.length, b.width, game.sim.tick, game._beam_color(p))
	if k >= 1.0:
		FX.clash(game, close_up_point(game), 48.0, game.sim.tick)
	game.draw_rect(Rect2(0, 0, 900, 52.0 * k), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - 62.0 * k, 900, 62.0 * k), Color.BLACK)
	for i in 2:
		var p = game.sim.fighters[i]
		var color := Color([Color("4cc9ff"), Color("ff5d73")][i], k)
		game._text("%s   KI %d" % [p.title.to_upper(), roundi(p.ki)], 20.0 if p.face > 0 else 480.0, 500, 28, color, 400)
