extends CanvasLayer
## The phone layout: on-screen fighting controls and a menu in place of the
## keyboard shortcuts. It only produces the same key dictionary the keyboard
## does, so the rules are the same on every device.

const Sim := preload("res://scripts/sim/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")

const LAYOUT_PATH := "user://touch_controls.cfg"
# The direction pad: up jumps, down blocks.
const PAD := Vector2(108, 405)
const PAD_RADIUS := 88.0
const PAD_REACH := 135.0   # a finger put down this close to the middle works the pad
const PAD_DEAD := 16.0
const SIDEWAYS := 0.38     # share of the push that must be sideways to walk
const UPRIGHT := 0.5       # and up or down to jump or block, a bit more to avoid accidents
# [label, middle, radius, keys it holds]
const BUTTONS := [
	["PUNCH", Vector2(700, 445), 44.0, ["punch"]],
	["KICK", Vector2(805, 425), 44.0, ["kick"]],
	["KI", Vector2(845, 320), 40.0, ["ki"]],
	["THROW", Vector2(735, 345), 36.0, ["punch", "kick"]],
]
const SLACK := 10.0        # how far outside a button still counts

var game: Node2D           # main.gd
var pad_position := PAD
var button_positions: Array[Vector2] = [
	Vector2(700, 445), Vector2(805, 425), Vector2(845, 320), Vector2(735, 345),
]
var fingers := {}          # finger: the keys it holds
var pad_fingers := {}      # fingers that started on the pad stay with it
var tapped := {}           # pressed since the last read, so a quick tap is not lost
var customizing := false
var layout_drags := {}     # finger: -1 for the pad, otherwise a button index
var layout_offsets := {}   # finger: pointer offset from the dragged control's center

var pad: Control
var open_button: Button
var done_button: Button
var menu: PanelContainer
var mine_button: Button
var cpu_button: Button
var title_button: Button

## Phones get this layout. `-- --touch` shows it on a computer for testing.
static func wanted() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios") \
		or "--touch" in OS.get_cmdline_user_args()

func _ready() -> void:
	if not OS.has_feature("mobile"):
		Input.emulate_touch_from_mouse = true
	pad = Control.new()
	pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad.draw.connect(_draw_pad)
	add_child(pad)
	_build_menu()
	_load_layout()

## True while a menu, the intro screen or the online panel is up.
func covered() -> bool:
	return customizing or menu.visible or game.paused or game.on_title or game.net.panel_open()

static func solid_panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.06, 0.12, 0.96)
	box.set_content_margin_all(10)
	box.set_corner_radius_all(8)
	return box

# --- Fingers ---

func press(finger: int, at: Vector2) -> void:
	if at.distance_to(pad_position) <= PAD_REACH:
		pad_fingers[finger] = true
	_hold(finger, at)

func drag(finger: int, at: Vector2) -> void:
	if fingers.has(finger):
		_hold(finger, at)

func release(finger: int) -> void:
	fingers.erase(finger)
	pad_fingers.erase(finger)

func release_all() -> void:
	fingers.clear()
	pad_fingers.clear()
	tapped.clear()

## The keys down now, plus any tapped since the last call.
func read() -> Dictionary:
	var out := Sim.no_input()
	for key in _held():
		out[key] = true
	for key in tapped:
		out[key] = true
	tapped.clear()
	return out

func _held() -> Dictionary:
	var out := {}
	for keys in fingers.values():
		for key in keys:
			out[key] = true
	return out

func _hold(finger: int, at: Vector2) -> void:
	var before := _held()
	fingers[finger] = _pad_keys(at - pad_position) if pad_fingers.has(finger) else _button_keys(at)
	for key in fingers[finger]:
		if not before.has(key):
			tapped[key] = true

static func _pad_keys(push: Vector2) -> Array:
	var keys: Array = []
	if push.length() < PAD_DEAD:
		return keys
	var way := push.normalized()
	if absf(way.x) > SIDEWAYS:
		keys.append("right" if way.x > 0.0 else "left")
	if absf(way.y) > UPRIGHT:
		keys.append("block" if way.y > 0.0 else "jump")
	return keys

