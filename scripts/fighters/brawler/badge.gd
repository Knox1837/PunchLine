extends RefCounted
## Brawler's badge on the select screen: a clenched fist.

static func draw(card: Control, c: Vector2, color: Color) -> void:
	for n in 4:
		card.draw_circle(c + Vector2(-15 + n * 10, -8), 6.0, color)
	card.draw_rect(Rect2(c + Vector2(-20, -8), Vector2(40, 20)), color)
	card.draw_line(c + Vector2(-18, 8), c + Vector2(8, 2), Color(0.1, 0.03, 0.06), 5.0)
