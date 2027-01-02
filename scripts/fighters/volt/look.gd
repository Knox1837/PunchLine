extends "res://scripts/fighters/look.gd"

const VoltFX := preload("res://scripts/fighters/volt/fx.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")

static func trail_color(_tint: Color) -> Color:
	return VoltFX.OUTER

static func meter_color(_tint: Color) -> Color:
	return Color("7df9ff")

static func ready_line(game, p, x: float, _tint: Color, ready: bool) -> void:
	if ready and p.ki >= Volt.DROP_COST:
		game._text("THUNDER DROP READY:  AWAY + KI", x, 74, 13, Color("7df9ff"), 370)
	if Volt.overloaded(p):
		game._text("OVERLOAD  %d s" % ceili(p.overload / 60.0), x, 146, 16, Color("7df9ff"), 370)
