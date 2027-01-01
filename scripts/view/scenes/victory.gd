extends RefCounted
## The winner's celebration. It only poses, moves and paints the winner, from a clock
## both online peers share, so they stay in step.

const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Data := preload("res://scripts/anim/anim_data.gd")
const WalkIn := preload("res://scripts/view/scenes/walkin.gd")
const Moves := preload("res://scripts/sim/moves.gd")

const AT := 210      # ticks after the knockout, once the announcer has had his say

# The Ninja: flick the blade clean, sheathe it, then bow to the loser.
const FLICK := 34
const DRAW_BACK := 66
const SLIDE := 88
const CLICK := 138
const TURN := 160
const BOW := 176
const RISE := 262
const ROOM := 140.0  # how far off the loser he stands to bow

# The Brawler: punch, punch, kick, kick, leaping uppercut in one run, then his fist in the air.
const ONE_TWO := 30
const UPPER := 80
const LAND := 124
const PUMP := 144

# Each strike and the tick it starts: as the one before reaches the end of its hold.
const COMBO := [["jab", ONE_TWO], ["cross", 40], ["roundhouse", 50], ["spin", 64]]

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

static func time(game) -> int:
	var r = game.rounds
	return r.since_ko - AT if r.champion >= 0 and r.since_ko >= AT else -1

static func step(game) -> void:
	var t := time(game)
	if t < 0:
		return
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	# Look wherever he is: the stage is wider than the screen.
	game.cam_zoom = _push_in(t) if f.kit_id == "kicker" else 1.0
	var half: float = 450.0 / game.cam_zoom
	game.cam_x = clampf(f.x, Sim.LEFT + half, Sim.WIDTH - half)
	# Whatever he was doing when the match ended, he stops.
	f.state = "normal"
	f.move = ""
	f.vx = 0.0
	f.vy = 0.0
	f.y = 0.0
	match f.kit_id:
		"ninja":
			_ninja(game, f, game.sim.fighters[1 - i], game.anims[i], t)
		"volt":
			_volt(game, f, game.anims[i], t)
		"kicker":
			_kicker(game, f, game.sim.fighters[1 - i], game.anims[i], _side(i), t)
		_:
			var foe = game.sim.fighters[1 - i]
			if t < ONE_TWO:
				_make_room(f, foe)
			f.face = 1 if foe.x >= f.x else -1
			_brawler(game, f, game.anims[i], t)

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
		j = WalkIn._mix(_crouched(), held, (tf - LEAP) / 6.0)
	elif tf < CATCH - 4:
		j = held
	elif tf < RELEASE:
		j = WalkIn._mix(held, reach, (tf - CATCH + 4) / 4.0)
	elif tf < LEAP + 24:
		j = WalkIn._mix(reach, held, (tf - RELEASE) / 3.0)
	else:
		j = WalkIn._mix(held, _crouched(), (tf - LEAP - 24) / 6.0)
	var angle := -TAU * k
	var hip: Vector2 = j.hip
	for key in j:
		j[key] = hip + (j[key] - hip).rotated(angle)
	return {"joints": j, "y": HEIGHT * 4.0 * k * (1.0 - k), "angle": angle}

static func _spot(f, v: Vector2, y: float) -> Vector2:
	return Vector2(f.x + v.x * f.face, Sim.FLOOR - y + v.y)

