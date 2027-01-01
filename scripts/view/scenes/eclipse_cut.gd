extends RefCounted
## The Kicker's Eclipse, full screen. Everything is laid out facing right, and the
## whole picture is mirrored when he faces left.

const Props := preload("res://scripts/view/props.gd")
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const NinjaLook := preload("res://scripts/fighters/ninja/look.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")
const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")
const CinderFX := preload("res://scripts/fighters/cinder/fx.gd")

const GOLD := Color("ffd23f")
const EMBER := Color("ff8a3d")
const CORONA := Color("c79bff")
const NIGHT := Color("0a0518")
const INK := Color("0a0814")
const LIMB := 66.0       # how thick a limb is in the close-up
const HAND_DROP := 40.0  # the close-up hand sits this far down, clear of their chin
const CLOSE_UP := 6.4    # how many times life size their head is there

# Poses used nowhere else: [neck, hip, hand1, hand2, foot1, foot2], as in anim_data.gd.
const SPLIT := [-32, -76, 0, -52, -52, -54, -30, -34, 40, -108, -6, -2]
const KICKS := {
	"lance": [-40, -66, -2, -58, -18, -80, -58, -48, 62, -62, 4, -30],
	"hook": [14, -92, 0, -52, 38, -76, 30, -56, -54, -94, 10, -4],
	"split": [0, -102, 0, -58, -38, -106, 38, -106, 62, -66, -62, -66],
	"knee": [2, -96, -4, -54, 32, -92, -28, -70, 10, -40, -40, -14],
	"heel": [-14, -86, 0, -50, -40, -70, -30, -98, 44, -110, -8, -2],
	"handstand": [2, -24, 0, -68, 24, -2, -22, -2, 46, -104, -24, -116],
	"stomp": [-8, -100, 0, -60, -36, -108, 30, -112, 28, -8, 8, -14],
}
# One per beat: kick, way he faces, turn of the whole body.
const FLURRY := [
	["lance", 1, 0.0], ["hook", 1, 0.0], ["knee", -1, -0.4], ["heel", -1, 0.5], ["handstand", 1, 0.0],
	["stomp", 1, 0.0], ["lance", -1, 0.7], ["split", 1, -0.4], ["hook", -1, -0.8], ["heel", 1, 1.0],
]
const BENT := [24, -72, -8, -46, 42, -34, 30, -26, 26, -18, 6, -4]
const ARCH := [-32, -80, 2, -50, -58, -66, -48, -102, 28, -24, 12, -6]
const SLUMP := [-6, -83, 0, -45, 12, -50, -16, -54, 12, 0, -14, 0]
const BLOWN := [36, -70, -4, -52, 64, -80, 58, -50, -50, -44, -40, -16]
const STAND := [0, -90, 0, -48, 14, -74, -10, -66, 22, 0, -22, 0]
const LAND := [8, -62, -4, -28, 30, -30, -28, -30, 30, 0, -32, 0]
const SET := [4, -80, -6, -43, 38, -70, -14, -52, 32, 0, -34, 0]
const PUNCHED := [16, -78, 5, -42, 47, -71, -30, -56, 32, 0, -34, 0]   # hips driven in behind it
const RECOIL := [-34, -74, 10, -50, -52, -104, -62, -56, 24, -6, 48, -24]

static func draw(game) -> void:
	var c: Dictionary = game.sim.cine
	var t: int = c.t
	var i: int = c.owner
	var jolt := 0.0
	if t < Eclipse.FLURRY:
		jolt = maxf(0.0, 14.0 - t)
	elif t < Eclipse.TOTALITY:
		for beat in Eclipse.BEATS:
			if t >= beat:
				jolt = maxf(0.0, 9.0 - (t - beat) * 2.0)
	elif t >= Eclipse.PUNCH:
		jolt = maxf(0.0, 24.0 - (t - Eclipse.PUNCH) * 0.7)
	var m := Transform2D.IDENTITY
	if game.sim.fighters[i].face < 0:
		m = Transform2D(Vector2(-1, 0), Vector2(0, 1), Vector2(900, 0))
	m.origin += Vector2(sin(t * 3.7), cos(t * 4.3)) * jolt
	game.draw_set_transform_matrix(m)
	if t < Eclipse.FLURRY:
		_rise(game, m, i, t)
	elif t < Eclipse.TOTALITY:
		_flurry(game, m, i, t)
	elif t < Eclipse.CLOSE:
		_stillness(game, m, i, t)
	elif t < Eclipse.PUNCH + Eclipse.SNAP:
		_close_up(game, m, i, t)
	elif t < Eclipse.PUNCH + Eclipse.SNAP + 10:
		_impact_frame(game, m, i, t - Eclipse.PUNCH - Eclipse.SNAP)
	else:
		_aftermath(game, m, i, t - Eclipse.PUNCH - Eclipse.SNAP - 10)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 56.0 * minf(1.0, (t + 1) / 6.0)
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	_words(game, m, i, t)

