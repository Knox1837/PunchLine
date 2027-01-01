extends RefCounted
## Ninja's badge on the select screen: a throwing star.

static func draw(card: Control, c: Vector2, color: Color) -> void:
	var points := PackedVector2Array()
	for n in 8:
		points.append(c + Vector2.from_angle(n * TAU / 8.0 - 0.4) * (27.0 if n % 2 == 0 else 8.0))
	card.draw_colored_polygon(points, color)
	card.draw_circle(c, 5.0, Color(0.1, 0.03, 0.06))
