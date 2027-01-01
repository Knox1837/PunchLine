extends RefCounted
## Cinder's badge on the select screen: a flame.

static func draw(card: Control, c: Vector2, color: Color) -> void:
	card.draw_colored_polygon(PackedVector2Array([c + Vector2(3, -30), c + Vector2(9, -13), c + Vector2(19, -18),
		c + Vector2(20, 9), c + Vector2(9, 24), c + Vector2(-9, 24), c + Vector2(-20, 9), c + Vector2(-13, -8),
		c + Vector2(-7, 0)]), color)
	card.draw_circle(c + Vector2(0, 12), 8.0, Color("ffe9a0"))