## The first kick carries them both up into the evening sky.
static func _rise(game, m: Transform2D, i: int, t: int) -> void:
	_sky(game, 0.0)
	_sun(game, Vector2(450, 250 + t * 5.0), 150.0)
	_rush(game, t, 40.0, Color(1, 0.9, 0.75, 0.35))
	var climb := maxf(0.0, t - 7.0)
	var foot := Vector2(470 - climb * 1.0, 210 + climb * 1.5)
	var foe_at := Vector2(486 + climb * 1.6, 188 - climb * 1.2)
	var dim: Color = game.TINTS[1 - i]
	_figure(game, m, 1 - i, -1, ARCH, -climb * 0.16, 2.0, foe_at, [0, 2, 0.4], dim, 1.0)
	var fig := _make(game, i, 1, SPLIT, 0.0)
	# Gold ribbons trace the arc the foot has just swept.
	for n in 10:
		fig.anim.rot = n * 0.2
		fig.anim.ribbons.append([fig.anim.joint(fig.doll, 8), fig.anim.joint(fig.doll, 10)])
	fig.anim.rot = 0.0
	_show(game, m, fig, 2.2, foot, [8, 8, 0.0], game.TINTS[i], 1.0)
	if t < 12:
		_burst(game, foot, 1.0 - t / 12.0, 220.0)
		game.draw_rect(Rect2(-40, -40, 980, 600), Color(1, 1, 1, maxf(0.0, 0.9 - t * 0.14)))

## Kicks from every side, each painting a crescent, while the moon crosses the sun.
static func _flurry(game, m: Transform2D, i: int, t: int) -> void:
	var k := clampf((t - Eclipse.FLURRY) / float(Eclipse.TOTALITY - Eclipse.FLURRY), 0.0, 1.0)
	_sky(game, k)
	var sun := Vector2(450, 282)
	_sun(game, sun, 138.0)
	# The moon creeps in, a push with every kick.
	var landed := 0
	for beat in Eclipse.BEATS:
		if t >= beat:
			landed += 1
	var shove := landed / float(Eclipse.BEATS.size())
	game.draw_circle(sun + Vector2((1.0 - shove) * 300.0, (shove - 1.0) * 50.0), 134.0, _top(k))
	_rush(game, t, 14.0, Color(1, 0.85, 0.9, 0.18))

	for n in landed:
		var age: int = t - Eclipse.BEATS[n]
		var from := n * 2.4 - 1.2
		var sweep: float = 2.5 * minf(1.0, (age + 1) / 4.0) * (1.0 if n % 2 == 0 else -1.0)
		var bright: float = maxf(0.45, 1.0 - age / 30.0)
		_crescent(game, sun, 116.0 + (n % 3) * 14.0, from, sweep, 17.0, Color(EMBER, 0.6 * bright))
		_crescent(game, sun, 118.0 + (n % 3) * 14.0, from, sweep, 7.0, Color(GOLD, bright))

	var since: int = t - Eclipse.BEATS[landed - 1] if landed > 0 else 99
	var hit := maxf(0.0, 1.0 - since / 10.0)
	var foe_pose: Array = BENT if landed % 2 == 1 else ARCH
	var chest := sun + Vector2(sin(landed * 2.1), cos(landed * 1.7)) * 16.0 * hit
	_figure(game, m, 1 - i, -1, foe_pose, sin(landed * 2.3) * 0.7, 1.9, chest, [0, 2, 0.5], game.TINTS[1 - i], 1.0)

	if landed == 0:
		return
	# The kicks before this one linger as afterimages.
	for back in [2, 1]:
		var n: int = landed - 1 - back
		if n >= 0:
			_flurry_kick(game, m, i, n, chest, 0.12 if back == 2 else 0.22, 0.0)
	_flurry_kick(game, m, i, landed - 1, chest, 1.0, hit)
	_burst(game, chest - Vector2(FLURRY[landed - 1][1] * 22.0, 0.0), hit, 80.0)
	if since < 2:
		game.draw_rect(Rect2(-40, -40, 980, 600), Color(1, 1, 1, 0.3))

