extends CanvasLayer
## The intro screen: pick both fighters and the stage. The stage and fighters
## behind it are the real ones, drawn by main.gd, so each choice shows at once.

const Roster := preload("res://scripts/sim/roster.gd")
const Stage := preload("res://scripts/sim/stage.gd")

const INK := Color(0.04, 0.03, 0.08, 0.78)
const GOLD := Color("ffd23f")
const BLURBS := {
	"brawler": "Fists and Ki powers",
	"ninja": "Katana, kunai and double jump",
	"volt": "Fast hits charge lightning",
	"kicker": "All legs, spins under shots",
}

var game: Node2D   # main.gd
var root: Control
var bold := FontVariation.new()
var fighter_names: Array = []
var blurbs: Array = []
var stage_buttons := {}
var opponent: Button
var tip: Label

func _ready() -> void:
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 1.1
	bold.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var title := _label(Rect2(0, 14, 900, 76), 68, GOLD)
	title.text = "PUNCHLINE"
	title.add_theme_font_override("font", bold)
	title.add_theme_color_override("font_outline_color", Color("14102a"))
	title.add_theme_constant_override("outline_size", 14)
	_label(Rect2(0, 92, 900, 22), 16, Color.WHITE).text = "Best of 3 rounds"
	for i in 2:
		_side(i, 130.0 + i * 400.0)
	var fight := _button(Rect2(365, 316, 170, 56), "FIGHT", 30, func(): game.start_fight())
	fight.add_theme_font_override("font", bold)
	_style(fight, GOLD, Color("14102a"), Color.WHITE)
	_button(Rect2(385, 384, 130, 32), "Play online", 14, func(): game.command(KEY_M))
	tip = _label(Rect2(0, 424, 900, 18), 13, Color(1, 1, 1, 0.85))
	for n in Stage.ORDER.size():
		var id: String = Stage.ORDER[n]
		stage_buttons[id] = _button(Rect2(95 + n * 180, 446, 170, 42), Stage.get_stage(id).name, 16, func(): game.choose_stage(id))
	if not game.mobile:
		_label(Rect2(0, 496, 900, 18), 12, Color(1, 1, 1, 0.75)).text = "Blue: A / D     Red: left / right     N: stage     P: CPU or player 2     Enter: fight     M: online"
	refresh()

## One side's plate: who it is, its fighter, and for Red who is playing it.
func _side(i: int, x: float) -> void:
	var plate := Panel.new()
	plate.position = Vector2(x, 132)
	plate.size = Vector2(240, 140)
	plate.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var box := _box(INK)
	box.border_color = game.TINTS[i]
	box.border_width_top = 4
	plate.add_theme_stylebox_override("panel", box)
	root.add_child(plate)
	_label(Rect2(x, 142, 240, 22), 16, game.TINTS[i]).text = ["Blue", "Red"][i]
	_button(Rect2(x + 10, 170, 40, 40), "<", 20, func(): game.cycle_fighter(i, -1))
	_button(Rect2(x + 190, 170, 40, 40), ">", 20, func(): game.cycle_fighter(i, 1))
	var fighter := _label(Rect2(x + 50, 172, 140, 36), 26, Color.WHITE)
	fighter.add_theme_font_override("font", bold)
	fighter_names.append(fighter)
	blurbs.append(_label(Rect2(x, 214, 240, 18), 13, Color(1, 1, 1, 0.75)))
	if i == 0:
		_label(Rect2(x, 240, 240, 20), 13, Color(1, 1, 1, 0.75)).text = "Player 1"
	elif game.mobile:
		_label(Rect2(x, 240, 240, 20), 13, Color(1, 1, 1, 0.75)).text = "CPU"
	else:
		opponent = _button(Rect2(x + 50, 236, 140, 28), "", 14, func(): game.command(KEY_P))

## Shows what is currently chosen.
func refresh() -> void:
	for i in 2:
		var id: String = game.sim.picks[i]
		fighter_names[i].text = Roster.get_kit(id).name
		blurbs[i].text = BLURBS.get(id, "")
	for id in stage_buttons:
		var chosen: bool = id == game.sim.stage_id
		var accent: Color = Stage.get_stage(id).line
		_style(stage_buttons[id], INK.lerp(accent, 0.3) if chosen else INK, Color.WHITE, GOLD if chosen else Color(accent, 0.35))
	tip.text = game.sim.stage.tip
	if opponent != null:
		opponent.text = "CPU" if game.use_ai else "Player 2"

func _process(_delta: float) -> void:
	# The online panel takes the screen over while it is open.
	visible = game.on_title and not game.net.panel_open()

func _label(rect: Rect2, size: int, color: Color) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.6))
	label.add_theme_constant_override("outline_size", 3)
	root.add_child(label)
	label.position = rect.position
	label.size = rect.size
	return label

func _button(rect: Rect2, text: String, size: int, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	# Space and the arrows are game keys: a focused button must not take them.
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", size)
	_style(b, INK, Color.WHITE, Color(1, 1, 1, 0.3))
	b.pressed.connect(action)
	root.add_child(b)
	b.position = rect.position
	b.size = rect.size
	return b

func _style(b: Button, fill: Color, text: Color, edge: Color) -> void:
	for state in ["normal", "hover", "pressed"]:
		var box := _box(fill.lightened(0.12) if state == "hover" else fill)
		box.border_color = edge
		box.set_border_width_all(2)
		b.add_theme_stylebox_override(state, box)
	for name in ["font_color", "font_hover_color", "font_pressed_color"]:
		b.add_theme_color_override(name, text)

static func _box(fill: Color) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = fill
	box.set_corner_radius_all(6)
	return box
