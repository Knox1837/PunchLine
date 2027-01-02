extends "res://scripts/fighters/kicker/cut_art.gd"
## The second half of the Eclipse: the one-inch punch up close and what follows.

const Registry := preload("res://scripts/fighters/registry.gd")
const Props := preload("res://scripts/view/props.gd")
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const NinjaLook := preload("res://scripts/fighters/ninja/look.gd")
const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")

const LIMB := 66.0       # how thick a limb is in the close-up
const HAND_DROP := 40.0  # the close-up hand sits this far down, clear of their chin
const CLOSE_UP := 6.4    # how many times life size their head is there
const BLOWN := [36, -70, -4, -52, 64, -80, 58, -50, -50, -44, -40, -16]
const PUNCHED := [16, -78, 5, -42, 47, -71, -30, -56, 32, 0, -34, 0]   # hips driven in behind it
const RECOIL := [-34, -74, 10, -50, -52, -104, -62, -56, 24, -6, 48, -24]

## The inch: fingertips on the chest, the hand curls into a fist, and it goes.
static func close_up(game, m: Transform2D, i: int, t: int) -> void:
	var since: int = t - Eclipse.CLOSE
	var blow: int = t - Eclipse.PUNCH
	var mine: Color = game.TINTS[i]
	var theirs: Color = game.TINTS[1 - i]
	game.draw_rect(Rect2(-40, -40, 980, 600), NIGHT)
	_corona(game, Vector2(470, 260), 215.0, t, 1.0)
	var curl := smoothstep(12.0, 24.0, float(since))
	var push := clampf((blow + 1) / 3.0, 0.0, 1.0)
	var dent := 62.0 * clampf(blow / 3.0, 0.0, 1.0)
	var shake := Vector2.ZERO
	if blow < 0 and since > 30:
		shake = Vector2(0, (1.0 if t % 2 == 0 else -1.0) * 1.5)

	# Them, at the same scale as his arm. The torso is one line with no joint in
	# it, which bows smoothly round the knuckles.
	var spine := []
	for n in 17:
		var y := 240.0 + n * 20.0
		var u := (y - 335.0) / 70.0
		spine.append(Vector2(608.0 - (y - 250.0) * 0.08 + dent * exp(-u * u), y))
	var head := Vector2(660.0 - dent * 0.6, 166.0)
	_their_upper_body(game, m, i, spine, head)

	# His arm: bent at the elbow, which only barely opens as it strikes.
	var slide := Vector2(112.0 * push, HAND_DROP) + shake
	var elbow := Vector2(150.0 + 70.0 * push, 372.0 + HAND_DROP - 40.0 * push) + shake
	var wrist := Vector2(372, 290) + slide
	_limb(game, [Vector2(-60, 300 + HAND_DROP), elbow, wrist], LIMB, mine)
	var palm := PackedVector2Array()
	for p in [Vector2(362, 256), Vector2(436, 234), Vector2(466, 244), Vector2(466, 340), Vector2(436, 348), Vector2(362, 324)]:
		palm.append(p + slide)
	game.draw_colored_polygon(palm, mine)
	palm.append(palm[0])
	game.draw_polyline(palm, INK, 7.0)
	# Four fingers stacked: a vertical fist, as the punch is thrown.
	for n in 4:
		var y := 254.0 + n * 27.0
		var knuckle := Vector2(508, y).lerp(Vector2(482, y), curl)
		var tip := Vector2(548, y).lerp(Vector2(446, y + 5.0), curl)
		_limb(game, [Vector2(452, y) + slide, knuckle + slide, tip + slide], 22.0, mine)
	_limb(game, [Vector2(388, 254) + slide, Vector2(430, 228).lerp(Vector2(446, 240), curl) + slide,
		Vector2(478, 232).lerp(Vector2(484, 268), curl) + slide], 24.0, mine.darkened(0.15))

	if blow < 0:
		# The inch itself.
		var shown := smoothstep(24.0, 30.0, float(since))
		if shown > 0.0:
			var white := Color(1, 1, 1, shown)
			for x in [496.0, 558.0]:
				game.draw_line(Vector2(x, 400), Vector2(x, 426), white, 4.0)
			game.draw_line(Vector2(496, 413), Vector2(558, 413), white, 4.0)
		for heart in Eclipse.HEARTS:
			var beat: int = t - heart
			if beat >= 0 and beat < 12:
				var k := 1.0 - beat / 12.0
				game.draw_arc(Vector2(465, 290 + HAND_DROP), 70.0 + beat * 26.0, 0.0, TAU, 48, Color(CORONA, 0.7 * k), 3.0 + 7.0 * k)
	else:
		var at := Vector2(560.0 + dent, 292.0 + HAND_DROP)
		for n in 3:
			var q := blow - n * 2
			if q >= 0:
				game.draw_arc(at, 24.0 + q * 34.0, -1.3, 1.3, 32, Color(1, 1, 1, maxf(0.0, 1.0 - q / 8.0)), 14.0 - q)
		_burst(game, at, 1.0 - blow / float(Eclipse.SNAP + 2), 190.0)

