extends RefCounted
## The entrance before a match: a black title card, then both fighters come in.
## It poses the real fighters but never steps the sim. _restart() puts them back.

const Feedback := preload("res://scripts/view/feedback.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Props := preload("res://scripts/view/props.gd")
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Data := preload("res://scripts/anim/anim_data.gd")

const CARD := 90      # ticks of black with the names
const ARRIVE := 90    # ticks to reach the mark
const END := 270      # 4.5 s, plus the Ninja's turn if he has to wait for it
const WAIT := 165     # the Ninja lets the other fighter finish first
const KICK_WAIT := 220    # longer for the Kicker, whose mirror is still in the air
const KICK_EXTRA := 50    # the Kicker's entrance runs past END
const WALK := 95      # the Kicker: ticks to stroll to his mark
const TOSS := 150     # the mirror leaves his hand
const HIT := 176      # and meets his heel
const DIP := 4        # ticks of bent knees before each warm-up hop
const HOPS := [[0, 13, 20.0], [17, 13, 24.0], [34, 16, 30.0], [54, 20, 52.0]]
const HOPS_END := 126
const EYES := 26      # the Brawler's eyes light up as he skids out of his crater
const EYES_OUT := 76

## Ticks the Ninja holds back. His fog fills the screen, so he goes second.
static func _wait(picks: Array) -> int:
	if picks.count("ninja") != 1:
		return 0
	return KICK_WAIT if "kicker" in picks else WAIT

## Ticks before the entrance is over.
static func _length(picks: Array) -> int:
	return END + maxi(_wait(picks), KICK_EXTRA if "kicker" in picks else 0)

static func step(game) -> void:
	game.walkin += 1
	if game.walkin >= _length(game.sim.picks):
		game._restart()   # ends the entrance; "ROUND 1" follows
		return
	var sim = game.sim
	sim.tick += 1
	sim.events.clear()
	var t: int = game.walkin - CARD
	if t >= 0:
		for i in 2:
			_pose(game, i, t)
	for i in 2:
		game.anims[i].update(sim.fighters[i], sim)
	Feedback.effects(game)
	Lightning.volt_effects(game)
	game.cam_zoom = 1.0   # hold the camera still, so "offstage" stays offstage
	game.cam_x = 450.0
	game.sfx.update(sim)
	game.queue_redraw()

static func _pose(game, i: int, t: int) -> void:
	var f = game.sim.fighters[i]
	var mark: float = [300.0, 600.0][i]
	var from: float = [-70.0, 970.0][i]
	var k := clampf(t / float(ARRIVE), 0.0, 1.0)
	var at := Vector2(f.x, Sim.FLOOR - 70.0)
	var anim = game.anims[i]
	anim.forced = ""
	f.vx = 0.0
	match f.kit_id:
		"ninja":
			_ninja(game, f, anim, t - _wait(game.sim.picks), mark, from)
		"volt":
			_volt(game, f, anim, t, mark, from)
		"kicker":
			_kicker(game, f, anim, t, mark)
		_:
			_brawler(game, f, anim, t, mark)

## Crashes in at an angle with his eyes burning, then hops to loosen up.
static func _brawler(game, f, anim, t: int, mark: float) -> void:
	var fall := clampf(t / 22.0, 0.0, 1.0)
	var slide := 1.0 - pow(1.0 - clampf((t - 22) / 18.0, 0.0, 1.0), 2.0)
	f.x = mark - f.face * (lerpf(360.0, 90.0, fall) if t < 22 else 90.0 * (1.0 - slide))
	f.y = 420.0 * (1.0 - fall * fall)
	if t < 22:
		anim.forced = "meteor"
	elif t < 40:
		anim.forced = "skid"
		if t % 3 == 0:
			_dust(game, Vector2(f.x + f.face * 30.0, Sim.FLOOR - 4.0), Vector2(f.face * 3.0, -1.0), 13.0)
	elif t < 46:
		anim.forced = "stand"
	elif t < HOPS_END:
		_hops(game, f, anim, t - 46)
	else:
		anim.forced = "stand"
	if t == 22:
		_slam(game, f.x, 26.0)
		_sound(game, "ko")
	if t == EYES:
		game.shake = maxf(game.shake, 7.0)
		_sound(game, "laser")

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
			_sound(game, "jump")
		return
	anim.forced = "hop_dip"
	for hop in HOPS:
		if t == hop[0] + DIP + hop[1]:
			_sound(game, "land")
			for side in [-1.0, 1.0]:
				_dust(game, Vector2(f.x + side * 16.0, Sim.FLOOR - 3.0), Vector2(side * 2.0, -0.5), 3.0 + hop[2] * 0.12)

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

## Night falls on his side, crows gather, two eyes open, and one cut ends it.
static func _ninja(game, f, anim, t: int, mark: float, from: float) -> void:
	f.y = 0.0
	f.x = mark if t >= 96 else from   # nobody there until the crows burst
	anim.forced = "crouch" if t < 124 else "ready"
	if t >= 144:
		anim.forced = ""
	elif t < 96:
		anim.forced = ""
	_moves(f, t - 144, ["draw_cut"])
	if t == 20 or t == 60:
		_sound(game, "substitute")
	if t == 96:
		Props.smoke(game, Vector2(mark, Sim.FLOOR - 50.0))
		_sound(game, "warp")
	if t == 134:
		_sound(game, "blade")
	if t == 152:
		game.flash = 0.5
		game.shake = 18.0
		_sound(game, "slash")

## A storm builds, lightning crawls in, and one huge bolt leaves him standing.
static func _volt(game, f, anim, t: int, mark: float, from: float) -> void:
	var floor_at := Vector2(mark, Sim.FLOOR)
	f.x = mark if t >= 78 else from
	f.y = 70.0 * sin(clampf((t - 108) / 48.0, 0.0, 1.0) * PI)
	anim.forced = "crouch" if t < 108 else ("raise_high" if t < 156 else "ready")
	if t >= 24 and t < 72 and t % 8 == 0:   # charges race along the floor
		var side := -1.0 if t % 16 == 0 else 1.0
		Lightning.zap(game, "path", floor_at + Vector2(side * (300.0 - t * 3.0), -6), floor_at + Vector2(0, -6), 12)
		_sound(game, "zap")
	if t == 78 or t == 156:
		Lightning.zap(game, "strike", floor_at, floor_at, 30)
		Lightning.zap(game, "nova", floor_at, floor_at, 16)
		_slam(game, mark, 24.0)
		_sound(game, "thunder")
	if t > 108 and t < 156 and t % 6 == 0:
		var hand := floor_at - Vector2(0, f.y + 110.0)
		Lightning.zap(game, "path", hand, hand + Vector2.from_angle(t * 0.7) * 90.0, 8)

## How far the Kicker has strolled, easing to a stop on his mark.
static func _walked(t: int) -> float:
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
static func _strolling(walked: float) -> Dictionary:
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

static func _mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = a[key].lerp(b[key], smoothstep(0.0, 1.0, k))
	return out

## Strolls in admiring himself, fixes his hair, tosses the mirror over his
## shoulder and heels it away without looking, then settles into his stance.
static func _kicker(game, f, anim, t: int, mark: float) -> void:
	var walked := _walked(t)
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
		j = _strolling(walked)
		if t > WALK - 12:
			j = _mix(j, admire, (t - WALK + 12) / 12.0)
		elif t > 2 and int(walked / 44.0) != int(_walked(t - 1) / 44.0):
			_sound(game, "land")
	elif t < 100:
		j = admire
	elif t < 108:
		j = _mix(admire, comb_a, (t - 100) / 8.0)
		tilt = -0.14
	elif t < 130:
		var sweep := fposmod((t - 108) / 11.0, 1.0)
		j = _mix(comb_a, comb_b, sweep * 1.5) if sweep < 0.67 else _mix(comb_b, comb_a, (sweep - 0.67) * 3.0)
		tilt = -0.14
	elif t < 142:
		j = _mix(comb_a, proud, (t - 130) / 6.0)
		tilt = lerpf(-0.14, -0.26, clampf((t - 130) / 6.0, 0.0, 1.0))
	elif t < TOSS - 3:
		j = _mix(proud, wind, (t - 142) / 5.0)
		tilt = -0.18
	elif t < 160:
		j = _mix(wind, flick, (t - TOSS + 3) / 3.0)
		tilt = -0.24
	elif t < HIT - 7:
		j = _mix(flick, folded, (t - 160) / 9.0)
		tilt = -0.24
	elif t < HIT - 3:
		j = _mix(folded, chamber, (t - HIT + 7) / 4.0)
		tilt = Data.CHIN_UP
	elif t < HIT + 14:
		j = _mix(chamber, heel, (t - HIT + 3) / 3.0)
		tilt = -0.3
	else:
		j = _mix(heel, stance, (t - HIT - 14) / 18.0)
		tilt = lerpf(-0.3, Data.CHIN_UP, clampf((t - HIT - 14) / 18.0, 0.0, 1.0))
	if t >= 106 and t < 130:
		j["comb"] = Vector2.ZERO
	if t < TOSS:
		j["mirror"] = Vector2.ZERO
	anim.bones = j
	anim.bow = tilt
	anim.rot = 0.0

	if t == 134:
		_sound(game, "parry")
	if t == TOSS:
		_sound(game, "jump")
	if t == HIT:
		game.shake = maxf(game.shake, 9.0)
		game.flash = maxf(game.flash, 0.18)
		_sound(game, "parry")
		for n in 10:
			var v := Vector2.from_angle(n * TAU / 10.0) * 5.0
			game.sparks.append({"at": Vector2(f.x - f.face * 70.0, Sim.FLOOR - 78.0), "v": v, "life": 16})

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
			_star(game, hit, 34.0 * (1.0 - (t - HIT) / 8.0), Color(1.0, 0.85, 0.35))
	elif t >= HIT + 30 and t < HIT + 44:   # a last twinkle where it went
		_star(game, sky, 18.0 * sin((t - HIT - 30) / 14.0 * PI), Color.WHITE)
	if t >= 132 and t < 144:   # satisfied
		_star(game, Vector2(f.x + face * 36.0, Sim.FLOOR - 122.0), 20.0 * sin((t - 132) / 12.0 * PI), Color.WHITE)

static func _star(game, at: Vector2, r: float, color: Color) -> void:
	game.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), color, 2.5, true)
	game.draw_line(at - Vector2(0, r), at + Vector2(0, r), color, 2.5, true)
	game.draw_circle(at, r * 0.18, color)

