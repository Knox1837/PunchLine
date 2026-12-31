extends RefCounted
## The entrance before a match: a black title card, then both fighters come in.
## It poses the real fighters but never steps the sim. _restart() puts them back.

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Roster := preload("res://scripts/sim/roster.gd")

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

## Falls like a meteor, rises from the crater, shadowboxes, then roars.
static func _brawler(game, f, anim, t: int, mark: float) -> void:
	f.x = mark
	f.y = 620.0 * (1.0 - pow(clampf(t / 24.0, 0.0, 1.0), 2.0))
	if t < 24:
		anim.forced = "slammed"
	elif t < 66:
		anim.forced = "crouch"
	elif t < 90:
		anim.forced = "glare"
	elif t >= 150:
		anim.forced = "flex"
	_moves(f, t - 90, ["jab", "cross", "uppercut"])
	if t == 24 or t == 150:
		_slam(game, mark, 28.0 if t == 24 else 18.0)
		_sound(game, "ko")
	if t > 150 and t % 3 == 0:
		game.shake = maxf(game.shake, 4.0)

## A kunai marks the spot, three flickering dashes, a drop from above, one cut.
static func _ninja(game, f, anim, t: int, mark: float, from: float) -> void:
	f.x = from   # out of sight until he chooses otherwise
	f.y = 0.0
	if t >= 22 and t < 76:
		var n := (t - 22) / 18
		var k := (t - 22) % 18
		if k < 11:
			var side := -1.0 if n % 2 == 0 else 1.0
			f.x = mark + side * lerpf(150.0, -150.0, k / 10.0)
			f.y = [20.0, 110.0, 55.0][n]
			anim.forced = "dash"
		if k == 0 or k == 11:
			game._smoke(Vector2(mark + (-150.0 if (n % 2 == 0) == (k == 0) else 150.0), Sim.FLOOR - 90.0))
			_sound(game, "slash")
	elif t >= 98:
		f.x = mark
		f.y = 260.0 * (1.0 - clampf((t - 98) / 16.0, 0.0, 1.0))
		if t < 114:
			anim.forced = "tuck"
		elif t < 128:
			anim.forced = "crouch"
		elif t >= 158:
			anim.forced = "glare"
		_moves(f, t - 128, ["draw_cut"])
		if t == 98:
			game._smoke(Vector2(mark, Sim.FLOOR - 270.0))
		if t == 114:
			_slam(game, mark, 9.0)
			_sound(game, "land")
		if t == 166:
			game.flash = 0.8
			game.shake = 16.0
			_sound(game, "heavy")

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
			if t < 24:
				var y: float = game.sim.fighters[i].y
				for n in 9:
					var top := Vector2(x + (n - 4) * 9.0, Sim.FLOOR - y - 150.0 - (n % 3) * 30.0)
					game.draw_line(top, top - Vector2(0, 150), Color(Color("ff9a3c"), 0.8), 5.0)
				game.draw_circle(Vector2(x, Sim.FLOOR - y - 70.0), 46.0, Color(1.0, 0.55, 0.15, 0.35))
			else:
				for n in 9:   # cracks in the floor
					var way := Vector2.from_angle(n * TAU / 9.0 + 0.3) * Vector2(1.0, 0.25)
					var mid := floor_at + way * 48.0 + Vector2(0, 5 if n % 2 == 0 else -4)
					game.draw_polyline(PackedVector2Array([floor_at, mid, floor_at + way * 92.0]), Color(1.0, 0.6, 0.2, 0.85), 2.5)
			if t >= 150:   # battle aura
				for n in 16:
					var rise := fposmod(t * 7.0 + n * 37.0, 150.0)
					var from := floor_at + Vector2(sin(n * 2.4) * 48.0, -rise)
					game.draw_line(from, from - Vector2(0, 26), Color(tint, 1.0 - rise / 150.0), 4.0)
		elif kit == "ninja":
			if t >= 8 and t < 114:   # the kunai, dropped in to mark the spot
				var tip := floor_at - Vector2(0, maxf(0.0, (18 - t) * 45.0))
				game.draw_line(tip - Vector2(9, 34), tip, Color("dfe8f0"), 5.0)
				game.draw_arc(tip - Vector2(11, 40), 6.0, 0.0, TAU, 12, tint, 3.0)
			for n in 3:   # a slash left hanging behind each dash
				var age := t - (30 + n * 18)
				if age >= 0 and age < 16:
					var mid := Vector2(x, Sim.FLOOR - [90.0, 180.0, 125.0][n])
					var half := Vector2(165.0, [-55.0, 60.0, -15.0][n])
					var fade := 1.0 - age / 16.0
					game.draw_line(mid - half, mid + half, Color(tint, fade * 0.6), 14.0 * fade)
					game.draw_line(mid - half, mid + half, Color(1, 1, 1, fade), 4.0 * fade)
			if t >= 70 and t < 130:   # leaves spiral in, then scatter
				var r := absf(t - 98) * 3.2 + 22.0
				for n in 22:
					var a := n * 0.7 + t * 0.22
					var at := floor_at + Vector2(cos(a) * r * (0.6 + (n % 4) * 0.2), -20.0 - (n * 11 % 150) + sin(a) * 14.0)
					game.draw_line(at, at + Vector2.from_angle(a * 2.0) * 10.0, Color("7fd66b"), 4.0)
			if t >= 166 and t < 180:   # the cut arrives a beat after the blade
				var fade := 1.0 - (t - 166) / 14.0
				var lean := -40.0 if i == 0 else 40.0
				var y := Sim.FLOOR - 80.0
				game.draw_line(Vector2(0, y - lean), Vector2(900, y + lean), Color(tint, fade), 18.0 * fade)
				game.draw_line(Vector2(0, y - lean), Vector2(900, y + lean), Color(1, 1, 1, fade), 5.0 * fade)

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
