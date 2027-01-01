extends Button
## One fighter on the select screen: a badge of its own, its name, and marks for
## whoever has picked it.

const Roster := preload("res://scripts/sim/roster.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

const COLORS := {
	"brawler": Color("ff9a3c"), "ninja": Color("a970ff"), "volt": Color("5fe3ff"),
	"kicker": Color("6ee06e"), "cinder": Color("ff4326"),
}

var id := "brawler"
var picked: Array = [false, false]   # by Blue, by Red
var tints: Array = []

func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)
	for state in ["normal", "hover", "pressed"]:
		add_theme_stylebox_override(state, StyleBoxEmpty.new())

func _draw() -> void:
	var color: Color = COLORS[id]
	var w := size.x
	var h := size.y
	var face := PackedVector2Array([Vector2(8, 0), Vector2(w, 0), Vector2(w - 8, h), Vector2(0, h)])
	var chosen: bool = picked[0] or picked[1]
	draw_colored_polygon(face, Color(0.09, 0.03, 0.06, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(w, 0), Vector2(w - 5, h * 0.62), Vector2(3, h * 0.78)]), Color(color, 0.5 if is_hovered() or chosen else 0.22))
	_badge(Vector2(w * 0.5, h * 0.4), color.lightened(0.35))
	var edge := face.duplicate()
	edge.append(face[0])
	draw_polyline(edge, Style.GOLD if chosen else (Style.BONE if is_hovered() else Style.BLOOD), 3.0 if chosen else 2.0, true)
	var font := Style.font()
	draw_string_outline(font, Vector2(0, h - 8), Roster.get_kit(id).name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 15, 5, Color(0, 0, 0, 0.9))
	draw_string(font, Vector2(0, h - 8), Roster.get_kit(id).name.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Style.BONE)
	for i in 2:
		if picked[i]:
			var at := Vector2(14.0 if i == 0 else w - 14.0, 12.0)
			draw_circle(at, 10.0, tints[i])
			draw_string(font, at + Vector2(-10, 5), ["1P", "2P"][i], HORIZONTAL_ALIGNMENT_CENTER, 20, 11, Color("10060a"))

func _badge(c: Vector2, color: Color) -> void:
	match id:
		"brawler":   # a clenched fist
			for n in 4:
				draw_circle(c + Vector2(-15 + n * 10, -8), 6.0, color)
			draw_rect(Rect2(c + Vector2(-20, -8), Vector2(40, 20)), color)
			draw_line(c + Vector2(-18, 8), c + Vector2(8, 2), Color(0.1, 0.03, 0.06), 5.0)
		"ninja":     # a throwing star
			var points := PackedVector2Array()
			for n in 8:
				points.append(c + Vector2.from_angle(n * TAU / 8.0 - 0.4) * (27.0 if n % 2 == 0 else 8.0))
			draw_colored_polygon(points, color)
			draw_circle(c, 5.0, Color(0.1, 0.03, 0.06))
		"volt":      # a bolt
			draw_colored_polygon(PackedVector2Array([c + Vector2(5, -29), c + Vector2(-16, 4), c + Vector2(-1, 4),
				c + Vector2(-7, 29), c + Vector2(17, -8), c + Vector2(2, -8)]), color)
		"kicker":    # a high kick
			draw_circle(c + Vector2(-12, -18), 7.0, color)
			draw_polyline(PackedVector2Array([c + Vector2(-10, -9), c + Vector2(-2, 7), c + Vector2(-10, 27)]), color, 7.0, true)
			draw_line(c + Vector2(-2, 7), c + Vector2(25, -20), color, 7.0, true)
		"cinder":    # a flame
			draw_colored_polygon(PackedVector2Array([c + Vector2(3, -30), c + Vector2(9, -13), c + Vector2(19, -18),
				c + Vector2(20, 9), c + Vector2(9, 24), c + Vector2(-9, 24), c + Vector2(-20, 9), c + Vector2(-13, -8),
				c + Vector2(-7, 0)]), color)
			draw_circle(c + Vector2(0, 12), 8.0, Color("ffe9a0"))
