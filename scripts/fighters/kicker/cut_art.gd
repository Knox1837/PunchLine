extends RefCounted
## What the two halves of the Eclipse cutscene draw with: sky, sun, light and the
## stand-in fighters.

const Figure := preload("res://scripts/view/figure.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")

const CORONA := Color("c79bff")
const NIGHT := Color("0a0518")
const INK := Color("0a0814")

## A thick jointed line with an ink edge.
static func _limb(game, points: Array, width: float, color: Color, edge := INK) -> void:
	for pass_no in 2:
		var w := width + 12.0 if pass_no == 0 else width
		var c := edge if pass_no == 0 else color
		for n in range(1, points.size()):
			game.draw_line(points[n - 1], points[n], c, w, true)
		for p in points:
			game.draw_circle(p, w * 0.5, c)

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
