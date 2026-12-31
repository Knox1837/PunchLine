extends RefCounted
## The entrance before a match: a black title card, then both fighters come in.
## It poses the real fighters but never steps the sim. _restart() puts them back.

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Data := preload("res://scripts/anim_data.gd")

const CARD := 90      # ticks of black with the names
const ARRIVE := 90    # ticks to reach the mark
const END := 270      # 4.5 s in all

static func step(game) -> void:
	game.walkin += 1
	if game.walkin >= END:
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
	game._effects()
	game._volt_effects()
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
			_ninja(game, f, anim, t, mark, from)
		"volt":
			# Jumps forward in bursts of lightning, then calls the thunder down.
			var hop := mini(t / 22, 4)
			var x := lerpf(from, mark, hop / 4.0)
			if x != f.x and hop > 0:
				game._zap("path", Vector2(f.x, at.y), Vector2(x, at.y), 14)
				game._zap("nova", Vector2(x, at.y), Vector2(x, at.y), 10)
				_sound(game, "zap")
			f.x = x
			if t == 110:
				game._zap("strike", Vector2(mark, Sim.FLOOR), Vector2(mark, Sim.FLOOR), 24)
				game.shake = 18.0
				game.flash = 0.6
				_sound(game, "thunder")
			_moves(f, t - 112, ["volt_upper"])
		_:
			_brawler(game, f, anim, t, mark)

## Crashes in at an angle, dusts himself off, cracks his neck and knuckles.
static func _brawler(game, f, anim, t: int, mark: float) -> void:
	var fall := clampf(t / 22.0, 0.0, 1.0)
	var slide := 1.0 - pow(1.0 - clampf((t - 22) / 20.0, 0.0, 1.0), 2.0)
	f.x = mark - f.face * (lerpf(360.0, 90.0, fall) if t < 22 else 90.0 * (1.0 - slide))
	f.y = 420.0 * (1.0 - fall * fall)
	if t < 22:
		anim.forced = "meteor"
	elif t < 44:
		anim.forced = "skid"
		if t % 3 == 0:
			_dust(game, Vector2(f.x + f.face * 30.0, Sim.FLOOR - 4.0), Vector2(f.face * 3.0, -1.0), 13.0)
	elif t < 62:
		anim.forced = "stand"
	elif t < 104:   # flick, flick: dust off one shoulder
		var out := (t - 62) % 14 >= 7
		anim.forced = "brush_out" if out else "brush_in"
		if (t - 62) % 14 == 7:
			for n in 4:
				_dust(game, Vector2(f.x - f.face * 12.0, Sim.FLOOR - 88.0), Vector2(f.face * (1.0 + n), -1.5 + n * 0.6), 5.0)
			_sound(game, "swish")
	elif t < 134:
		anim.forced = "neck_back" if t < 118 else "neck_fore"
	elif t < 162:
		anim.forced = "knuckle" if (t - 134) % 14 < 7 else "knuckle_crush"
	else:
		anim.forced = "flex"
	if t in [108, 122, 141, 155]:
		_sound(game, "block")
		game.shake = maxf(game.shake, 4.0)
	if t == 22:
		_slam(game, f.x, 26.0)
		_sound(game, "ko")
	if t == 163:
		_slam(game, mark, 18.0)
		_sound(game, "heavy")

## Night falls on his side, crows gather, two eyes open, and one cut ends it.
static func _ninja(game, f, anim, t: int, mark: float, from: float) -> void:
	f.y = 0.0
	f.x = mark if t >= 96 else from   # nobody there until the crows burst
	anim.forced = "crouch" if t < 124 else "ready"
	if t >= 144:
		anim.forced = ""
	_moves(f, t - 144, ["draw_cut"])
	if t == 20 or t == 60:
		_sound(game, "substitute")
	if t == 96:
		game._smoke(Vector2(mark, Sim.FLOOR - 50.0))
		_sound(game, "warp")
	if t == 134:
		_sound(game, "blade")
	if t == 152:
		game.flash = 0.5
		game.shake = 18.0
		_sound(game, "slash")

static func _dust(game, at: Vector2, v: Vector2, r: float) -> void:
	game.puffs.append({"at": at, "v": v, "life": 22, "r": r})

