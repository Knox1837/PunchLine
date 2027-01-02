extends RefCounted
## Volt's badge on the select screen: a bolt.

static func draw(card: Control, c: Vector2, color: Color) -> void:
	card.draw_colored_polygon(PackedVector2Array([c + Vector2(5, -29), c + Vector2(-16, 4), c + Vector2(-1, 4),
		c + Vector2(-7, 29), c + Vector2(17, -8), c + Vector2(2, -8)]), color)
