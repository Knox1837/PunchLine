extends Button
## One fighter on the select screen: a badge of its own, its name, and marks for
## whoever has picked it.

const Roster := preload("res://scripts/sim/roster.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

const Registry := preload("res://scripts/fighters/registry.gd")
const BADGES := {
	"brawler": preload("res://scripts/fighters/brawler/badge.gd"),
	"ninja": preload("res://scripts/fighters/ninja/badge.gd"),
	"volt": preload("res://scripts/fighters/volt/badge.gd"),
	"kicker": preload("res://scripts/fighters/kicker/badge.gd"),
	"cinder": preload("res://scripts/fighters/cinder/badge.gd"),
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
	var color: Color = Registry.KITS[id].CARD.color
	var w := size.x
	var h := size.y
	var face := PackedVector2Array([Vector2(8, 0), Vector2(w, 0), Vector2(w - 8, h), Vector2(0, h)])
	var chosen: bool = picked[0] or picked[1]
	draw_colored_polygon(face, Color(0.09, 0.03, 0.06, 0.95))
	draw_colored_polygon(PackedVector2Array([Vector2(8, 0), Vector2(w, 0), Vector2(w - 5, h * 0.62), Vector2(3, h * 0.78)]), Color(color, 0.5 if is_hovered() or chosen else 0.22))
	BADGES[id].draw(self, Vector2(w * 0.5, h * 0.4), color.lightened(0.35))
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
