extends "res://scripts/fighters/look.gd"
## The Ninja's mask and headband.

const Screen := preload("res://scripts/view/screen.gd")


## The Ninja's mask and headband, its tails streaming behind.
static func headband(game: Screen, head: Vector2, lean: Callable, alpha: float) -> void:
	var cloth := Color(Color("1b1430"), alpha)
	var mask := PackedVector2Array()
	for n in 7:
		var v := Vector2.from_angle(0.1 + n * 0.3) * 11.0
		mask.append(head + lean.call(v.x, v.y))
	game.draw_polyline(mask, cloth, 8.0)
	var knot: Vector2 = head + lean.call(-13, -8)
	game.draw_line(knot, head + lean.call(13, -9), cloth, 5.0)
	for n in 2:
		var sway: float = sin(game.sim.tick * 0.2 + n * 1.3) * 4.0
		game.draw_line(knot, knot + lean.call(-17 - n * 3, -3 + n * 8 + sway), cloth, 3.0)
