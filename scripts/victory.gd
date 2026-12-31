extends RefCounted
## The winner's celebration. It only poses, moves and paints the winner, from a clock
## both online peers share, so they stay in step.

const Sim := preload("res://scripts/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Anim := preload("res://scripts/anim.gd")
const Data := preload("res://scripts/anim_data.gd")
const WalkIn := preload("res://scripts/walkin.gd")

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

# The Brawler: power up, roar, flurry, high kick, backflip, fist into the floor.
const ROAR := 34
const FLURRY := 58
const KICK := 106
const LEAP := 128
const SLAM := 174
const STAND := 206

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
			if t < ROAR:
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

static func _brawler(game, f, anim, t: int) -> void:
	var feet := Vector2(f.x, Sim.FLOOR)
	var face := float(f.face)
	anim.rot = 0.0
	if t < ROAR:
		anim.forced = "charge_deep" if t > 8 else "crouch"
		game.shake = maxf(game.shake, 7.0 * t / ROAR)
		if t % 5 == 0:
			WalkIn._dust(game, feet + Vector2(randf_range(-60, 60), -4), Vector2(0, -2.5), 6.0)
		if t == 6:
			WalkIn._sound(game, "dash")
	elif t < FLURRY:
		anim.forced = "burst"
		if t == ROAR:
			WalkIn._slam(game, f.x, 30.0)
			WalkIn._sound(game, "explosion")
	elif t < KICK:   # six punches, left, right, left
		var n := (t - FLURRY) / 8
		var at := (t - FLURRY) % 8
		var out := "punch_lead" if n % 2 == 0 else "punch_rear"
		anim.forced = out if at < 5 else "idle"
		if at == 1:
			anim.pose = Data.POSES[out].duplicate()   # snap to full reach
			var fist := feet + Vector2(face * (70.0 if n % 2 == 0 else 80.0), -90.0 if n % 2 == 0 else -86.0)
			game.impacts.append({"at": fist, "dir": f.face, "blocked": false, "life": 9, "size": 0.9 + n * 0.1})
			game.shake = maxf(game.shake, 6.0)
			WalkIn._sound(game, "punch")
	elif t < LEAP:
		anim.forced = "high_kick"
		if t == KICK + 3:
			anim.pose = Data.POSES.high_kick.duplicate()
			game.impacts.append({"at": feet + Vector2(face * 86.0, -92), "dir": f.face, "blocked": false, "life": 9, "size": 1.6})
			game.shake = 14.0
			WalkIn._sound(game, "heavy")
	elif t < SLAM:
		var k := (t - LEAP) / float(SLAM - LEAP)
		# Up fast, hang at the top through a backflip, then drop like a stone.
		f.y = 210.0 * (sin(minf(k / 0.45, 1.0) * PI / 2.0) if k < 0.7 else 1.0 - pow((k - 0.7) / 0.3, 2.0))
		var turn := smoothstep(0.08, 0.66, k)
		anim.forced = "tuck" if k < 0.66 else "dive_fist"
		anim.rot = wrapf(-TAU * turn, -PI, PI)
		if t == LEAP:
			WalkIn._slam(game, f.x, 14.0)
			WalkIn._sound(game, "jump")
		if t == LEAP + 32:
			WalkIn._sound(game, "blade")
	elif t < STAND:
		anim.forced = "impact"
		if t == SLAM:
			anim.pose = Data.POSES.impact.duplicate()
			WalkIn._slam(game, f.x, 40.0)
			game.flash = 0.9
			WalkIn._sound(game, "ko")
			WalkIn._sound(game, "explosion")
	else:
		anim.forced = "champion"
		if t == STAND + 8:
			WalkIn._slam(game, f.x, 16.0)
			WalkIn._sound(game, "burst")
	if t >= KICK and t < SLAM and t % 3 == 0:
		var body: Dictionary = game._skeleton(f, anim)
		game.ghosts.append({"limbs": body.limbs, "head": body.head, "i": game.rounds.champion, "life": 12})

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
		_:
			game.draw_set_transform(shift)
			_brawler_fire(game, f, tint, t)
			game.draw_set_transform(Vector2.ZERO)
			if t >= SLAM:   # gold confetti
				for n in 90:
					var p := Vector2(fposmod(n * 83.0, 900.0), fposmod(n * 41.0 + (t - SLAM) * (3.0 + n % 3), 520.0))
					game.draw_line(p, p + Vector2.from_angle(n + t * 0.2) * 10.0, Color("ffd23f") if n % 3 else tint, 4.0)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * smoothstep(0.0, 20.0, float(t))
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520 - bar, 900, bar), Color.BLACK)
	# The Brawler's name lands with his fist.
	var from := SLAM if f.kit_id != "volt" and f.kit_id != "ninja" else 45
	if t >= from:
		var k := smoothstep(0.0, 14.0, float(t - from))
		var size := 60 if from == 45 else int(lerpf(120.0, 68.0, k))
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