func _button_keys(at: Vector2) -> Array:
	for i in BUTTONS.size():
		if at.distance_to(button_positions[i]) <= BUTTONS[i][2] + SLACK:
			return BUTTONS[i][3]
	return []

func _input(event: InputEvent) -> void:
	if customizing:
		_layout_input(event)
		return
	if not pad.visible:
		return
	if event is InputEventScreenTouch:
		if event.pressed:
			press(event.index, event.position)
		else:
			release(event.index)
	elif event is InputEventScreenDrag:
		drag(event.index, event.position)

func _notification(what: int) -> void:
	# A call or a switch of apps never sends the finger lifting.
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_all()
		if customizing:
			_finish_layout_edit()

# --- Screen ---

func _process(_delta: float) -> void:
	if covered() and pad.visible:
		release_all()
	pad.visible = customizing or not covered()
	open_button.visible = not customizing and not game.net.panel_open() and not game.on_title
	done_button.visible = customizing
	pad.queue_redraw()

func _draw_pad() -> void:
	var held := _held()
	var font := ThemeDB.fallback_font
	pad.draw_circle(pad_position, PAD_RADIUS, Color(0, 0, 0, 0.28))
	for arm in [["left", Vector2.LEFT, "<"], ["right", Vector2.RIGHT, ">"], ["jump", Vector2.UP, "JUMP"], ["block", Vector2.DOWN, "BLOCK"]]:
		var at: Vector2 = pad_position + arm[1] * 56.0
		pad.draw_circle(at, 28.0, Color(1, 1, 1, 0.55 if held.has(arm[0]) else 0.18))
		pad.draw_string(font, at + Vector2(-30, 5), arm[2], HORIZONTAL_ALIGNMENT_CENTER, 60, 14, Color.WHITE)
	for i in BUTTONS.size():
		var b: Array = BUTTONS[i]
		var down: bool = b[3].all(func(key): return held.has(key))
		pad.draw_circle(button_positions[i], b[2], Color(1, 1, 1, 0.55) if down else Color(0, 0, 0, 0.35))
		pad.draw_arc(button_positions[i], b[2], 0.0, TAU, 40, Color(1, 1, 1, 0.7), 2.0)
		pad.draw_string(font, button_positions[i] + Vector2(-40, 5), b[0], HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color.WHITE)
	if customizing:
		pad.draw_string(font, Vector2(210, 37), "DRAG THE CONTROLS TO MOVE THEM", HORIZONTAL_ALIGNMENT_CENTER, 480, 18, Color.WHITE)

func _build_menu() -> void:
	open_button = _button(self, "MENU", _toggle_menu)
	open_button.position = Vector2(405, 14)
	open_button.size = Vector2(90, 44)
	menu = PanelContainer.new()
	menu.position = Vector2(300, 66)
	menu.custom_minimum_size = Vector2(300, 0)
	menu.visible = false
	menu.add_theme_stylebox_override("panel", solid_panel())
	add_child(menu)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	menu.add_child(box)
	_button(box, "Resume", _toggle_menu)
	_button(box, "Move buttons", _begin_layout_edit)
	var pair := HBoxContainer.new()
	box.add_child(pair)
	_button(pair, "Combo list", _open_combos).size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_button(pair, "FPS", _toggle_fps).custom_minimum_size.x = 80
	_button(box, "Restart", _choose.bind(KEY_R))
	_button(box, "Next stage", _choose.bind(KEY_N))
	mine_button = _button(box, "My fighter", _choose.bind(KEY_1))
	cpu_button = _button(box, "CPU fighter", _choose.bind(KEY_2))
	_button(box, "Play with a friend", _choose.bind(KEY_M))
	title_button = _button(box, "Character select", _to_title)
	done_button = _button(self, "DONE", _finish_layout_edit)
	done_button.position = Vector2(742, 14)
	done_button.size = Vector2(140, 44)
	done_button.visible = false

