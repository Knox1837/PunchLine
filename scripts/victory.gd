extends RefCounted
## The winner's celebration. It only poses and paints, so online peers stay in step.

const Sim := preload("res://scripts/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const WalkIn := preload("res://scripts/walkin.gd")

const AT := 210   # ticks after the knockout, once the announcer has had his say

static func time(game) -> int:
	var r = game.rounds
	return r.since_ko - AT if r.champion >= 0 and r.since_ko >= AT else -1

static func step(game) -> void:
	var t := time(game)
	if t < 0:
		return
	game.cam_zoom = 1.0
	game.cam_x = 450.0
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	var head := Vector2(f.x, Sim.FLOOR - 70.0)
	var pose := "stand"
	match f.kit_id:
		"ninja":
			pose = "crouch" if t < 40 else "stand"
			if t == 40:
				game._smoke(head)
				WalkIn._sound(game, "blade")
		"volt":
			pose = "crouch" if t < 25 else "raise_high"
			if t >= 30 and t % 40 == 30:
				game._zap("strike", Vector2(f.x, Sim.FLOOR), Vector2(f.x, Sim.FLOOR), 24)
				game.shake = 12.0
				game.flash = 0.35
				WalkIn._sound(game, "thunder")
		_:
			if t >= 30 and t < 80:
				pose = "brush_out" if t % 14 >= 7 else "brush_in"
			elif t >= 80:
				pose = "flex"
			if t == 80:
				WalkIn._slam(game, f.x, 20.0)
				WalkIn._sound(game, "ko")
	game.anims[i].forced = pose

static func draw(game) -> void:
	var t := time(game)
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	var tint: Color = game.TINTS[i]
	var at := Vector2(f.x, Sim.FLOOR)
	var bar := 60.0 * smoothstep(0.0, 20.0, float(t))
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520 - bar, 900, bar), Color.BLACK)
	match f.kit_id:
		"ninja":   # black feathers drift down
			for n in 40:
				var p := Vector2(fposmod(n * 97.0 + sin(t * 0.03 + n) * 30.0, 900.0), 60.0 + fposmod(n * 53.0 + t * 1.3, 390.0))
				var way := Vector2.from_angle(n + sin(t * 0.05 + n)) * 9.0
				game.draw_line(p - way, p + way, Color(0.02, 0.0, 0.05, 0.9), 5.0)
		"volt":   # a ring of sparks circles him
			for n in 10:
				var a := t * 0.12 + n * TAU / 10.0
				var p := at + Vector2(cos(a) * 62.0, -60.0 + sin(a) * 20.0)
				game.draw_line(p, p + Vector2.from_angle(a * 3.0) * 14.0, Color("bff0ff"), 3.0)
		_:   # gold confetti
			for n in 60:
				var p := Vector2(fposmod(n * 83.0, 900.0), 60.0 + fposmod(n * 41.0 + t * (2.0 + n % 3), 390.0))
				game.draw_line(p, p + Vector2.from_angle(n + t * 0.2) * 9.0, Color("ffd23f") if n % 3 else tint, 4.0)
	if t >= 45:
		var k := smoothstep(45.0, 65.0, float(t))
		var who: String = Roster.get_kit(f.kit_id).name.to_upper()
		game._banner("%s WINS" % who, 140, 60, Color(tint, k))
		game._banner("%d - %d" % [game.rounds.wins[i], game.rounds.wins[1 - i]], 185, 28, Color(Color("ffd23f"), k))
		if not game.mobile:
			game._text("R: rematch    Esc: title", 0, 495, 16, Color(1, 1, 1, k), 900)
