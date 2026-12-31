extends RefCounted
## The winner's celebration. It only poses, moves and paints the winner, from a clock
## both online peers share, so they stay in step.

const Sim := preload("res://scripts/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Anim := preload("res://scripts/anim.gd")
const Data := preload("res://scripts/anim_data.gd")
const WalkIn := preload("res://scripts/walkin.gd")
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

# The Brawler: a jab, a cross, two kicks, a leaping uppercut, then his fist in the air.
const ONE_TWO := 30
const KICKS := 70
const UPPER := 150
const LAND := 194
const PUMP := 214
const SHOW := 0.7    # the kicks play a little slower than in a fight, to be seen

# Each strike: [move, first tick, speed]
const COMBO := [["jab", ONE_TWO, 1.0], ["cross", 49, 1.0], ["roundhouse", KICKS, SHOW], ["spin", 110, SHOW]]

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
	game.cam_zoom = 1.0
	game.cam_x = clampf(f.x, Sim.LEFT + 450.0, Sim.WIDTH - 450.0)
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
		_:
			var foe = game.sim.fighters[1 - i]
			if t < ONE_TWO:
				_make_room(f, foe)
			f.face = 1 if foe.x >= f.x else -1
			_brawler(game, f, game.anims[i], t)

static func _volt(game, f, anim, t: int) -> void:
	anim.forced = "crouch" if t < 25 else "raise_high"
	if t >= 30 and t % 40 == 30:
		game._zap("strike", Vector2(f.x, Sim.FLOOR), Vector2(f.x, Sim.FLOOR), 24)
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
static func _strike(f, anim, id: String, at: float) -> void:
	anim.pose = Anim.attack_pose(id, at, Data.POSES.idle)
	f.move = id
	f.t = int(at)
	anim.from = Data.POSES.idle.duplicate()
	anim.swing = id.hash()
	anim._add_trail(f)
	f.move = ""

static func _brawler(game, f, anim, t: int) -> void:
	var feet := Vector2(f.x, Sim.FLOOR)
	anim.rot = 0.0
	anim.forced = "idle"
	if t >= ONE_TWO and t < UPPER:
		for hit in COMBO:
			var m: Dictionary = Moves.MOVES[hit[0]]
			var at: float = (t - hit[1]) * hit[2]
			if at < 0.0 or at >= m.startup + m.hold + m.recovery:
				continue
			_strike(f, anim, hit[0], at)
			var contact: int = hit[1] + ceili(m.startup / hit[2])
			if t == contact:
				var kick: bool = hit[2] == SHOW
				var tip: Vector2 = anim.joint(f, Anim.LIMB[m.limb])
				game.impacts.append({"at": tip, "dir": f.face, "blocked": false, "life": 9, "size": 1.4 if kick else 0.8})
				game.shake = 12.0 if kick else 6.0
				WalkIn._sound(game, "heavy" if kick else "punch")
	elif t >= UPPER and t < LAND:
		# The fight's own uppercut, held at full stretch while it carries him up.
		anim.pose = Anim.attack_pose("uppercut", mini(t - UPPER, 10), Data.POSES.idle)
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
		_:   # gold confetti, once he's landed
			if t >= LAND:
				for n in 60:
					var p := Vector2(fposmod(n * 83.0, 900.0), fposmod(n * 41.0 + (t - LAND) * (2.0 + n % 3), 520.0))
					game.draw_line(p, p + Vector2.from_angle(n + t * 0.2) * 9.0, Color("ffd23f") if n % 3 else tint, 4.0)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * smoothstep(0.0, 20.0, float(t))
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520 - bar, 900, bar), Color.BLACK)
	# The Brawler's name lands with his fist.
	var from := LAND if f.kit_id != "volt" and f.kit_id != "ninja" else 45
	if t >= from:
		var k := smoothstep(0.0, 14.0, float(t - from))
		var size := 60
		var who: String = Roster.get_kit(f.kit_id).name.to_upper()
		game._banner("%s WINS" % who, 140, size, Color(tint, k))
		game._banner("%d - %d" % [game.rounds.wins[i], game.rounds.wins[1 - i]], 185, 28, Color(Color("ffd23f"), k))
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