## The dark over the ninja's half. At the cut it splits and slides apart.
static func _night(game, i: int, t: int) -> void:
	var x: float = [300.0, 600.0][i]
	var face := 1.0 if i == 0 else -1.0
	var edge := 0.0 if i == 0 else 900.0
	var dark := Color(0.02, 0.0, 0.05, 0.95 * smoothstep(0.0, 28.0, float(t)))
	if t < 152:
		for n in 6:   # a soft edge toward the other fighter
			var w := 150.0 + n * 16.0
			var shade := Color(dark, dark.a * (1.0 if n == 0 else 0.3))
			game.draw_rect(Rect2(edge, 50, face * (absf(x - edge) + w), 420).abs(), shade)
	else:
		var k := clampf((t - 152) / 24.0, 0.0, 1.0)
		var far := x + face * 170.0
		var move := Vector2(face * -40.0, 240.0) * k * k
		dark.a *= 1.0 - k
		if dark.a > 0.02:
			var top := [Vector2(edge, 50), Vector2(far, 50), Vector2(far, 200), Vector2(edge, 320)]
			var low := [Vector2(edge, 320), Vector2(far, 200), Vector2(far, 470), Vector2(edge, 470)]
			game.draw_colored_polygon(PackedVector2Array(top.map(func(v): return v - move)), dark)
			game.draw_colored_polygon(PackedVector2Array(low.map(func(v): return v + move)), dark)

static func _shadow(game, i: int, t: int) -> void:
	var x: float = [300.0, 600.0][i]
	var face := 1.0 if i == 0 else -1.0
	var tint: Color = game.TINTS[i]
	_night(game, i, t)
	var moon := smoothstep(20.0, 70.0, float(t)) * (1.0 - smoothstep(152.0, 176.0, float(t)))
	for n in 3:
		game.draw_circle(Vector2(x, 140), 40.0 + n * 14.0, Color(0.85, 0.08, 0.14, moon * (0.9 if n == 0 else 0.12)))
	for n in 16:   # crows close in from all round, then burst away
		var age := t - 42 - n * 2
		if age < 0 or t > 128:
			continue
		var centre := Vector2(x, Sim.FLOOR - 60.0)
		var r := lerpf(330.0, 14.0, clampf(age / float(96 - 42 - n * 2), 0.0, 1.0))
		if t > 96:
			r = 14.0 + (t - 96) * 13.0
		var at := centre + Vector2.from_angle(n * 2.4 + t * 0.07) * Vector2(r, r * 0.6)
		var flap := sin(t * 0.8 + n) * 8.0
		var wings := PackedVector2Array([at + Vector2(-13, -flap), at, at + Vector2(13, -flap)])
		game.draw_polyline(wings, Color(0.55, 0.3, 0.75), 6.0)
		game.draw_polyline(wings, Color.BLACK, 3.0)
	for n in 9:   # low mist
		var drift := fposmod(n * 53.0 + t * 1.2, 260.0) - 130.0
		game.draw_circle(Vector2(x + drift, Sim.FLOOR + 4.0), 38.0, Color(0.5, 0.4, 0.7, 0.05 * moon))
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
		var a := Vector2(x - face * 320.0, 340)
		var b := Vector2(x + face * 260.0, 170)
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
	for i in 2:
		var kit: String = game.sim.picks[i]
		var x: float = [300.0, 600.0][i]
		var tint: Color = game.TINTS[i]
		var floor_at := Vector2(x, Sim.FLOOR)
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
			for crack in [108, 122, 141, 155]:
				if t >= crack and t < crack + 12:
					var at := floor_at + Vector2(face * (34.0 if crack > 130 else -30.0), -(86.0 if crack > 130 else 124.0) - (t - crack))
					game._text("CRACK!", at.x - 60.0, at.y, 20, Color("ffd23f"), 120)
			if t >= 163:
				for n in 16:
					var rise := fposmod(t * 7.0 + n * 37.0, 150.0)
					var from := floor_at + Vector2(sin(n * 2.4) * 48.0, -rise)
					game.draw_line(from, from - Vector2(0, 26), Color(tint, 1.0 - rise / 150.0), 4.0)
		elif kit == "ninja":
			_shadow(game, i, t)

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
		game._banner(names[0], 200, 60, Color(game.TINTS[0], k))
		game._banner("VS", 262, 30, Color(Color("ffd23f"), smoothstep(20.0, 35.0, float(t))))
		game._banner(names[1], 330, 60, Color(game.TINTS[1], k))
	else:
		# Cinema bars while they make their entrance.
		game.draw_rect(Rect2(0, 0, 900, 50), Color.BLACK)
		game.draw_rect(Rect2(0, 470, 900, 50), Color.BLACK)
	if not game.mobile:
		game._text("Enter: skip", 0, 505, 13, Color(1, 1, 1, 0.6), 900)

static func _sound(game, cue: String) -> void:
	if game.sfx.is_inside_tree():   # the tests run without speakers
		game.sfx._play(cue)
