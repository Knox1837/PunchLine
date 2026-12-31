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
	game.sfx.update(sim)
	game.queue_redraw()

static func _pose(game, i: int, t: int) -> void:
	var f = game.sim.fighters[i]
	var mark: float = [300.0, 600.0][i]
	var from: float = [-70.0, 970.0][i]
	var k := clampf(t / float(ARRIVE), 0.0, 1.0)
	var at := Vector2(f.x, Sim.FLOOR - 70.0)
	f.vx = 0.0
	match f.kit_id:
		"ninja":
			# A sprint, gone in smoke, then out of smoke on the mark to draw.
			if t < 40:
				f.x = lerpf(from, lerpf(from, mark, 0.6), t / 40.0)
				_walk(f, 0.55)
			elif t < 70:
				if t == 40:
					game._smoke(at)
				f.x = from   # out of sight
			else:
				f.x = mark
				if t == 70:
					game._smoke(Vector2(mark, at.y))
				_moves(f, t - 100, ["draw_cut"])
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
			# The Brawler stomps in and shadowboxes.
			f.x = lerpf(from, mark, k)
			if k < 1.0:
				_walk(f, 0.16)
				if t % 20 == 10:
					game.shake = maxf(game.shake, 6.0)
					_sound(game, "land")
			_moves(f, t - 100, ["jab", "cross", "uppercut"])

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

static func draw(game) -> void:
	var t: int = game.walkin
	# Solid black for the card, then it lifts.
	var dark := 1.0 if t < CARD else 1.0 - (t - CARD) / 25.0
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
