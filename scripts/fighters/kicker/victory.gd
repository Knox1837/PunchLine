extends "res://scripts/fighters/victory.gd"
## The Kicker's victory: the mirror he kicked away comes back round the world.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Data := preload("res://scripts/anim/anim_data.gd")
const KickerEntrance := preload("res://scripts/fighters/kicker/entrance.gd")

# The Kicker: the mirror he kicked away at the start comes back round the world.
# These are ticks of his scene, which SCENE plays at changing speeds.
const SPOTTED := 40      # a twinkle on the far side of the sky
const INBOUND := 54      # it streaks in from there
const LEAP := 62         # he springs into a back flip
const CATCH := 76        # and meets it with his foot, upside down
const RELEASE := 83      # coming round, he flings it up
const DOWN := 92         # lands
const IN_HAND := 108     # and it drops into his hand
const FIX := 138         # one hair is out of place
const FIXED := 162
const FLIP := 30         # ticks of rotation
const HEIGHT := 105.0    # of the leap
# [tick on the shared clock, tick of his scene]: a quarter speed round the catch,
# then full speed again as he flings the mirror up.
const LANDED := 137
const SCENE := [[0, 0], [40, SPOTTED], [58, INBOUND], [80, 71], [128, RELEASE],
	[LANDED, DOWN], [159, IN_HAND], [198, FIX], [234, FIXED]]
const PUSH := 0.35       # how much closer the camera comes for the catch


## He turns his back on where it comes from, back flips to catch it on his foot
## without looking, lands, and carries on admiring himself.
static func celebrate(game, f, foe, anim, side: float, tick: int) -> void:
	var t := _scene(tick)
	var before := _scene(tick - 1)
	var passed := func(mark: int) -> bool: return before < mark and t >= mark
	var was: float = f.x
	if t < SPOTTED:
		SceneKit.make_room(f, foe)
	f.face = int(-side)

	var stance := _stance_with({})
	var held := {"ne": Vector2(20, -66), "nh": Vector2(27, -84), "fe": Vector2(-22, -72), "fh": Vector2(-4, -55)}
	var admire := _stance_with(held)
	var comb_a := _stance_with(held.merged({"fe": Vector2(-32, -97), "fh": Vector2(8, -126)}, true))
	var comb_b := _stance_with(held.merged({"fe": Vector2(-36, -92), "fh": Vector2(-17, -117)}, true))

	var j: Dictionary = stance
	var tilt := Data.CHIN_UP
	var trail: Array = []
	if f.x != was:
		# Stepping clear of the loser, arms still folded.
		j = KickerEntrance.strolling(f.x * f.face)
		for key in ["ne", "nh", "fe", "fh"]:
			j[key] = stance[key]
	elif t >= LEAP - 7 and t < LEAP:
		j = SceneKit.mix(stance, _crouched(), (t - LEAP + 7) / 6.0)
	elif t >= LEAP and t < DOWN:
		var now := _flip(t)
		j = now.joints
		f.y = now.y
		tilt += now.angle
		j["toe"] = Vector2.from_angle(now.angle)
		# Gold and orange off his feet, as in the fight.
		for n in 9:
			var then := _flip(maxf(LEAP, t - n))
			trail.append([_spot(f, then.joints.nf, then.y), _spot(f, then.joints.ff, then.y)])
	elif t >= DOWN and t < DOWN + 5:
		j = _crouched()
		tilt = -0.08
	elif t >= DOWN + 5 and t < FIX:
		j = SceneKit.mix(_crouched(), admire, (t - DOWN - 5) / 8.0)
		tilt = -0.14 if t < IN_HAND else -0.08
	elif t >= FIX and t < FIXED:
		var sweep := fposmod((t - FIX - 8) / 11.0, 1.0)
		if t < FIX + 8:
			j = SceneKit.mix(admire, comb_a, (t - FIX) / 8.0)
		else:
			j = SceneKit.mix(comb_a, comb_b, sweep * 1.5) if sweep < 0.67 else SceneKit.mix(comb_b, comb_a, (sweep - 0.67) * 3.0)
		j["comb"] = Vector2.ZERO
		tilt = -0.12
	elif t >= FIXED:
		j = SceneKit.mix(comb_a, admire, (t - FIXED) / 8.0)
		tilt = lerpf(-0.12, -0.26, clampf((t - FIXED) / 8.0, 0.0, 1.0))
	if t >= IN_HAND:
		j["mirror"] = Vector2.ZERO
		if t < FIX + 16:
			j["strand"] = Vector2.ZERO
	anim.bones = j
	anim.bow = tilt
	anim.rot = 0.0
	anim.ribbons = trail

	var feet := Vector2(f.x, Sim.FLOOR)
	if passed.call(SPOTTED):
		SceneKit.sound(game, "parry")
	if passed.call(LEAP):
		SceneKit.sound(game, "jump")
		SceneKit.dust(game, feet, Vector2(0, -1), 12.0)
	if passed.call(CATCH):
		game.shake = 11.0
		game.flash = 0.25
		SceneKit.sound(game, "parry")
		SceneKit.sound(game, "heavy")
		var hit: Vector2 = _perched(f, _flip(CATCH)).glass
		game.rings.append({"at": hit, "life": 14})
		for n in 12:
			game.sparks.append({"at": hit, "v": Vector2.from_angle(n * TAU / 12.0) * 2.5, "life": 36})
	if passed.call(RELEASE):
		SceneKit.sound(game, "swish")
	if passed.call(DOWN):
		SceneKit.sound(game, "land")
		for way in [-1.0, 1.0]:
			SceneKit.dust(game, feet + Vector2(way * 16.0, -3.0), Vector2(way * 2.0, -0.5), 8.0)
	if passed.call(IN_HAND):
		SceneKit.sound(game, "block")
	if passed.call(FIXED):
		SceneKit.sound(game, "parry")


