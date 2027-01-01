extends RefCounted
## Kicker's badge on the select screen: a high kick.

static func draw(card: Control, c: Vector2, color: Color) -> void:
	card.draw_circle(c + Vector2(-12, -18), 7.0, color)
	card.draw_polyline(PackedVector2Array([c + Vector2(-10, -9), c + Vector2(-2, 7), c + Vector2(-10, 27)]), color, 7.0, true)
	card.draw_line(c + Vector2(-2, 7), c + Vector2(25, -20), color, 7.0, true)