## Their head, back and arm in close-up, dressed as whoever they are.
static func _their_upper_body(game, m: Transform2D, i: int, spine: Array, head: Vector2) -> void:
	var kit: Dictionary = game.sim.fighters[1 - i].kit
	var tint: Color = game.TINTS[1 - i]
	var look: GDScript = Registry.look_for(game.sim.fighters[1 - i].kit_id)
	var colors: Dictionary = look.closeup(tint)
	var color: Color = colors.color
	var edge: Color = colors.edge
	var eye: Color = colors.eye
	if kit.sword:   # the katana rides on their back
		game.draw_set_transform_matrix(m * Transform2D(0.0, Vector2.ONE * CLOSE_UP, 0.0, spine[1]))
		Props.katana(game, Vector2(13, -20), Vector2(-11, 42))
		game.draw_set_transform_matrix(m)
	_limb(game, [spine[1], Vector2(752, 378), Vector2(716, 540)], LIMB, color.darkened(0.35), edge)
	_limb(game, spine, LIMB, color, edge)
	look.closeup_spine(game, tint, spine)
	game.draw_circle(head, 106.0, edge)
	game.draw_circle(head, 96.0, color)
	# Drawn life size and blown up, so the features match the fight.
	game.draw_set_transform_matrix(m * Transform2D(0.0, Vector2.ONE * CLOSE_UP, 0.0, head))
	look.closeup_head(game, tint)
	if kit.sword:
		NinjaLook.headband(game, Vector2.ZERO, func(x: float, y: float) -> Vector2: return Vector2(-x, y), 1.0)
	game.draw_line(Vector2(-3, -4), Vector2(-14, -3), eye, 4.0)
	game.draw_set_transform_matrix(m)

## The punch: black on white, then white on black.
static func impact_frame(game, m: Transform2D, i: int, since: int) -> void:
	var white := since < 5
	game.draw_rect(Rect2(-40, -40, 980, 600), Color.WHITE if white else Color.BLACK)
	var color := Color.BLACK if white else Color.WHITE
	var fist := Vector2(434, 270)
	for n in 56:
		var a := n * TAU / 56.0 + fmod(n * 7.3, 1.0) * 0.1
		var near := 130.0 + fmod(n * 37.0, 120.0) - since * 6.0
		var wide := 0.006 + fmod(n * 0.618, 1.0) * 0.02
		game.draw_colored_polygon(PackedVector2Array([fist + Vector2.from_angle(a) * near,
			fist + Vector2.from_angle(a - wide) * 1000.0, fist + Vector2.from_angle(a + wide) * 1000.0]), color)
	var them := _make(game, 1 - i, -1, RECOIL, 0.0)
	them.anim.silhouette = true
	_show(game, m, them, 3.3, fist + Vector2(56.0, 0.0), [0, 2, 0.4], color, 1.0)
	var fig := _make(game, i, 1, PUNCHED, 0.0)
	fig.anim.silhouette = true
	_show(game, m, fig, 3.3, fist, [4, 4, 0.0], color, 1.0)
	_fist(game, fist, 3.3, color)

## The air gives way behind them, the corona shatters and the light comes back.
static func aftermath(game, m: Transform2D, i: int, since: int) -> void:
	var light := minf(1.0, since / 30.0)
	_sky(game, 1.0 - light)
	var sun := Vector2(450, 236)
	_sun(game, sun, 140.0)
	# The moon breaks into shards.
	for n in 22:
		var a := n * TAU / 22.0 + 0.1
		var out := Vector2.from_angle(a)
		var at := sun + out * (50.0 + (n % 4) * 26.0 + since * (7.0 + n % 5 * 2.0))
		var spin := n + since * 0.25
		var r := 24.0 + (n % 3) * 14.0
		game.draw_colored_polygon(PackedVector2Array([at + Vector2.from_angle(spin) * r,
			at + Vector2.from_angle(spin + 2.4) * r * 0.7, at + Vector2.from_angle(spin + 4.0) * r]), NIGHT)
	var pull := smoothstep(0.0, 8.0, float(since))
	var size := lerpf(3.3, 2.1, pull)
	var fist := Vector2(lerpf(434.0, 300.0, pull), 280.0)
	var floor_y := fist.y + 70.0 * size
	game.draw_rect(Rect2(-40, floor_y, 980, 600), Color(0.07, 0.04, 0.13))
	# Cracks in the world, from the knuckles out.
	var grow := minf(1.0, (since + 3) / 8.0)
	for n in 11:
		var a := -1.25 + n * 0.25
		var pts := PackedVector2Array([fist])
		for step in range(1, 7):
			var kink := a + sin(n * 5.0 + step * 2.7) * 0.22
			pts.append(pts[step - 1] + Vector2.from_angle(kink) * (45.0 + (n % 3) * 18.0) * grow)
		game.draw_polyline(pts, Color(1, 1, 1, maxf(0.0, 0.95 - since / 40.0)), maxf(1.0, 6.0 - since * 0.15))
	# The shock leaves through their back, ring after ring.
	for n in 5:
		var q := since - n * 4
		if q >= 0 and q < 26:
			var k := 1.0 - q / 26.0
			KickerLook.wind_ring(game, Vector2(fist.x + 50.0 + q * 22.0, fist.y), 30.0 + q * 9.0, Color(1, 1, 1, k), 3.0 + 12.0 * k)
	var gone := Vector2(fist.x + 70.0 + since * 30.0, fist.y - since * 3.0)
	if gone.x < 1100.0:
		for ghost in [3, 2, 1, 0]:
			_figure(game, m, 1 - i, -1, BLOWN, since * 0.18 - ghost * 0.3, 2.1, gone - Vector2(ghost * 55.0, -ghost * 5.0),
				[0, 2, 0.3], game.TINTS[1 - i], 1.0 - ghost * 0.28)
	var fig := _make(game, i, 1, PUNCHED, 0.0)
	_show(game, m, fig, size, fist, [4, 4, 0.0], game.TINTS[i], 1.0)
	_fist(game, fist, size, game.TINTS[i])
	if since < 8:
		_burst(game, fist, 1.0 - since / 8.0, 320.0)