## He turns his back on where it comes from, back flips to catch it on his foot
## without looking, lands, and carries on admiring himself.
static func _kicker(game, f, foe, anim, side: float, tick: int) -> void:
	var t := _scene(tick)
	var before := _scene(tick - 1)
	var passed := func(mark: int) -> bool: return before < mark and t >= mark
	var was: float = f.x
	if t < SPOTTED:
		_make_room(f, foe)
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
		j = WalkIn._strolling(f.x * f.face)
		for key in ["ne", "nh", "fe", "fh"]:
			j[key] = stance[key]
	elif t >= LEAP - 7 and t < LEAP:
		j = WalkIn._mix(stance, _crouched(), (t - LEAP + 7) / 6.0)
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
		j = WalkIn._mix(_crouched(), admire, (t - DOWN - 5) / 8.0)
		tilt = -0.14 if t < IN_HAND else -0.08
	elif t >= FIX and t < FIXED:
		var sweep := fposmod((t - FIX - 8) / 11.0, 1.0)
		if t < FIX + 8:
			j = WalkIn._mix(admire, comb_a, (t - FIX) / 8.0)
		else:
			j = WalkIn._mix(comb_a, comb_b, sweep * 1.5) if sweep < 0.67 else WalkIn._mix(comb_b, comb_a, (sweep - 0.67) * 3.0)
		j["comb"] = Vector2.ZERO
		tilt = -0.12
	elif t >= FIXED:
		j = WalkIn._mix(comb_a, admire, (t - FIXED) / 8.0)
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
		WalkIn._sound(game, "parry")
	if passed.call(LEAP):
		WalkIn._sound(game, "jump")
		WalkIn._dust(game, feet, Vector2(0, -1), 12.0)
	if passed.call(CATCH):
		game.shake = 11.0
		game.flash = 0.25
		WalkIn._sound(game, "parry")
		WalkIn._sound(game, "heavy")
		var hit: Vector2 = _perched(f, _flip(CATCH)).glass
		game.rings.append({"at": hit, "life": 14})
		for n in 12:
			game.sparks.append({"at": hit, "v": Vector2.from_angle(n * TAU / 12.0) * 2.5, "life": 36})
	if passed.call(RELEASE):
		WalkIn._sound(game, "swish")
	if passed.call(DOWN):
		WalkIn._sound(game, "land")
		for way in [-1.0, 1.0]:
			WalkIn._dust(game, feet + Vector2(way * 16.0, -3.0), Vector2(way * 2.0, -0.5), 8.0)
	if passed.call(IN_HAND):
		WalkIn._sound(game, "block")
	if passed.call(FIXED):
		WalkIn._sound(game, "parry")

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
		WalkIn._star(game, sky, 22.0 * sin((t - SPOTTED) / float(INBOUND - SPOTTED) * PI), Color.WHITE)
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
			WalkIn._star(game, on.glass, 48.0 * (1.0 - (t - CATCH) / 4.0), Color(1.0, 0.85, 0.35))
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
		WalkIn._star(game, _spot(f, Vector2(36, -122), 0.0), 20.0 * sin(glint / 12.0 * PI), Color.WHITE)

## Gold and his own colour, falling from the moment `since` counts from.
static func _confetti(game, since: int, t: int, tint: Color) -> void:
	for n in 60:
		var p := Vector2(fposmod(n * 83.0, 900.0), fposmod(n * 41.0 + since * (2.0 + n % 3), 520.0))
		game.draw_line(p, p + Vector2.from_angle(n + t * 0.2) * 9.0, Color("ffd23f") if n % 3 else tint, 4.0)

static func _volt(game, f, anim, t: int) -> void:
	anim.forced = "crouch" if t < 25 else "raise_high"
	if t >= 30 and t % 40 == 30:
		Lightning.zap(game, "strike", Vector2(f.x, Sim.FLOOR), Vector2(f.x, Sim.FLOOR), 24)
		game.shake = 12.0
		game.flash = 0.35
		WalkIn._sound(game, "thunder")

## Steps back from the loser, far enough not to be celebrating on top of him.
static func _make_room(f, foe) -> void:
	if absf(f.x - foe.x) < ROOM:
		var side := signf(f.x - foe.x) if f.x != foe.x else -float(f.face)
		var spot: float = foe.x + side * ROOM
		if spot < Sim.LEFT + 40.0 or spot > Sim.WIDTH - 40.0:
			spot = foe.x - side * ROOM
		f.x = move_toward(f.x, spot, 5.0)

## Holds the blade at `deg`, with the second hand left free of the hilt. Set outright:
## the pose's own resting angle would otherwise drag it back every tick.
static func _blade(anim, deg: float) -> void:
	anim.blade = deg
	anim.flat = 0.0
	anim.grip = 0.0