static func _dust(game, at: Vector2, v: Vector2, r: float) -> void:
	game.puffs.append({"at": at, "v": v, "life": 22, "r": r})

## Black fog rolls in from both edges. The cut splits it and the halves part.
static func _night(game, face: float, t: int) -> void:
	var dark := Color(0.015, 0.0, 0.03)
	if t < 152:
		var reach := 470.0 * smoothstep(0.0, 44.0, float(t))
		for side in [0.0, 900.0]:
			var way := 1.0 if side == 0.0 else -1.0
			for n in 9:   # billows along the leading edge, faint ones first
				var y := 50.0 + n * 52.5
				var front: float = side + way * (reach + sin(n * 1.7 + t * 0.12) * 22.0)
				for layer in 3:
					game.draw_circle(Vector2(front - way * layer * 22.0, y), 58.0 - layer * 6.0, Color(dark, 0.3 + layer * 0.2))
			game.draw_rect(Rect2(side, 50, way * maxf(0.0, reach - 40.0), 420).abs(), dark)
	else:
		var k := clampf((t - 152) / 24.0, 0.0, 1.0)
		dark.a = 1.0 - k
		if dark.a <= 0.02:
			return
		if game.sim.picks.count("ninja") == 2:   # two cuts, four pieces
			var m := Vector2(450, 260)
			var d := 260.0 * k * k
			for piece in [
					[Vector2(0, -d), Vector2(0, 50), Vector2(900, 50), Vector2(900, 150), m, Vector2(0, 150)],
					[Vector2(0, d), Vector2(0, 370), m, Vector2(900, 370), Vector2(900, 470), Vector2(0, 470)],
					[Vector2(-d, 0), Vector2(0, 150), m, Vector2(0, 370)],
					[Vector2(d, 0), Vector2(900, 150), Vector2(900, 370), m]]:
				var shift: Vector2 = piece.pop_front()
				game.draw_colored_polygon(PackedVector2Array(piece.map(func(v): return v + shift)), dark)
			return
		var left := 260.0 + face * 110.0
		var right := 260.0 - face * 110.0
		var move := Vector2(0, 220.0 * k * k)
		var top := [Vector2(0, 50), Vector2(900, 50), Vector2(900, right), Vector2(0, left)]
		var low := [Vector2(0, left), Vector2(900, right), Vector2(900, 470), Vector2(0, 470)]
		game.draw_colored_polygon(PackedVector2Array(top.map(func(v): return v - move)), dark)
		game.draw_colored_polygon(PackedVector2Array(low.map(func(v): return v + move)), dark)

