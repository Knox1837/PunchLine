extends CanvasLayer
## A frame-rate readout for finding lag on the device it happens on.
## F3 on a keyboard, or "FPS" in a phone's menu.

const Style := preload("res://scripts/ui/ui_style.gd")

var label: Label
var slowest := 0.0   # the longest frame since the text last changed, in seconds
var since := 0.0

func _ready() -> void:
	layer = 5
	visible = false
	label = Style.label(self, Rect2(250, 468, 400, 20), "", 14, Style.BONE, HORIZONTAL_ALIGNMENT_CENTER)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 4)

func toggle() -> void:
	visible = not visible
	label.text = "measuring..."
	slowest = 0.0
	since = 0.0

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key.pressed and not key.echo and key.physical_keycode == KEY_F3:
		toggle()

func _process(delta: float) -> void:
	if not visible:
		return
	slowest = maxf(slowest, delta)
	since += delta
	if since < 0.5:
		return
	label.text = "%d fps   worst frame %d ms   %d draws" % [Engine.get_frames_per_second(), roundi(slowest * 1000.0), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)]
	slowest = 0.0
	since = 0.0