static func _flurry_kick(game, m: Transform2D, i: int, n: int, chest: Vector2, alpha: float, hit: float) -> void:
	var kick: Array = FLURRY[n]
	var fig := _make(game, i, kick[1], KICKS[kick[0]], kick[2])
	if alpha >= 1.0:
		for s in 8:
			fig.anim.rot = kick[2] - s * 0.17
			fig.anim.ribbons.append([fig.anim.joint(fig.doll, 8), fig.anim.joint(fig.doll, 10)])
		fig.anim.rot = kick[2]
	# Pinned by the striking foot, so every kick lands; it draws back after.
	var out := Vector2(-kick[1] * (22.0 + (1.0 - hit) * 16.0), 0.0)
	_show(game, m, fig, 1.75, chest + out, [8, 8, 0.0], game.TINTS[i], alpha)

## Totality: he lands, waits, and rests his fingertips on their chest.
static func _stillness(game, m: Transform2D, i: int, t: int) -> void:
	var since: int = t - Eclipse.TOTALITY
	game.draw_rect(Rect2(-40, -40, 980, 600), NIGHT)
	var zoom := smoothstep(30.0, 46.0, float(since))
	var size := lerpf(1.9, 3.3, zoom)
	var fist := Vector2(lerpf(430.0, 420.0, zoom), lerpf(285.0, 270.0, zoom))
	_corona(game, Vector2(450, 236), lerpf(134.0, 175.0, zoom), t, 1.0)
	# The last of the crescents is drawn into the corona.
	if since < 12:
		var k := 1.0 - since / 12.0
		for n in 10:
			_crescent(game, Vector2(450, 282.0 - since * 3.8), 134.0 + (116.0 + (n % 3) * 14.0 - 134.0) * k, n * 2.4 - 1.2, 2.5 * k, 8.0 * k, Color(GOLD, k))
	var floor_y := fist.y + 70.0 * size
	game.draw_rect(Rect2(-40, floor_y, 980, 600), Color(0.07, 0.04, 0.13))
	game.draw_line(Vector2(-40, floor_y), Vector2(940, floor_y), Color(CORONA, 0.5), 2.0)

	# He drops in, sinks, rises into the stance.
	var pose: Array = LAND
	var drop := 0.0
	if since < 10:
		drop = -(1.0 - since / 10.0) * 420.0
	elif since > 18:
		pose = Anim.blend(LAND, SET, smoothstep(18.0, 34.0, float(since)))
	if since >= 10 and since < 26:
		for n in 10:
			var side := -1.0 if n % 2 == 0 else 1.0
			var at := Vector2(fist.x - 110.0 + side * (20.0 + (n / 2) * 12.0 + since * 4.0), floor_y - (n % 3) * 6.0)
			game.draw_circle(at, 10.0 + since * 0.5, Color(0.6, 0.55, 0.75, 0.5 * (1.0 - (since - 10) / 16.0)))
	# They fall to meet the fist.
	var fall := smoothstep(16.0, 32.0, float(since))
	var chest := fist + Vector2(22.0 * size, -(1.0 - fall) * 380.0)
	_figure(game, m, 1 - i, -1, Anim.blend(ARCH, SLUMP, fall), (1.0 - fall) * -1.4, size, chest, [0, 2, 0.3], game.TINTS[1 - i], 1.0)

	var fig := _make(game, i, 1, pose, 0.0)
	var hand := Vector2(SET[4] - SET[2], SET[5] - SET[3])   # the hand, from the hip
	var hip := fist - hand * size + Vector2(0, drop)
	_show(game, m, fig, size, hip, [2, 2, 0.0], game.TINTS[i], 1.0)
	if since > 32:
		var tip := fist + Vector2(15.0 * size, -2.0 * size)
		game.draw_line(fist, tip, INK, 8.0 * size)
		game.draw_line(fist, tip, game.TINTS[i], 5.0 * size)
	# Dust and embers hang in the air.
	for n in 24:
		var at := Vector2(fposmod(n * 263.0, 900.0), fposmod(n * 131.0 - since * (0.3 + (n % 3) * 0.2), 420.0) + 50.0)
		game.draw_circle(at, 1.5 + n % 3, Color(CORONA if n % 2 == 0 else GOLD, 0.6))