static func _shadow(game, i: int, t: int) -> void:
	var x: float = [300.0, 600.0][i]
	var face := 1.0 if i == 0 else -1.0
	var tint: Color = game.TINTS[i]
	# A blood moon rises in the dark, and there he is against it.
	var moon := smoothstep(58.0, 96.0, float(t)) * (1.0 - smoothstep(152.0, 166.0, float(t)))
	if moon > 0.0:
		var disc := Vector2(x, Sim.FLOOR - 62.0 - 24.0 * smoothstep(58.0, 110.0, float(t)))
		for n in 4:
			game.draw_circle(disc, 112.0 - n * 11.0, Color(0.9, 0.05, 0.12, 0.07 * moon))
		game.draw_circle(disc, 72.0, Color(0.72, 0.05, 0.1, moon))
		game.draw_circle(disc + Vector2(-8, -10), 56.0, Color(0.86, 0.12, 0.14, moon))
		for crater in [[-28, -18, 11], [20, 24, 14], [34, -26, 7]]:
			game.draw_circle(disc + Vector2(crater[0], crater[1]), crater[2], Color(0.62, 0.03, 0.09, 0.6 * moon))
	if t >= 96 and t < 152:
		Figure.body(game, game.sim.fighters[i], game.anims[i], Color(0.03, 0.0, 0.06), clampf((t - 96) / 14.0, 0.0, 1.0), false)
	for n in 16:   # crows close in from all round, then burst away
		var age := t - 42 - n * 2
		if age < 0 or t > 128:
			continue
		var centre := Vector2(x, Sim.FLOOR - 60.0)
		var r := lerpf(330.0, 14.0, clampf(age / float(96 - 42 - n * 2), 0.0, 1.0))
		if t > 96:
			r = 14.0 + (t - 96) * 13.0
		var at := centre + Vector2.from_angle(n * 2.4 + t * 0.07) * Vector2(r, r * 0.6)
		var flap := sin(t * 0.8 + n) * 11.0
		var wings := PackedVector2Array([at + Vector2(-21, -flap), at, at + Vector2(21, -flap)])
		game.draw_polyline(wings, Color(0.75, 0.45, 1.0), 9.0)
		game.draw_polyline(wings, Color(0.08, 0.02, 0.14), 4.0)
		game.draw_circle(at, 5.0, Color(0.75, 0.45, 1.0))
	# Eyes first, long before the rest of him can be seen.
	if t >= 100 and t < 152 and not (t >= 112 and t < 116):
		var rise := smoothstep(124.0, 136.0, float(t))
		var neck: Array = [Data.POSES.crouch[0], Data.POSES.crouch[1]]
		var up: Array = [Data.POSES.ready[0], Data.POSES.ready[1]]
		var head := Vector2(x + face * lerpf(neck[0], up[0], rise), Sim.FLOOR + lerpf(neck[1], up[1], rise) - 13.0)
		for dx in [1.0, 10.0]:
			var eye := head + Vector2(face * dx, 0)
			game.draw_circle(eye, 7.0, Color(1.0, 0.1, 0.15, 0.25))
			game.draw_line(eye - Vector2(3.5, face * 1.2), eye + Vector2(3.5, face * 1.2), Color("ff3045"), 3.0)
	if t >= 134 and t < 148:   # the glint of the blade
		var g := Vector2(x + face * 26.0, Sim.FLOOR - 58.0)
		var size := 26.0 * sin((t - 134) / 14.0 * PI)
		game.draw_line(g - Vector2(size, 0), g + Vector2(size, 0), Color.WHITE, 2.0)
		game.draw_line(g - Vector2(0, size), g + Vector2(0, size), Color.WHITE, 2.0)
	if t >= 152 and t < 168:
		var fade := 1.0 - (t - 152) / 16.0
		var a := Vector2(0, 260.0 + face * 110.0)
		var b := Vector2(900, 260.0 - face * 110.0)
		game.draw_line(a, b, Color(tint, fade), 20.0 * fade)
		game.draw_line(a, b, Color(1, 1, 1, fade), 6.0 * fade)

