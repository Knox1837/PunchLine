extends RefCounted
## The look of the menus: black, crimson and bone, everything leaning forward.

const RED := Color("e0202e")
const BLOOD := Color("7a0f1c")
const NIGHT := Color(0.04, 0.015, 0.025, 0.88)
const BONE := Color("f2ead8")
const GOLD := Color("ffd23f")
const DIM := Color(0.95, 0.92, 0.85, 0.65)
const SKEW := 0.28

static var _font: FontVariation

static func font() -> FontVariation:
	if _font == null:
		_font = FontVariation.new()
		_font.base_font = ThemeDB.fallback_font
		_font.variation_embolden = 1.1
		_font.variation_transform = Transform2D(Vector2(1.0, 0.22), Vector2(0.0, 1.0), Vector2.ZERO)
	return _font

static func box(fill: Color, edge := Color.TRANSPARENT, skew := SKEW) -> StyleBoxFlat:
	var out := StyleBoxFlat.new()
	out.bg_color = fill
	out.skew = Vector2(skew, 0)
	out.border_color = edge
	out.border_width_left = 6
	out.set_content_margin_all(4)
	return out

static func panel(parent: Node, rect: Rect2, fill := NIGHT, edge := RED, skew := 0.08) -> Panel:
	var out := Panel.new()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE
	out.add_theme_stylebox_override("panel", box(fill, edge, skew))
	parent.add_child(out)
	out.position = rect.position
	out.size = rect.size
	return out

static func label(parent: Node, rect: Rect2, text: String, size: int, color: Color, align := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var out := Label.new()
	out.text = text
	out.horizontal_alignment = align
	out.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	out.add_theme_font_override("font", font())
	out.add_theme_font_size_override("font_size", size)
	out.add_theme_color_override("font_color", color)
	out.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	out.add_theme_constant_override("outline_size", maxi(3, size / 5))
	parent.add_child(out)
	out.position = rect.position
	out.size = rect.size
	return out

static func button(parent: Node, rect: Rect2, text: String, size: int, action: Callable) -> Button:
	var out := Button.new()
	out.text = text
	# Space and the arrows are game keys: a focused button must not take them.
	out.focus_mode = Control.FOCUS_NONE
	out.add_theme_font_override("font", font())
	out.add_theme_font_size_override("font_size", size)
	style(out, NIGHT, BONE, BLOOD)
	out.pressed.connect(action)
	parent.add_child(out)
	out.position = rect.position
	out.size = rect.size
	return out

static func style(b: Button, fill: Color, text: Color, edge: Color) -> void:
	b.add_theme_stylebox_override("normal", box(fill, edge))
	b.add_theme_stylebox_override("hover", box(RED, BONE))
	b.add_theme_stylebox_override("pressed", box(BLOOD, BONE))
	b.add_theme_color_override("font_color", text)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", Color.WHITE)
