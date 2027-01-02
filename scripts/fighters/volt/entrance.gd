extends "res://scripts/fighters/entrance.gd"
## Volt's entrance: a storm builds and one huge bolt leaves him standing.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const Sim := preload("res://scripts/sim/sim.gd")


## A storm builds, lightning crawls in, and one huge bolt leaves him standing.
static func pose(game, f, anim, t: int, mark: float, from: float) -> void:
	var floor_at := Vector2(mark, Sim.FLOOR)
	f.x = mark if t >= 78 else from
	f.y = 70.0 * sin(clampf((t - 108) / 48.0, 0.0, 1.0) * PI)
	anim.forced = "crouch" if t < 108 else ("raise_high" if t < 156 else "ready")
	if t >= 24 and t < 72 and t % 8 == 0:   # charges race along the floor
		var side := -1.0 if t % 16 == 0 else 1.0
		Lightning.zap(game, "path", floor_at + Vector2(side * (300.0 - t * 3.0), -6), floor_at + Vector2(0, -6), 12)
		SceneKit.sound(game, "zap")
	if t == 78 or t == 156:
		Lightning.zap(game, "strike", floor_at, floor_at, 30)
		Lightning.zap(game, "nova", floor_at, floor_at, 16)
		SceneKit.slam(game, mark, 24.0)
		SceneKit.sound(game, "thunder")
	if t > 108 and t < 156 and t % 6 == 0:
		var hand := floor_at - Vector2(0, f.y + 110.0)
		Lightning.zap(game, "path", hand, hand + Vector2.from_angle(t * 0.7) * 90.0, 8)

## The storm cloud over him, and the ball of lightning gathering in it.
static func side(game, i: int, t: int) -> void:
	var x: float = [300.0, 600.0][i]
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