static func _slam(game, x: float, power: float) -> void:
	game.shake = power
	game.flash = power / 45.0
	var at := Vector2(x, Sim.FLOOR - 4.0)
	game.rings.append({"at": at, "life": 14})
	for n in 14:
		var v := Vector2((n - 6.5) * 1.7, -randf_range(0.5, 3.0))
		game.puffs.append({"at": at, "v": v, "life": 26, "r": 14.0})
		game.sparks.append({"at": at, "v": v * 2.0, "life": 16})

static func _walk(f, pace: float) -> void:
	f.vx = f.face * 1.0
	f.walk += pace

## Plays the moves one after another from tick 0, then returns to guard.
static func _moves(f, t: int, list: Array) -> void:
	f.state = "normal"
	f.move = ""
	for id in list:
		var m: Dictionary = Moves.MOVES[id]
		var length: int = m.startup + m.hold + m.recovery
		if t >= 0 and t < length:
			f.state = "attack"
			f.move = id
			f.t = t
			return
		t -= length

## Streaks, craters, blades and leaves. The camera is at rest, so these are
## drawn straight in stage coordinates.
static func _flourishes(game, t: int) -> void:
	# The stage dims while a Brawler's eyes burn; the fighters stay lit.
	var hush := smoothstep(EYES - 8.0, EYES + 4.0, float(t)) * (1.0 - smoothstep(EYES_OUT - 8.0, EYES_OUT + 4.0, float(t)))
	if "brawler" in game.sim.picks and hush > 0.0:
		game.draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.0, 0.02, 0.45 * hush))
		for i in 2:
			Figure.body(game, game.sim.fighters[i], game.anims[i], game.TINTS[i], 1.0, false)
	for i in 2:
		var kit: String = game.sim.picks[i]
		var x: float = [300.0, 600.0][i]
		var tint: Color = game.TINTS[i]
		var floor_at := Vector2(x, Sim.FLOOR)
		if kit == "kicker":
			_mirror_flight(game, i, t)
		if kit == "volt":
			var storm := smoothstep(0.0, 40.0, float(t)) * (1.0 - smoothstep(156.0, 180.0, float(t)))
			for n in 14:
				var at := Vector2(x + (n - 6.5) * 22.0 + sin(t * 0.04 + n) * 10.0, 72.0 + (n % 3) * 14.0)
				game.draw_circle(at, 30.0, Color(0.08, 0.09, 0.18, 0.75 * storm))
			if t >= 30 and t < 78:
				var ball := Vector2(x, 150.0)
				var r := 6.0 + (t - 30) * 0.45
				game.draw_circle(ball, r * 2.0, Color(0.3, 0.7, 1.0, 0.25))
				game.draw_circle(ball, r, Color("dff6ff"))
				for n in 7:
					game.draw_line(ball, ball + Vector2.from_angle(n * 0.9 + t * 0.5) * r * 2.6, Color("8fdcff"), 2.0)
		if kit == "brawler":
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
	var nt: int = t - _wait(game.sim.picks)
	var first: int = game.sim.picks.find("ninja")
	if first >= 0 and nt >= 0:
		_night(game, 1.0 if first == 0 else -1.0, nt)
		for i in 2:
			if game.sim.picks[i] == "ninja":
				_shadow(game, i, nt)

