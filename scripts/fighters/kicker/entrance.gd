extends "res://scripts/fighters/entrance.gd"
## The Kicker's entrance: a stroll with a hand mirror, which he then heels away.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Data := preload("res://scripts/anim/anim_data.gd")

const WALK := 95      # the Kicker: ticks to stroll to his mark
const TOSS := 150     # the mirror leaves his hand
const HIT := 176      # and meets his heel
const KICK_EXTRA := 50    # the Kicker's entrance runs past END


## Strolls in admiring himself, fixes his hair, tosses the mirror over his
## shoulder and heels it away without looking, then settles into his stance.
static func pose(game, f, anim, t: int, mark: float, _from: float) -> void:
	var walked := walked(t)
	f.y = 0.0
	f.x = mark - f.face * (330.0 - walked)

	var admire := Data.joints([-6, -93, 0, -50, 20, -66, 27, -84, -22, -72, -4, -55, 13, -25, 18, 0, -2, -26, -16, 0])
	var comb_a := Data.joints([-7, -93, 0, -50, 20, -67, 27, -87, -32, -97, 8, -126, 13, -25, 18, 0, -2, -26, -16, 0])
	var comb_b := Data.joints([-8, -93, 0, -50, 20, -67, 27, -87, -36, -92, -17, -117, 13, -25, 18, 0, -2, -26, -16, 0])
	var proud := Data.joints([-7, -93, 1, -50, 18, -64, 25, -82, -20, -72, -4, -55, 13, -25, 16, 0, -2, -26, -14, 0])
	var wind := Data.joints([-2, -91, 1, -50, 16, -60, 18, -62, -18, -72, -8, -58, 13, -25, 16, 0, -2, -26, -14, 0])
	var flick := Data.joints([-8, -94, 0, -51, 20, -78, 24, -104, -20, -72, -4, -55, 13, -25, 14, 0, -2, -26, -12, 0])
	var stance := Data.joints(Data.FIGURE_FOUR)
	var chamber := Data.joints([4, -88, 2, -50, -7, -68, 23, -78, 21, -68, -4, -78, 24, -38, 2, -24, 10, -26, 4, 0])
	var heel := Data.joints([20, -82, 0, -52, 9, -62, 39, -72, 37, -62, 12, -72, -32, -62, -64, -76, 5, -26, 8, 0])
	# Arms folded, still standing on both feet.
	var folded := stance.duplicate()
	for key in ["hip", "nk", "nf", "fk", "ff"]:
		folded[key] = admire[key]

	var j: Dictionary
	var tilt := -0.08
	if t < WALK:
		j = strolling(walked)
		if t > WALK - 12:
			j = SceneKit.mix(j, admire, (t - WALK + 12) / 12.0)
		elif t > 2 and int(walked / 44.0) != int(walked(t - 1) / 44.0):
			SceneKit.sound(game, "land")
	elif t < 100:
		j = admire
	elif t < 108:
		j = SceneKit.mix(admire, comb_a, (t - 100) / 8.0)
		tilt = -0.14
	elif t < 130:
		var sweep := fposmod((t - 108) / 11.0, 1.0)
		j = SceneKit.mix(comb_a, comb_b, sweep * 1.5) if sweep < 0.67 else SceneKit.mix(comb_b, comb_a, (sweep - 0.67) * 3.0)
		tilt = -0.14
	elif t < 142:
		j = SceneKit.mix(comb_a, proud, (t - 130) / 6.0)
		tilt = lerpf(-0.14, -0.26, clampf((t - 130) / 6.0, 0.0, 1.0))
	elif t < TOSS - 3:
		j = SceneKit.mix(proud, wind, (t - 142) / 5.0)
		tilt = -0.18
	elif t < 160:
		j = SceneKit.mix(wind, flick, (t - TOSS + 3) / 3.0)
		tilt = -0.24
	elif t < HIT - 7:
		j = SceneKit.mix(flick, folded, (t - 160) / 9.0)
		tilt = -0.24
	elif t < HIT - 3:
		j = SceneKit.mix(folded, chamber, (t - HIT + 7) / 4.0)
		tilt = Data.CHIN_UP
	elif t < HIT + 14:
		j = SceneKit.mix(chamber, heel, (t - HIT + 3) / 3.0)
		tilt = -0.3
	else:
		j = SceneKit.mix(heel, stance, (t - HIT - 14) / 18.0)
		tilt = lerpf(-0.3, Data.CHIN_UP, clampf((t - HIT - 14) / 18.0, 0.0, 1.0))
	if t >= 106 and t < 130:
		j["comb"] = Vector2.ZERO
	if t < TOSS:
		j["mirror"] = Vector2.ZERO
	anim.bones = j
	anim.bow = tilt
	anim.rot = 0.0

	if t == 134:
		SceneKit.sound(game, "parry")
	if t == TOSS:
		SceneKit.sound(game, "jump")
	if t == HIT:
		game.shake = maxf(game.shake, 9.0)
		game.flash = maxf(game.flash, 0.18)
		SceneKit.sound(game, "parry")
		for n in 10:
			var v := Vector2.from_angle(n * TAU / 10.0) * 5.0
			game.sparks.append({"at": Vector2(f.x - f.face * 70.0, Sim.FLOOR - 78.0), "v": v, "life": 16})


