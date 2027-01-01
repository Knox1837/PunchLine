extends "res://scripts/fighters/kicker/cut_art.gd"
## The Kicker's Eclipse, full screen. Everything is laid out facing right, and the
## whole picture is mirrored when he faces left.

const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")
const Close := preload("res://scripts/fighters/kicker/eclipse_close.gd")

const GOLD := Color("ffd23f")
const EMBER := Color("ff8a3d")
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
const STAND := [0, -90, 0, -48, 14, -74, -10, -66, 22, 0, -22, 0]
const LAND := [8, -62, -4, -28, 30, -30, -28, -30, 30, 0, -32, 0]
const SET := [4, -80, -6, -43, 38, -70, -14, -52, 32, 0, -34, 0]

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
		Close.close_up(game, m, i, t)
	elif t < Eclipse.PUNCH + Eclipse.SNAP + 10:
		Close.impact_frame(game, m, i, t - Eclipse.PUNCH - Eclipse.SNAP)
	else:
		Close.aftermath(game, m, i, t - Eclipse.PUNCH - Eclipse.SNAP - 10)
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