static func draw(game) -> void:
	var t: int = game.walkin
	# Solid black for the card, then it lifts.
	var dark := 1.0 if t < CARD else 1.0 - (t - CARD) / 25.0
	if t >= CARD:
		_flourishes(game, t - CARD)
	if dark > 0.0:
		game.draw_rect(Rect2(0, 0, 900, 520), Color(0, 0, 0, dark))
	if t < CARD:
		var k := smoothstep(0.0, 18.0, float(t))
		var names: Array = game.sim.picks.map(func(id): return Roster.get_kit(id).name.to_upper())
		Hud.banner(game, names[0], 200, 60, Color(game.TINTS[0], k))
		Hud.banner(game, "VS", 262, 30, Color(Color("ffd23f"), smoothstep(20.0, 35.0, float(t))))
		Hud.banner(game, names[1], 330, 60, Color(game.TINTS[1], k))
	else:
		# Cinema bars while they make their entrance.
		game.draw_rect(Rect2(0, 0, 900, 50), Color.BLACK)
		game.draw_rect(Rect2(0, 470, 900, 50), Color.BLACK)
	if not game.mobile:
		game._text("Enter: skip", 0, 505, 13, Color(1, 1, 1, 0.6), 900)

static func _sound(game, cue: String) -> void:
	if game.sfx.is_inside_tree():   # the tests run without speakers
		game.sfx._play(cue)