## How far the Kicker has strolled, easing to a stop on his mark.
static func walked(t: int) -> float:
	var k := clampf(t / float(WALK), 0.0, 1.0)
	var eased := k if k < 0.8 else 0.8 + (1.0 - pow(1.0 - (k - 0.8) / 0.2, 2.0)) * 0.1
	return 330.0 * eased / 0.9


## One foot over a stride: half planted and sliding back, half swinging through.
static func _step_at(u: float) -> Vector2:
	u = fposmod(u, 1.0)
	if u < 0.5:
		return Vector2(22.0 - 88.0 * u, 0.0)
	return Vector2(-22.0 + 88.0 * (u - 0.5), -sin((u - 0.5) * TAU) * 11.0)


static func _knee(hip: Vector2, foot: Vector2) -> Vector2:
	var d := foot - hip
	return hip + d * 0.5 + d.orthogonal().normalized() * maxf(0.0, 26.0 - d.length() * 0.3)


## The walk, `walked` along it, with the mirror held up.
static func strolling(walked: float) -> Dictionary:
	var u := walked / 88.0 + 0.1
	var bob := Vector2(0, -absf(sin(u * TAU)) * 2.5)
	var j := Data.joints([-4, -93, 0, -50, 20, -66, 26, -84, -20, -72, -4, -55, 0, 0, 0, 0, 0, 0, 0, 0])
	for key in ["neck", "hip", "ne", "nh", "fe"]:
		j[key] += bob
	j.nf = _step_at(u)
	j.ff = _step_at(u + 0.5)
	j.nk = _knee(j.hip, j.nf)
	j.fk = _knee(j.hip, j.ff)
	return j


## Where the kicked mirror is `k` of the way from his heel to the far sky.
static func _away(hit: Vector2, sky: Vector2, k: float) -> Vector2:
	return hit.lerp(sky, 1.0 - (1.0 - k) * (1.0 - k)) + Vector2(0, -40.0 * sin(k * PI))


## The mirror in flight, and the glints around it.
static func _mirror_flight(game, i: int, t: int) -> void:
	var f = game.sim.fighters[i]
	var face := float(f.face)
	var from := Vector2(f.x + face * 23.0, Sim.FLOOR - 116.0)   # where the hand let go
	var hit := Vector2(f.x - face * 70.0, Sim.FLOOR - 78.0)     # where the heel finds it
	var sky := Vector2(450.0 - face * 410.0, 70.0)              # where it disappears
	var grip := Vector2(-3.0 * face, 19.0)                      # from the glass to the hand
	if t >= TOSS and t < HIT:
		var k := (t - TOSS) / float(HIT - TOSS)
		var at := from.lerp(hit, k) + Vector2(0, -4.0 * 95.0 * k * (1.0 - k))
		KickerLook.mirror(game, at + grip, face, -k * TAU * 2.0, game.TINTS[i])
	elif t >= HIT and t < HIT + 30:
		var k := (t - HIT) / 30.0
		var size := lerpf(1.0, 0.12, k)
		var at := _away(hit, sky, k)
		for g in range(4, 0, -1):
			var back := _away(hit, sky, maxf(0.0, k - g * 0.05))
			var on := _away(hit, sky, maxf(0.0, k - (g - 1) * 0.05))
			game.draw_line(back, on, Color(1.0, 0.82, 0.25, 0.6 - g * 0.12), (11.0 - g * 2.0) * size)
		KickerLook.mirror(game, at + grip, face, -k * TAU * 4.0, game.TINTS[i], size)
		if t < HIT + 8:
			SceneKit.star(game, hit, 34.0 * (1.0 - (t - HIT) / 8.0), Color(1.0, 0.85, 0.35))
	elif t >= HIT + 30 and t < HIT + 44:   # a last twinkle where it went
		SceneKit.star(game, sky, 18.0 * sin((t - HIT - 30) / 14.0 * PI), Color.WHITE)
	if t >= 132 and t < 144:   # satisfied
		SceneKit.star(game, Vector2(f.x + face * 36.0, Sim.FLOOR - 122.0), 20.0 * sin((t - 132) / 12.0 * PI), Color.WHITE)

static func extra_ticks() -> int:
	return KICK_EXTRA

static func side(game, i: int, t: int) -> void:
	_mirror_flight(game, i, t)