func _toggle_menu() -> void:
	if game.training != null:
		game.overlay = "pause"   # the dummy's settings are there
		return
	menu.visible = not menu.visible
	if not menu.visible:
		return
	var online: bool = game.net.online()
	var side: int = game.net.side if online else 0
	mine_button.text = "My fighter: %s" % game.sim.fighters[side].kit.name
	cpu_button.text = "CPU fighter: %s" % game.sim.fighters[1].kit.name
	cpu_button.visible = not online
	title_button.visible = not online

func _toggle_fps() -> void:
	menu.visible = false
	game.fps.toggle()

func _open_combos() -> void:
	menu.visible = false
	game.overlay = "combos"

func _to_title() -> void:
	menu.visible = false
	game.show_title()

func _choose(key: int) -> void:
	menu.visible = false
	game.command(key)

func _begin_layout_edit() -> void:
	menu.visible = false
	release_all()
	customizing = true

func _finish_layout_edit() -> void:
	customizing = false
	layout_drags.clear()
	layout_offsets.clear()
	release_all()
	_save_layout()

func _layout_input(event: InputEvent) -> void:
	if event is InputEventKey:
		get_viewport().set_input_as_handled()
		if event.pressed and not event.echo and event.physical_keycode == KEY_ESCAPE:
			_finish_layout_edit()
	elif event is InputEventScreenTouch:
		if done_button.get_global_rect().has_point(event.position):
			if not event.pressed:
				_stop_layout_drag(event.index)
			return
		get_viewport().set_input_as_handled()
		if event.pressed:
			_start_layout_drag(event.index, event.position)
		else:
			_stop_layout_drag(event.index)
	elif event is InputEventScreenDrag and layout_drags.has(event.index):
		get_viewport().set_input_as_handled()
		_drag_layout_control(event.index, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if done_button.get_global_rect().has_point(event.position):
			if not event.pressed:
				_stop_layout_drag(-1)
			return
		get_viewport().set_input_as_handled()
		if event.pressed:
			_start_layout_drag(-1, event.position)
		else:
			_stop_layout_drag(-1)
	elif event is InputEventMouseMotion and layout_drags.has(-1):
		get_viewport().set_input_as_handled()
		_drag_layout_control(-1, event.position)

func _start_layout_drag(finger: int, at: Vector2) -> void:
	if done_button != null and done_button.get_global_rect().has_point(at):
		return
	for i in BUTTONS.size():
		if at.distance_to(button_positions[i]) <= BUTTONS[i][2] + SLACK:
			layout_drags[finger] = i
			layout_offsets[finger] = at - button_positions[i]
			return
	if at.distance_to(pad_position) <= PAD_REACH:
		layout_drags[finger] = -1
		layout_offsets[finger] = at - pad_position

func _drag_layout_control(finger: int, at: Vector2) -> void:
	var offset: Vector2 = layout_offsets[finger]
	var control: int = layout_drags[finger]
	if control == -1:
		pad_position = _clamp_control(at - offset, PAD_RADIUS)
	else:
		button_positions[control] = _clamp_control(at - offset, BUTTONS[control][2])
	if pad != null:
		pad.queue_redraw()

func _stop_layout_drag(finger: int) -> void:
	layout_drags.erase(finger)
	layout_offsets.erase(finger)

func _clamp_control(at: Vector2, radius: float) -> Vector2:
	return Vector2(clampf(at.x, radius + 6.0, 900.0 - radius - 6.0),
		clampf(at.y, radius + 58.0, 520.0 - radius - 6.0))

func _load_layout(path := LAYOUT_PATH) -> void:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return
	var saved_pad = config.get_value("layout", "pad", PAD)
	if saved_pad is Vector2:
		pad_position = _clamp_control(saved_pad, PAD_RADIUS)
	for i in BUTTONS.size():
		var saved = config.get_value("layout", "button_%d" % i, BUTTONS[i][1])
		if saved is Vector2:
			button_positions[i] = _clamp_control(saved, BUTTONS[i][2])

func _save_layout(path := LAYOUT_PATH) -> void:
	var config := ConfigFile.new()
	config.set_value("layout", "pad", pad_position)
	for i in BUTTONS.size():
		config.set_value("layout", "button_%d" % i, button_positions[i])
	var err := config.save(path)
	if err != OK:
		push_error("Could not save touch controls: %s" % error_string(err))

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
