extends "res://scripts/fighters/look.gd"

static func ready_line(game, p, x: float, _tint: Color, ready: bool) -> void:
	if ready and p.ki >= 100.0:
		game._text("VOLCANO BEAM READY:  JUMP + KI", x, 74, 13, Color("ff8c1a"), 370)
