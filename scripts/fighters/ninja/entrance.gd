extends "res://scripts/fighters/entrance.gd"
## The Ninja's entrance: night, crows and one cut.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Props := preload("res://scripts/view/props.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Data := preload("res://scripts/anim/anim_data.gd")

const WAIT := 165     # the Ninja lets the other fighter finish first
const KICK_WAIT := 220    # longer for the Kicker, whose mirror is still in the air


## Night falls on his side, crows gather, two eyes open, and one cut ends it.
static func pose(game, f, anim, t: int, mark: float, from: float) -> void:
	t -= wait(game.sim.picks)
	f.y = 0.0
	f.x = mark if t >= 96 else from   # nobody there until the crows burst
	anim.forced = "crouch" if t < 124 else "ready"
	if t >= 144:
		anim.forced = ""
	elif t < 96:
		anim.forced = ""
	SceneKit.play_moves(f, t - 144, ["draw_cut"])
	if t == 20 or t == 60:
		SceneKit.sound(game, "substitute")
	if t == 96:
		Props.smoke(game, Vector2(mark, Sim.FLOOR - 50.0))
		SceneKit.sound(game, "warp")
	if t == 134:
		SceneKit.sound(game, "blade")
	if t == 152:
		game.flash = 0.5
		game.shake = 18.0
		SceneKit.sound(game, "slash")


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

## He lets the other fighter finish first, as his fog fills the screen.
static func wait(picks: Array) -> int:
	if picks.count("ninja") != 1:
		return 0
	return KICK_WAIT if "kicker" in picks else WAIT

static func over(game, t: int) -> void:
	var nt: int = t - wait(game.sim.picks)
	var first: int = game.sim.picks.find("ninja")
	if nt >= 0:
		_night(game, 1.0 if first == 0 else -1.0, nt)
		for i in 2:
			if game.sim.picks[i] == "ninja":
				_shadow(game, i, nt)
