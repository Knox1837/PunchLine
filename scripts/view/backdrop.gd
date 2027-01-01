extends RefCounted
## The sky, and the things on the stage that are not fighters.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const Hazards := Screen.Hazards
const Props := preload("res://scripts/view/props.gd")

## What hangs in the sky: a plain disc, or the stage's own scene.
static func sky(game: Screen, st: Dictionary) -> void:
	var at := Vector2(720, 110)
	match st.scene:
		"space":
			# Stars at fixed, evenly scattered spots, each twinkling at its own pace.
			for n in 80:
				var star := Vector2(fposmod(n * 0.7548777, 1.0) * 940.0 - 20.0, fposmod(n * 0.5698403, 1.0) * 330.0 - 20.0)
				var twinkle: float = 0.6 + 0.4 * sin(game.sim.tick * 0.05 + n * 1.7)
				game.draw_circle(star, 0.8 + (n % 3) * 0.5, Color(1, 1, 1, twinkle))
			earth(game, at, 46.0, st.orb)
		"snow":
			# A pale sun behind haze.
			for n in 3:
				game.draw_circle(at, 88.0 - n * 14.0, Color(st.orb, 0.08))
			game.draw_circle(at, 46, st.orb)
		_:
			game.draw_circle(at, 46, st.orb)


## The Earth seen from the Moon: sea, land, cloud and a night side.
static func earth(game: Screen, at: Vector2, r: float, sea: Color) -> void:
	game.draw_circle(at, r + 5.0, Color(0.5, 0.75, 1.0, 0.2))
	game.draw_circle(at, r, sea)
	for land in [[-14, -16, 15], [-22, 6, 10], [8, -4, 12], [16, 16, 11], [-4, 24, 8], [20, -22, 7]]:
		game.draw_circle(at + Vector2(land[0], land[1]), land[2], Color("3f9b4b"))
	for cloud in [[30.0, -0.9, -0.2], [22.0, 0.3, 1.1], [36.0, 2.2, 2.9], [14.0, 3.6, 4.6]]:
		game.draw_arc(at, cloud[0], cloud[1], cloud[2], 12, Color(1, 1, 1, 0.8), 5.0)
	# The night side: from the right-hand edge in to a curved terminator.
	var night := PackedVector2Array()
	for n in 17:
		night.append(at + Vector2.from_angle(-PI / 2 + PI * n / 16.0) * r)
	for n in range(15, 0, -1):
		var a: float = -PI / 2 + PI * n / 16.0
		night.append(at + Vector2(cos(a) * r * 0.3, sin(a) * r))
	game.draw_colored_polygon(night, Color(0, 0, 0.06, 0.62))


static func ellipse(game: Screen, at: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for n in 24:
		pts.append(at + Vector2(cos(n * TAU / 24.0) * rx, sin(n * TAU / 24.0) * ry))
	game.draw_colored_polygon(pts, color)


## A pickup: a green bean, a golden orb or a kunai, bobbing, blinking when about to vanish.
static func item(game: Screen, it: Dictionary) -> void:
	if it.ttl < 120 and (it.ttl / 6) % 2 == 0:
		return
	var at := Vector2(it.x, Sim.FLOOR - it.y - 14.0 - 3.0 * sin(game.sim.tick * 0.12))
	if it.kind == "kunai":
		# Point down, as if stuck in the ground.
		Props.glow(game, at, 14.0, Color("9db4ff"))
		Props.kunai(game, at + Vector2(-3.0, -6.0), Vector2(0.3, 0.954), 1.3)
	elif it.kind == "senzu":
		Props.glow(game, at, 16.0, Color("7dff7d"))
		game.draw_circle(at, 7.0, Color("4fbf3a"))
		game.draw_arc(at, 7.0, 0.0, TAU, 16, Color("d6ffb0"), 2.0)
	else:
		Props.glow(game, at, 20.0, Color("ffd23f"))
		game.draw_circle(at, 9.0, Color("ffe680"))
		game.draw_arc(at, 9.0, 0.0, TAU, 16, Color.WHITE, 2.0)


## The geyser's telegraph: the floor glows and pulses faster as the eruption nears.
static func geyser_warning(game: Screen) -> void:
	var hz: Dictionary = game.sim.hazard
	if hz.is_empty() or Hazards.erupting(hz):
		return
	var k: float = float(hz.t) / Hazards.WARN
	var pulse: float = 0.5 + 0.5 * sin(hz.t * (0.15 + 0.5 * k))
	var left := Vector2(hz.x - Hazards.REACH, Sim.FLOOR)
	var wide: float = Hazards.REACH * 2.0
	# A faint column shows exactly where the lava will rise.
	game.draw_rect(Rect2(left.x, -20.0, wide, Sim.FLOOR + 20.0), Color(1.0, 0.4, 0.05, 0.06 + 0.14 * k * pulse))
	game.draw_rect(Rect2(left, Vector2(wide, 14.0)), Color(1.0, 0.35, 0.05, 0.45 + 0.5 * pulse))
	game.draw_line(left, left + Vector2(wide, 0.0), Color(1.0, 0.85, 0.35, 0.6 + 0.4 * pulse), 5.0)
	game._text("!", hz.x - 50.0, Sim.FLOOR - 200.0, 44, Color(1.0, 0.8, 0.2, 0.5 + 0.5 * pulse), 100)
	# Embers rise from the crack.
	for n in 6:
		var rise: float = fmod(hz.t * 2.0 + n * 23.0, 90.0)
		var x: float = hz.x + (n - 2.5) * Hazards.REACH * 0.36
		game.draw_circle(Vector2(x, Sim.FLOOR - rise), 2.5, Color(1.0, 0.6, 0.1, k * (1.0 - rise / 90.0)))


## The eruption: a column of lava that shoots up, then thins out and fades.
static func geyser(game: Screen) -> void:
	var hz: Dictionary = game.sim.hazard
	if not Hazards.erupting(hz):
		return
	var k: float = float(hz.t - Hazards.WARN) / Hazards.ACTIVE
	var height: float = 460.0 * minf(1.0, k * 5.0)
	var fade: float = minf(1.0, (1.0 - k) * 3.0)
	for layer in [[1.0, Color("c1280a")], [0.7, Color("ff6a00")], [0.4, Color("ffd23f")], [0.15, Color.WHITE]]:
		var w: float = Hazards.REACH * 2.0 * layer[0] * (1.0 + 0.06 * sin(game.sim.tick * 0.9 + layer[0] * 7.0))
		game.draw_rect(Rect2(hz.x - w * 0.5, Sim.FLOOR - height, w, height), Color(layer[1], fade * 0.85))