## Where the Kicker's scene has got to, `t` ticks into the celebration.
static func _scene(t: int) -> float:
	for n in range(1, SCENE.size()):
		if t <= SCENE[n][0]:
			return remap(t, SCENE[n - 1][0], SCENE[n][0], SCENE[n - 1][1], SCENE[n][1])
	return float(SCENE[-1][1] + t - SCENE[-1][0])


## Eases in as he leaps and snaps back once the mirror is away.
static func _push_in(t: int) -> float:
	return 1.0 + PUSH * smoothstep(68.0, 86.0, t) * (1.0 - smoothstep(126.0, 136.0, t))


## The side of the screen the mirror comes back from: not the one it left by.
static func _side(i: int) -> float:
	return 1.0 if i == 0 else -1.0


## His stance with some of the joints moved.
static func _stance_with(changes: Dictionary) -> Dictionary:
	return Data.joints(Data.FIGURE_FOUR).merged(changes, true)


static func _crouched() -> Dictionary:
	return Data.joints([-2, -76, 0, -36, -18, -56, 12, -66, 10, -56, -15, -66, 24, -24, 14, 0, -6, -18, -14, 0])


## The back flip at scene tick `tf`: the joints turned about his hip, how high he
## is and how far round.
static func _flip(tf: float) -> Dictionary:
	var k := clampf((tf - LEAP) / FLIP, 0.0, 1.0)
	var held := Data.joints(Data.FIGURE_FOUR)   # he turns over without uncrossing his legs
	# The near leg shoots out to take the mirror.
	var reach := held.merged({"nk": Vector2(4, -24), "nf": Vector2(8, 2)}, true)
	var j: Dictionary
	if tf < LEAP + 6:
		j = SceneKit.mix(_crouched(), held, (tf - LEAP) / 6.0)
	elif tf < CATCH - 4:
		j = held
	elif tf < RELEASE:
		j = SceneKit.mix(held, reach, (tf - CATCH + 4) / 4.0)
	elif tf < LEAP + 24:
		j = SceneKit.mix(reach, held, (tf - RELEASE) / 3.0)
	else:
		j = SceneKit.mix(held, _crouched(), (tf - LEAP - 24) / 6.0)
	var angle := -TAU * k
	var hip: Vector2 = j.hip
	for key in j:
		j[key] = hip + (j[key] - hip).rotated(angle)
	return {"joints": j, "y": HEIGHT * 4.0 * k * (1.0 - k), "angle": angle}


static func _spot(f, v: Vector2, y: float) -> Vector2:
	return Vector2(f.x + v.x * f.face, Sim.FLOOR - y + v.y)


## Where the mirror's glass is, and how it leans, stood on the end of his leg.
static func _perched(f, flip: Dictionary) -> Dictionary:
	var foot: Vector2 = flip.joints.nf
	var along: Vector2 = (foot - flip.joints.nk).normalized()
	return {"glass": _spot(f, foot + along * 27.0, flip.y), "angle": wrapf(along.angle() + PI / 2.0, -PI, PI)}