static func _ninja(game, f, foe, anim, t: int) -> void:
	if t < FLICK:
		_make_room(f, foe)
	f.face = 1 if foe.x >= f.x else -1

	var pose := "crouch"
	if t >= BOW and t < RISE:
		pose = "bow"
	elif t >= TURN:
		pose = "attention"
	elif t >= SLIDE:
		pose = "noto_in"
	elif t >= DRAW_BACK:
		pose = "noto_out"
	elif t >= FLICK + 14:
		pose = "flick_low"
	elif t >= FLICK:
		pose = "flick_high"
	elif t >= 20:
		pose = "ready"
	anim.forced = pose

	if t >= FLICK and t < FLICK + 14:
		_blade(anim, lerpf(Anim.GUARD, -150.0, smoothstep(0.0, 10.0, t - FLICK)))
	elif t >= FLICK + 14 and t < DRAW_BACK:
		_blade(anim, lerpf(-150.0, 42.0, clampf((t - FLICK - 14) / 4.0, 0.0, 1.0)))
	elif t >= DRAW_BACK and t < CLICK:
		# Back over the shoulder, to lie along the scabbard.
		_blade(anim, lerpf(42.0, -185.0, smoothstep(0.0, float(SLIDE - DRAW_BACK), t - DRAW_BACK)))
		anim.scabbard = clampf((t - DRAW_BACK) / 10.0, 0.0, 1.0)
		if t >= SLIDE:
			# The hand rides the blade home, slow at the last.
			var k := 1.0 - pow(1.0 - (t - SLIDE) / float(CLICK - SLIDE), 2.0)
			anim.pose = Anim.blend(Data.POSES.noto_out, Data.POSES.noto_in, k)
	anim.stowed = t >= CLICK
	if t >= CLICK:
		anim.scabbard = 1.0
		anim.grip = 0.0
	# The head goes down with the back, and comes up with it.
	anim.bow = lerpf(anim.bow, 0.75 if pose == "bow" else 0.0, 0.14)
	if pose == "bow" or (t >= RISE and t < RISE + 30):
		anim.pose = Anim.blend(Data.POSES.attention, Data.POSES.bow, anim.bow / 0.75)

	if t == FLICK + 14:
		WalkIn._sound(game, "blade")
	if t == SLIDE:
		WalkIn._sound(game, "swish")
	if t == CLICK:
		WalkIn._sound(game, "block")

## One of the fight's own attacks, `at` ticks in: its pose and the trail it leaves.
## It flows out of whatever pose he was in when it started.
static func _strike(f, anim, id: String, at: int) -> void:
	if at == 0:
		anim.from = anim.pose.duplicate()
		anim.swing += 1
	anim.pose = Anim.attack_pose(id, at, anim.from)
	f.move = id
	f.t = at
	anim._add_trail(f)
	f.move = ""

static func _brawler(game, f, anim, t: int) -> void:
	var feet := Vector2(f.x, Sim.FLOOR)
	anim.rot = 0.0
	anim.forced = "idle"
	if t >= ONE_TWO and t < UPPER:
		var n := COMBO.size() - 1
		while t < COMBO[n][1]:
			n -= 1
		var id: String = COMBO[n][0]
		var m: Dictionary = Moves.MOVES[id]
		var at: int = t - COMBO[n][1]
		_strike(f, anim, id, at)
		if at == m.startup:
			var kick: bool = m.limb.begins_with("f")
			var tip: Vector2 = anim.joint(f, Anim.LIMB[m.limb])
			game.impacts.append({"at": tip, "dir": f.face, "blocked": false, "life": 9, "size": 1.4 if kick else 0.8})
			game.shake = 12.0 if kick else 6.0
			WalkIn._sound(game, "heavy" if kick else "punch")
	elif t >= UPPER and t < LAND:
		# The fight's own uppercut, held at full stretch while it carries him up.
		_strike(f, anim, "uppercut", mini(t - UPPER, 10))
		var k := clampf((t - UPPER - 6) / float(LAND - UPPER - 6), 0.0, 1.0)
		f.y = 130.0 * 4.0 * k * (1.0 - k)
		if t == UPPER + 6:
			WalkIn._sound(game, "heavy")
			WalkIn._dust(game, feet, Vector2(0, -1), 14.0)
	elif t >= LAND and t < PUMP:
		anim.forced = "squat" if t < LAND + 8 else "stand"
		if t == LAND:
			WalkIn._slam(game, f.x, 16.0)
			game.flash = 0.0
			WalkIn._sound(game, "ko")
	elif t >= PUMP:
		# Two pumps of the fist, and it stays up.
		anim.forced = "champion" if (t >= PUMP + 10 and t < PUMP + 24) or t >= PUMP + 34 else "pump"
		if t in [PUMP + 10, PUMP + 34]:
			WalkIn._sound(game, "block")

