extends "res://scripts/fighters/entrance.gd"
## The Brawler's entrance: he crashes in with his eyes burning, then hops to loosen up.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Sim := preload("res://scripts/sim/sim.gd")

const DIP := 4        # ticks of bent knees before each warm-up hop
const HOPS := [[0, 13, 20.0], [17, 13, 24.0], [34, 16, 30.0], [54, 20, 52.0]]
const HOPS_END := 126
const EYES := 26      # the Brawler's eyes light up as he skids out of his crater
const EYES_OUT := 76


## Crashes in at an angle with his eyes burning, then hops to loosen up.
static func pose(game, f, anim, t: int, mark: float, _from: float) -> void:
	var fall := clampf(t / 22.0, 0.0, 1.0)
	var slide := 1.0 - pow(1.0 - clampf((t - 22) / 18.0, 0.0, 1.0), 2.0)
	f.x = mark - f.face * (lerpf(360.0, 90.0, fall) if t < 22 else 90.0 * (1.0 - slide))
	f.y = 420.0 * (1.0 - fall * fall)
	if t < 22:
		anim.forced = "meteor"
	elif t < 40:
		anim.forced = "skid"
		if t % 3 == 0:
			SceneKit.dust(game, Vector2(f.x + f.face * 30.0, Sim.FLOOR - 4.0), Vector2(f.face * 3.0, -1.0), 13.0)
	elif t < 46:
		anim.forced = "stand"
	elif t < HOPS_END:
		_hops(game, f, anim, t - 46)
	else:
		anim.forced = "stand"
	if t == 22:
		SceneKit.slam(game, f.x, 26.0)
		SceneKit.sound(game, "ko")
	if t == EYES:
		game.shake = maxf(game.shake, 7.0)
		SceneKit.sound(game, "laser")


## Light bounces on the spot: two easy ones, one shaking out the arms, one big.
static func _hops(game, f, anim, t: int) -> void:
	for hop in HOPS:   # [first tick, ticks in the air, height]
		var at: int = t - hop[0]
		if at < 0 or at >= DIP + hop[1]:
			continue
		if at < DIP:
			anim.forced = "hop_dip"
			return
		var k: float = (at - DIP) / float(hop[1])
		f.y = hop[2] * 4.0 * k * (1.0 - k)
		anim.forced = "hop_air"
		if hop == HOPS[2]:
			anim.forced = "hop_shake_a" if (at / 4) % 2 == 0 else "hop_shake_b"
		if at == DIP:
			SceneKit.sound(game, "jump")
		return
	anim.forced = "hop_dip"
	for hop in HOPS:
		if t == hop[0] + DIP + hop[1]:
			SceneKit.sound(game, "land")
			for side in [-1.0, 1.0]:
				SceneKit.dust(game, Vector2(f.x + side * 16.0, Sim.FLOOR - 3.0), Vector2(side * 2.0, -0.5), 3.0 + hop[2] * 0.12)


## The Brawler's eyes, t ticks after they light: a flare, a red burn, then out.
static func _eyes(game, i: int, t: int) -> void:
	var f = game.sim.fighters[i]
	var head: Vector2 = Figure.skeleton(game, f, game.anims[i]).head
	var face := float(f.face)
	var a := head + Vector2(face * 3.0, -4.0)
	var b := head + Vector2(face * 14.0, -2.0)
	var mid := (a + b) * 0.5
	var lit := clampf(t / 6.0, 0.0, 1.0) * clampf((EYES_OUT - EYES - t) / 8.0, 0.0, 1.0)
	game.draw_circle(mid, 10.0, Color(1.0, 0.0, 0.05, 0.3 * lit))
	var way := (b - a).normalized() * 2.0
	game.draw_line(a - way, b + way, Color(0.08, 0.0, 0.02, lit), 10.0)   # a dark socket, for a red fighter
	game.draw_line(a, b, Color(1.0, 0.08, 0.1, lit), 5.0)
	game.draw_line(a.lerp(b, 0.35), a.lerp(b, 0.75), Color(1.0, 0.75, 0.7, lit), 2.0)
	if t < 20:   # the flare as they catch
		var size := 46.0 * sin(t / 20.0 * PI)
		game.draw_line(mid - Vector2(size, 0), mid + Vector2(size, 0), Color(1.0, 0.25, 0.25), 2.0)
		game.draw_line(mid - Vector2(0, size * 0.35), mid + Vector2(0, size * 0.35), Color(1.0, 0.25, 0.25), 2.0)

## The stage dims while his eyes burn; the fighters stay lit.
static func under(game, t: int) -> void:
	var hush := smoothstep(EYES - 8.0, EYES + 4.0, float(t)) * (1.0 - smoothstep(EYES_OUT - 8.0, EYES_OUT + 4.0, float(t)))
	if hush > 0.0:
		game.draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.0, 0.02, 0.45 * hush))
		for i in 2:
			Figure.body(game, game.sim.fighters[i], game.anims[i], game.TINTS[i], 1.0, false)

## The burning trail in, the crater and skid mark, and the eyes.
static func side(game, i: int, t: int) -> void:
	var floor_at := Vector2([300.0, 600.0][i], Sim.FLOOR)
	var face := 1.0 if i == 0 else -1.0
	var p = game.sim.fighters[i]
	if t < 22:   # a burning trail back up the angle he came in on
		var body := Vector2(p.x, Sim.FLOOR - p.y - 60.0)
		var back := Vector2(-face * 0.55, -0.83)
		for n in 7:
			var start := body + back.orthogonal() * (n - 3) * 11.0 + back * 30.0
			game.draw_line(start, start + back * (130.0 - absf(n - 3) * 28.0), Color(Color("ff9a3c"), 0.85), 6.0)
		game.draw_circle(body, 50.0, Color(1.0, 0.55, 0.15, 0.3))
	else:
		var hit := floor_at - Vector2(face * 90.0, 0)
		game.draw_line(hit, floor_at, Color(0.08, 0.04, 0.05, 0.7), 5.0)   # the skid mark
		for n in 9:
			var way := Vector2.from_angle(n * TAU / 9.0 + 0.3) * Vector2(1.0, 0.25)
			var mid := hit + way * 44.0 + Vector2(0, 5 if n % 2 == 0 else -4)
			game.draw_polyline(PackedVector2Array([hit, mid, hit + way * 84.0]), Color(1.0, 0.6, 0.2, 0.85), 2.5)
	if t >= EYES and t < EYES_OUT:
		_eyes(game, i, t - EYES)