## The inch: fingertips on the chest, the hand curls into a fist, and it goes.
static func _close_up(game, m: Transform2D, i: int, t: int) -> void:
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
	var color: Color = game.TINTS[1 - i]
	var edge := INK
	var eye := Color.WHITE
	var fire: Dictionary = CinderFX.palette(color)
	var fiery: bool = kit.get("heat", false)
	if fiery:
		color = fire.coal
		edge = fire.outer
		eye = fire.coal
	if kit.sword:   # the katana rides on their back
		game.draw_set_transform_matrix(m * Transform2D(0.0, Vector2.ONE * CLOSE_UP, 0.0, spine[1]))
		Props.katana(game, Vector2(13, -20), Vector2(-11, 42))
		game.draw_set_transform_matrix(m)
	_limb(game, [spine[1], Vector2(752, 378), Vector2(716, 540)], LIMB, color.darkened(0.35), edge)
	_limb(game, spine, LIMB, color, edge)
	if fiery:
		game.draw_polyline(PackedVector2Array(spine), fire.mid, 22.0, true)
		game.draw_polyline(PackedVector2Array(spine), fire.core, 8.0, true)
	game.draw_circle(head, 106.0, edge)
	game.draw_circle(head, 96.0, color)
	# Drawn life size and blown up, so the features match the fight.
	game.draw_set_transform_matrix(m * Transform2D(0.0, Vector2.ONE * CLOSE_UP, 0.0, head))
	if fiery:
		CinderFX.head(game, Vector2.ZERO, fire, 1.0)
	if kit.get("kicker", false):
		KickerLook.hair(game, Vector2.ZERO, -1.0, 0.0, 1.0)
	if kit.sword:
		NinjaLook.headband(game, Vector2.ZERO, func(x: float, y: float) -> Vector2: return Vector2(-x, y), 1.0)
	game.draw_line(Vector2(-3, -4), Vector2(-14, -3), eye, 4.0)
	game.draw_set_transform_matrix(m)

## A thick jointed line with an ink edge.
static func _limb(game, points: Array, width: float, color: Color, edge := INK) -> void:
	for pass_no in 2:
		var w := width + 12.0 if pass_no == 0 else width
		var c := edge if pass_no == 0 else color
		for n in range(1, points.size()):
			game.draw_line(points[n - 1], points[n], c, w, true)
		for p in points:
			game.draw_circle(p, w * 0.5, c)

## The punch: black on white, then white on black.
static func _impact_frame(game, m: Transform2D, i: int, since: int) -> void:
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
static func _aftermath(game, m: Transform2D, i: int, since: int) -> void:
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

## The lines of text, drawn the right way round whichever side he is on.
static func _words(game, m: Transform2D, i: int, t: int) -> void:
	if t >= Eclipse.FLURRY and t < Eclipse.TOTALITY:
		var landed := 0
		var since := 0
		for beat in Eclipse.BEATS:
			if t >= beat:
				landed += 1
				since = t - beat
		if landed > 0:
			var pop := maxf(0.0, 1.0 - since / 6.0)
			game._text("%d KICK%s" % [landed, "" if landed == 1 else "S"], 600, 108, int(34 + 20 * pop), GOLD, 280)
	elif t >= Eclipse.TOTALITY and t < Eclipse.CLOSE:
		var since: int = t - Eclipse.TOTALITY
		if since > 20:
			game._text("NO KICK THIS TIME.", 0, 112, 30, Color(1, 1, 1, smoothstep(20.0, 28.0, float(since))), 900)
	elif t >= Eclipse.CLOSE and t < Eclipse.PUNCH:
		var shown := smoothstep(24.0, 30.0, float(t - Eclipse.CLOSE))
		var inch: Vector2 = m * Vector2(500, 455)
		for off in [Vector2(3, 3), Vector2.ZERO]:
			game._text("1 INCH", inch.x - 100.0 + off.x, 455 + off.y, 32, Color(INK if off != Vector2.ZERO else Color.WHITE, shown), 200)
	elif t >= Eclipse.PUNCH + Eclipse.SNAP + 14:
		var since: int = t - Eclipse.PUNCH - Eclipse.SNAP - 14
		var grow := 1.0 + maxf(0.0, (10 - since) / 7.0)
		for off in [Vector2(5, 5), Vector2.ZERO]:
			game._text("ECLIPSE", off.x, 438 + off.y, int(76 * grow), INK if off != Vector2.ZERO else CORONA.lightened(0.3), 900)
		game._text("ONE INCH PUNCH", 0, 462, 20, Color.WHITE, 900)
	else:
		if t < Eclipse.FLURRY and t > 12:
			game._text("%s: ECLIPSE" % game.sim.fighters[i].title.to_upper(), 0, 40, 20, game.TINTS[i], 900)

static func _top(k: float) -> Color:
	return Color("3a1c5c").lerp(NIGHT, k)

## Dusk, falling into night as k goes from 0 to 1.
static func _sky(game, k: float) -> void:
	var low := Color("ff6a3d").lerp(Color("2a1148"), k)
	for n in 12:
		game.draw_rect(Rect2(-40, n * 47 - 40, 980, 48), _top(k).lerp(low, pow(n / 11.0, 1.4)))