static func draw(game) -> void:
	var t := time(game)
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	var tint: Color = game.TINTS[i]
	var at := Vector2(f.x, Sim.FLOOR)
	var shift := Vector2(450.0 - game.cam_x, 0)   # stage to screen
	match f.kit_id:
		"ninja":   # black feathers drift down
			for n in 40:
				var p := Vector2(fposmod(n * 97.0 + sin(t * 0.03 + n) * 30.0, 900.0), 60.0 + fposmod(n * 53.0 + t * 1.3, 390.0))
				var way := Vector2.from_angle(n + sin(t * 0.05 + n)) * 9.0
				game.draw_line(p - way, p + way, Color(0.02, 0.0, 0.05, 0.9), 5.0)
			game.draw_set_transform(shift)
			_ninja_shine(game, f, at, t)
		"volt":   # a ring of sparks circles him
			game.draw_set_transform(shift)
			for n in 10:
				var a := t * 0.12 + n * TAU / 10.0
				var p := at + Vector2(cos(a) * 62.0, -60.0 + sin(a) * 20.0)
				game.draw_line(p, p + Vector2.from_angle(a * 3.0) * 14.0, Color("bff0ff"), 3.0)
		"kicker":
			if t >= LANDED:
				_confetti(game, t - LANDED, t, tint)
			game.draw_set_transform(game.view_offset, 0.0, Vector2.ONE * game.view_scale)
			_kicker_mirror(game, f, i, t)
		_:   # gold confetti, once he's landed
			if t >= LAND:
				_confetti(game, t - LAND, t, tint)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * smoothstep(0.0, 20.0, float(t))
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520 - bar, 900, bar), Color.BLACK)
	# The Brawler's name lands with his fist, the Kicker's with his feet.
	var from: int = {"volt": 45, "ninja": 45, "kicker": LANDED}.get(f.kit_id, LAND)
	if t >= from:
		var k := smoothstep(0.0, 14.0, float(t - from))
		var size := 60
		var who: String = Roster.get_kit(f.kit_id).name.to_upper()
		Hud.banner(game, "%s WINS" % who, 140, size, Color(tint, k))
		Hud.banner(game, "%d - %d" % [game.rounds.wins[i], game.rounds.wins[1 - i]], 185, 28, Color(Color("ffd23f"), k))
	if t >= 45 and not game.mobile:
		game._text("R: rematch    Esc: title", 0, 495, 16, Color(1, 1, 1, smoothstep(45.0, 65.0, float(t))), 900)

## The arc of the flick, and the glint as the guard meets the scabbard.
static func _ninja_shine(game, f, at: Vector2, t: int) -> void:
	var face := float(f.face)
	var swing := t - FLICK - 14
	if swing >= 0 and swing < 12:
		var fade := 1.0 - swing / 12.0
		var from := -2.2 if face > 0.0 else PI + 2.2
		var to := 0.75 if face > 0.0 else PI - 0.75
		game.draw_arc(at + Vector2(face * 12.0, -76), 66.0, from, to, 24, Color(1, 1, 1, fade), 7.0 * fade + 1.0)
	if t >= CLICK and t < CLICK + 16:
		var g := at + Vector2(face * 8.0, -57)
		var size := 30.0 * sin((t - CLICK) / 16.0 * PI)
		game.draw_line(g - Vector2(size, 0), g + Vector2(size, 0), Color.WHITE, 2.5)
		game.draw_line(g - Vector2(0, size), g + Vector2(0, size), Color.WHITE, 2.5)
