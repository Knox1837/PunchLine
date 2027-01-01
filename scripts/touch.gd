extends CanvasLayer
## The phone layout: on-screen fighting controls and a menu in place of the
## keyboard shortcuts. It only produces the same key dictionary the keyboard
## does, so the rules are the same on every device.

const Sim := preload("res://scripts/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")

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
var fingers := {}          # finger: the keys it holds
var pad_fingers := {}      # fingers that started on the pad stay with it
var tapped := {}           # pressed since the last read, so a quick tap is not lost

var pad: Control
var open_button: Button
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

## True while a menu, the intro screen or the online panel is up.
func covered() -> bool:
	return menu.visible or game.paused or game.on_title or game.net.panel_open()

static func solid_panel() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0.07, 0.06, 0.12, 0.96)
	box.set_content_margin_all(10)
	box.set_corner_radius_all(8)
	return box

# --- Fingers ---

func press(finger: int, at: Vector2) -> void:
	if at.distance_to(PAD) <= PAD_REACH:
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
	fingers[finger] = _pad_keys(at - PAD) if pad_fingers.has(finger) else _button_keys(at)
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

static func _button_keys(at: Vector2) -> Array:
	for b in BUTTONS:
		if at.distance_to(b[1]) <= b[2] + SLACK:
			return b[3]
	return []

func _input(event: InputEvent) -> void:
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

# --- Screen ---

func _process(_delta: float) -> void:
	if covered() and pad.visible:
		release_all()
	pad.visible = not covered()
	open_button.visible = not game.net.panel_open() and not game.on_title
	pad.queue_redraw()

func _draw_pad() -> void:
	var held := _held()
	var font := ThemeDB.fallback_font
	pad.draw_circle(PAD, PAD_RADIUS, Color(0, 0, 0, 0.28))
	for arm in [["left", Vector2.LEFT, "<"], ["right", Vector2.RIGHT, ">"], ["jump", Vector2.UP, "JUMP"], ["block", Vector2.DOWN, "BLOCK"]]:
		var at: Vector2 = PAD + arm[1] * 56.0
		pad.draw_circle(at, 28.0, Color(1, 1, 1, 0.55 if held.has(arm[0]) else 0.18))
		pad.draw_string(font, at + Vector2(-30, 5), arm[2], HORIZONTAL_ALIGNMENT_CENTER, 60, 14, Color.WHITE)
	for b in BUTTONS:
		var down: bool = b[3].all(func(key): return held.has(key))
		pad.draw_circle(b[1], b[2], Color(1, 1, 1, 0.55) if down else Color(0, 0, 0, 0.35))
		pad.draw_arc(b[1], b[2], 0.0, TAU, 40, Color(1, 1, 1, 0.7), 2.0)
		pad.draw_string(font, b[1] + Vector2(-40, 5), b[0], HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Color.WHITE)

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
	_button(box, "Combo list", _open_combos)
	_button(box, "Restart", _choose.bind(KEY_R))
	_button(box, "Next stage", _choose.bind(KEY_N))
	mine_button = _button(box, "My fighter", _choose.bind(KEY_1))
	cpu_button = _button(box, "CPU fighter", _choose.bind(KEY_2))
	_button(box, "Play with a friend", _choose.bind(KEY_M))
	title_button = _button(box, "Character select", _to_title)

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

func _open_combos() -> void:
	menu.visible = false
	game.overlay = "combos"

func _to_title() -> void:
	menu.visible = false
	game.show_title()

func _choose(key: int) -> void:
	menu.visible = false
	game.command(key)

func _button(parent: Node, text: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 44)
	b.pressed.connect(action)
	parent.add_child(b)
	return b