## The mirror while it is out of his hand, and the glints. Stage coordinates.
static func _kicker_mirror(game, f, i: int, tick: int) -> void:
	var t := _scene(tick)
	var face := float(f.face)
	var tint: Color = game.TINTS[i]
	var grip := Vector2(-3.0 * face, 19.0)   # from the glass to the hand
	var sky := Vector2(clampf(f.x, Sim.LEFT + 450.0, Sim.WIDTH - 450.0) + _side(i) * 410.0, 92.0)
	if t >= SPOTTED and t < INBOUND:
		SceneKit.star(game, sky, 22.0 * sin((t - SPOTTED) / float(INBOUND - SPOTTED) * PI), Color.WHITE)
	elif t >= INBOUND and t < CATCH:
		# It comes in ever faster, and hits his foot at full speed.
		var end := _perched(f, _flip(CATCH))
		var path := func(k: float) -> Vector2:
			var u := pow(clampf(k, 0.0, 1.0), 1.7)
			return sky.lerp(end.glass, u) + Vector2(0, -50.0 * sin(u * PI))
		var k := (t - INBOUND) / float(CATCH - INBOUND)
		var u := pow(k, 1.7)
		for g in range(5, 0, -1):
			game.draw_line(path.call(k - g * 0.07), path.call(k - (g - 1) * 0.07), Color(1.0, 0.82, 0.25, 0.7 - g * 0.12), (16.0 - g * 2.5) * u + 1.0)
		# Leaves and snow it picked up on the way.
		for g in range(1, 8):
			var bit: Vector2 = path.call(k - g * 0.06) + Vector2(sin(t * 0.3 + g * 2.0) * 9.0, g * 3.0)
			if g % 2 == 0:
				game.draw_circle(bit, 2.5, Color(1, 1, 1, 0.9))
			else:
				var leaf := Vector2.from_angle(t * 0.25 + g) * 6.0
				game.draw_colored_polygon(PackedVector2Array([bit - leaf, bit + leaf.orthogonal() * 0.5, bit + leaf, bit - leaf.orthogonal() * 0.5]), Color("7fc25a"))
		KickerLook.mirror(game, path.call(k) + grip, face, end.angle - (1.0 - u) * TAU * 3.0, tint, lerpf(0.12, 1.0, u))
	elif t >= CATCH and t < RELEASE:
		var on := _perched(f, _flip(t))
		KickerLook.mirror(game, on.glass + grip, face, on.angle, tint)
		if t < CATCH + 4:
			SceneKit.star(game, on.glass, 48.0 * (1.0 - (t - CATCH) / 4.0), Color(1.0, 0.85, 0.35))
	elif t >= RELEASE and t < IN_HAND:
		var off := _perched(f, _flip(RELEASE))
		var k := (t - RELEASE) / float(IN_HAND - RELEASE)
		var at: Vector2 = off.glass.lerp(_spot(f, Vector2(30, -103), 0.0), k) + Vector2(0, -4.0 * 60.0 * k * (1.0 - k))
		KickerLook.mirror(game, at + grip, face, lerpf(off.angle, -TAU, k), tint)
	var glint := -1.0
	if t >= IN_HAND and t < IN_HAND + 12:
		glint = t - IN_HAND
	elif t >= FIXED + 4 and fposmod(t - FIXED - 4, 100.0) < 12.0:
		glint = fposmod(t - FIXED - 4, 100.0)
	if glint >= 0.0:
		SceneKit.star(game, _spot(f, Vector2(36, -122), 0.0), 20.0 * sin(glint / 12.0 * PI), Color.WHITE)

static func pose(game, f, i: int, t: int) -> void:
	celebrate(game, f, game.sim.fighters[1 - i], game.anims[i], _side(i), t)

static func zoom(t: int) -> float:
	return _push_in(t)

static func draw(game, f, i: int, t: int, _at: Vector2, _shift: Vector2, tint: Color) -> void:
	if t >= LANDED:
		SceneKit.confetti(game, t - LANDED, t, tint)
	game.draw_set_transform(game.view_offset, 0.0, Vector2.ONE * game.view_scale)
	_kicker_mirror(game, f, i, t)

## His name lands with his feet.
static func name_at() -> int:
	return LANDED