## Flames of his colour and gold, cracks under the last blow, and rocks thrown up.
static func _brawler_fire(game, f, tint: Color, t: int) -> void:
	var feet := Vector2(f.x, Sim.FLOOR)
	var body := feet - Vector2(0, f.y)
	var power := smoothstep(0.0, float(ROAR), float(t))
	var burst := 0.0
	if t >= ROAR:
		burst = maxf(0.0, 1.0 - (t - ROAR) / 24.0)
	if t >= SLAM:
		burst = maxf(0.0, 1.0 - (t - SLAM) / 30.0)
	# A pillar of light on the roar and on the slam.
	if burst > 0.0:
		for n in 3:
			var w := (130.0 - n * 38.0) * (0.4 + burst)
			game.draw_rect(Rect2(f.x - w * 0.5, 0, w, Sim.FLOOR), Color(1.0, 0.75 + n * 0.1, 0.2 + n * 0.2, 0.28 * burst))
	if t >= SLAM:
		for n in 13:   # the floor breaks open
			var way := Vector2.from_angle(n * TAU / 13.0 + 0.2) * Vector2(1.0, 0.22)
			var far := (150.0 + (n % 3) * 50.0) * smoothstep(0.0, 8.0, float(t - SLAM))
			var mid := feet + way * far * 0.5 + Vector2(0, 6 if n % 2 == 0 else -5)
			var line := PackedVector2Array([feet, mid, feet + way * far])
			game.draw_polyline(line, Color(1.0, 0.45, 0.1, 0.9), 6.0)
			game.draw_polyline(line, Color(1.0, 0.9, 0.5), 2.0)
		var age := float(t - SLAM)
		for n in 18:   # rocks
			var v := Vector2((n - 8.5) * 1.1, -7.0 - (n * 5 % 7))
			var rock := feet + v * age + Vector2(0, 0.22 * age * age)
			if rock.y <= Sim.FLOOR:
				game.draw_circle(rock, 4.0 + n % 4 * 1.5, Color(0.2, 0.12, 0.14))
	elif t < ROAR:
		for n in 14:   # pebbles lift off the floor as he gathers himself
			var lift := power * (20.0 + (n * 37 % 70))
			game.draw_circle(feet + Vector2((n - 6.5) * 19.0, -lift - sin(t * 0.3 + n) * 4.0), 3.0 + n % 3, Color(0.25, 0.15, 0.18, power))
	# A glow, and flames licking up round him.
	for n in 3:
		game.draw_circle(body - Vector2(0, 62), (78.0 - n * 18.0) * power * (1.0 + 0.08 * sin(t * 0.4)), Color(1.0, 0.75, 0.2, 0.08 + n * 0.04))
	for n in 22:
		var rise := fposmod(t * 6.0 + n * 29.0, 140.0)
		var from := body + Vector2(sin(n * 2.4 + t * 0.05) * (46.0 - rise * 0.15), -rise + 6.0)
		var color := Color("ffd23f") if n % 2 else tint
		game.draw_line(from, from - Vector2(0, 16.0 + 14.0 * power), Color(color, 0.8 * power * (1.0 - rise / 140.0)), 5.0)
	# Him again, in front of his own fire.
	game._body(f, game.anims[game.rounds.champion], tint, 1.0, false)