static func _sun(game, at: Vector2, r: float) -> void:
	for n in 5:
		game.draw_circle(at, r * (1.5 - n * 0.1), Color(1.0, 0.65, 0.3, 0.07))
	game.draw_circle(at, r, Color("ffc15e"))
	game.draw_circle(at, r * 0.8, Color("ffe29a"))

## The ring of light round a covered sun.
static func _corona(game, at: Vector2, r: float, t: int, alpha: float) -> void:
	for n in 48:
		var a := n * TAU / 48.0
		var reach := r * (1.25 + 0.4 * absf(sin(n * 2.7 + t * 0.05)))
		game.draw_line(at + Vector2.from_angle(a) * r, at + Vector2.from_angle(a) * reach, Color(CORONA, 0.22 * alpha), 5.0)
	for n in 6:
		game.draw_circle(at, r * (1.22 - n * 0.035), Color(CORONA, 0.09 * alpha))
	game.draw_circle(at, r + 4.0, Color(1, 0.96, 0.9, alpha))
	game.draw_circle(at, r, Color(NIGHT, alpha))

static func _rush(game, t: int, speed: float, color: Color) -> void:
	for n in 34:
		var at := Vector2(fposmod(n * 263.0, 940.0) - 20.0, fposmod(n * 97.0 + t * speed, 700.0) - 100.0)
		game.draw_line(at, at + Vector2(0, 20.0 + speed * 2.0), color, 2.0 + n % 3)

## A tapered arc of light.
static func _crescent(game, at: Vector2, r: float, from: float, sweep: float, width: float, color: Color) -> void:
	if absf(sweep) < 0.2 or width < 0.5:
		return
	var outer := PackedVector2Array()
	var inner := PackedVector2Array()
	for n in 17:
		var u := 0.02 + 0.96 * n / 16.0
		var d := Vector2.from_angle(from + sweep * u)
		var w := width * sin(PI * u)
		outer.append(at + d * (r + w * 0.5))
		inner.append(at + d * (r - w * 0.5))
	inner.reverse()
	outer.append_array(inner)
	game.draw_colored_polygon(outer, color)

static func _burst(game, at: Vector2, k: float, size: float) -> void:
	if k <= 0.0:
		return
	for n in 12:
		var spoke := Vector2.from_angle(n * TAU / 12.0 + 0.15)
		var length := size if n % 2 == 0 else size * 0.6
		game.draw_line(at + spoke * length * (1.0 - k), at + spoke * length, Color(1.0, 0.9, 0.55, k), 10.0 * k + 1.0)
	game.draw_circle(at, size * 0.2 * k, Color(1, 1, 1, k))

static func _fist(game, at: Vector2, size: float, color: Color) -> void:
	game.draw_circle(at, 8.0 * size, INK)
	game.draw_circle(at, 6.0 * size, color)
	for n in 3:
		var a := at + Vector2(3.5, -3.0 + n * 3.0) * size
		game.draw_line(a, a + Vector2(2.5, 0.0) * size, INK, size)

## A stand-in for fighter i, so the cutscene can pose it without touching the sim.
static func _make(game, i: int, face: int, pose: Array, turn: float) -> Dictionary:
	var doll = Fighter.new(0.0, face, "", game.sim.picks[i])
	doll.y = 400.0   # well clear of the floor, which would flatten the limbs
	# "attack" hangs a head below the hips properly; "power" puts a katana away.
	doll.state = "power" if doll.kit.sword else "attack"
	var anim := Anim.new()
	anim.pose = pose.duplicate()
	anim.rot = turn
	return {"doll": doll, "anim": anim}

## Draws it so that the point `pin` ([joint, joint, share of the way]) is at `at`.
static func _show(game, m: Transform2D, fig: Dictionary, size: float, at: Vector2, pin: Array, color: Color, alpha: float) -> void:
	var held: Vector2 = fig.anim.joint(fig.doll, pin[0]).lerp(fig.anim.joint(fig.doll, pin[1]), pin[2])
	game.draw_set_transform_matrix(m * Transform2D(0.0, Vector2(size, size), 0.0, at - held * size))
	Figure.body(game, fig.doll, fig.anim, color, alpha, false)
	game.draw_set_transform_matrix(m)

static func _figure(game, m: Transform2D, i: int, face: int, pose: Array, turn: float, size: float, at: Vector2, pin: Array, color: Color, alpha: float) -> void:
	_show(game, m, _make(game, i, face, pose, turn), size, at, pin, color, alpha)
