extends CanvasLayer
## The screens laid over the game: the pause menu, the key bindings and the
## combo list. game.overlay says which one is up.

const Style := preload("res://scripts/ui/ui_style.gd")
const Controls := preload("res://scripts/game/controls.gd")
const MoveList := preload("res://scripts/ui/move_list.gd")
const Training := preload("res://scripts/game/training.gd")
const Roster := preload("res://scripts/sim/roster.gd")

var game: Node2D          # main.gd
var root: Control
var shown := ""           # the screen that is built
var dirty := false
var pick := "brawler"     # whose combo list is open
var waiting: Array = []   # [side, action] while a key press is awaited
var note := ""
var row: Array = []       # the combo being shown: [input, name, script, setup, wants]
var view: Node2D          # the demonstration, while the combo list is up
var row_buttons: Array = []
var caption: Label
var keys_shown: Label
var step_names: PackedStringArray = []

func _ready() -> void:
	layer = 3
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

func _process(_delta: float) -> void:
	if game.overlay != shown:
		shown = game.overlay
		waiting = []
		note = ""
		pick = game.sim.picks[0]
		row = []
		dirty = true
	visible = shown != "" and not game.net.panel_open()
	if dirty:
		dirty = false
		_build()
	_follow_demo()

## The next key press goes to the action being rebound.
func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if waiting.is_empty() or key == null or not key.pressed or key.echo:
		return
	get_viewport().set_input_as_handled()
	var code := key.physical_keycode
	note = ""
	if code != KEY_ESCAPE:
		if game.controls.rebind(waiting[0], waiting[1], code):
			game.controls.save()
		else:
			note = "That key is a game shortcut. Pick another."
	waiting = []
	dirty = true

func _build() -> void:
	for child in root.get_children():
		root.remove_child(child)
		child.queue_free()
	view = null
	row_buttons = []
	if shown == "":
		return
	var shade := ColorRect.new()
	shade.color = Color(0.05, 0.01, 0.03, 0.82 if shown == "pause" else 0.97)
	shade.size = Vector2(900, 520)
	root.add_child(shade)
	Style.panel(root, Rect2(-40, 24, 430, 56), Style.RED, Style.BONE, 0.5)
	var title: String = {"pause": "TRAINING" if game.training != null else "PAUSED", "controls": "CONTROLS", "combos": "COMBO LIST"}[shown]
	Style.label(root, Rect2(40, 26, 340, 52), title, 34, Style.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	match shown:
		"pause":
			_pause()
		"controls":
			_controls()
		"combos":
			_combos()
	# Buttons need to stand out from the dark shade.
	for child in root.get_children():
		if child is Button and child.get_theme_stylebox("normal").bg_color == Style.NIGHT:
			Style.style(child, Color(0.2, 0.07, 0.11, 0.96), Style.BONE, Style.RED)

func _pause() -> void:
	var online: bool = game.net.online()
	var rows: Array = [["Resume", func(): game.overlay = ""], ["Combo list", func(): game.overlay = "combos"]]
	if not game.mobile:
		rows.append(["Controls", func(): game.overlay = "controls"])
	else:
		rows.append(["FPS counter: " + ("on" if game.fps.visible else "off"), func(): _change(game.fps.toggle)])
	var t = game.training
	if t != null:
		rows.append(["CPU vs CPU: " + ("on" if t.watch else "off"), func(): _change(_toggle_watch)])
		if t.watch:
			rows.append(["Stage: " + game.sim.stage.name, func(): _change(_next_stage)])
		else:
			rows.append(["Dummy: " + Training.MODE_NAMES[t.mode], func(): _change(t.next_mode)])
			rows.append(["Full meter: " + ("on" if t.full_meter else "off"), func(): _change(func(): t.full_meter = not t.full_meter)])
		rows.append([("Blue CPU: " if t.watch else "My fighter: ") + game.sim.fighters[0].kit.name, func(): _change(_cycle.bind(0))])
		rows.append([("Red CPU: " if t.watch else "Dummy fighter: ") + game.sim.fighters[1].kit.name, func(): _change(_cycle.bind(1))])
	if not online:
		if t == null:
			rows.append(["Restart match", func(): game.command_from_menu(KEY_R)])
		rows.append(["Main menu", func(): game.show_title()])
	for n in rows.size():
		Style.button(root, Rect2(80 - n * 4, 100 + n * 43, 330, 36), rows[n][0], 20, rows[n][1])
	var hint := "The match goes on while this is open." if online else "Esc: resume"
	Style.label(root, Rect2(0, 488, 880, 20), hint, 14, Style.DIM, HORIZONTAL_ALIGNMENT_RIGHT)

func _change(what: Callable) -> void:
	what.call()
	dirty = true

## Changing fighter starts over, but leaves the menu open.
func _cycle(side: int) -> void:
	game.cycle_fighter(side, 1)
	if game.training != null and game.training.watch:
		game.training.set_watch(true)   # a new match-up, a new score
	game.overlay = "pause"

func _toggle_watch() -> void:
	game.set_watch(not game.training.watch)
	game.overlay = "pause"

## The stage a CPU fight is on is also the one put back afterwards.
func _next_stage() -> void:
	game.before_training[0] = game.Stage.next_id(game.sim.stage_id)
	game.set_watch(true)
	game.overlay = "pause"

func _controls() -> void:
	for side in 2:
		var x := 90.0 + side * 390.0
		Style.label(root, Rect2(x, 96, 330, 28), ["BLUE  (player 1)", "RED  (player 2)"][side], 20, game.TINTS[side])
		for n in Controls.ACTIONS.size():
			var action: String = Controls.ACTIONS[n]
			var y := 132.0 + n * 42.0
			var asking: bool = waiting == [side, action]
			Style.label(root, Rect2(x, y, 160, 34), Controls.LABELS[action], 18, Style.BONE, HORIZONTAL_ALIGNMENT_LEFT)
			var b := Style.button(root, Rect2(x + 170, y, 160, 34), "PRESS A KEY" if asking else game.controls.key_name(side, action), 18, func():
				waiting = [side, action]
				note = ""
				dirty = true)
			if asking:
				Style.style(b, Style.RED, Color.WHITE, Style.BONE)
	var help: String = note
	if help == "":
		help = "Press the new key, or Esc to cancel." if not waiting.is_empty() else "Click a key to change it. A key already in use swaps places."
	Style.label(root, Rect2(0, 432, 900, 22), help, 15, Style.GOLD)
	Style.button(root, Rect2(270, 464, 170, 36), "Reset keys", 17, func(): _change(func():
		game.controls.reset()
		game.controls.save()
		waiting = []))
	Style.button(root, Rect2(460, 464, 170, 36), "Back", 17, func(): game.back())

## The moves down the left; the one clicked is performed on the right.
func _combos() -> void:
	for n in Roster.ORDER.size():
		var id: String = Roster.ORDER[n]
		var tab := Style.button(root, Rect2(30 + n * 170, 88, 156, 30), Roster.get_kit(id).name, 16, func(): _change(func():
			pick = id
			row = []))
		if id == pick:
			Style.style(tab, Style.RED, Color.WHITE, Style.BONE)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	scroll.position = Vector2(24, 128)
	scroll.size = Vector2(350, 378)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	var first: Array = []
	for section in MoveList.for_kit(pick, game.controls):
		var head := Label.new()
		head.text = section[0].to_upper()
		head.add_theme_font_override("font", Style.font())
		head.add_theme_font_size_override("font_size", 18)
		head.add_theme_color_override("font_color", Style.RED)
		list.add_child(head)
		for entry in section[1]:
			first = entry if first.is_empty() else first
			list.add_child(_row_button(entry))
	# The demonstration, cut off at the edges of its window.
	Style.panel(root, Rect2(386, 126, 494, 308), Color(0.0, 0.0, 0.0, 1.0), Style.RED, 0.0)
	var window := Control.new()
	window.clip_contents = true
	window.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(window)
	window.position = Vector2(392, 130)
	window.size = Vector2(484, 300)
	view = load("res://scripts/ui/demo_view.gd").new()
	view.scale = Vector2.ONE * 0.74
	view.position = Vector2(242 - 450 * 0.74, 272 - 420 * 0.74)
	window.add_child(view)
	caption = Style.label(root, Rect2(390, 438, 486, 24), "", 19, Style.GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	keys_shown = Style.label(root, Rect2(390, 462, 370, 44), "", 13, Style.BONE, HORIZONTAL_ALIGNMENT_LEFT)
	keys_shown.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	Style.button(root, Rect2(770, 470, 106, 34), "Back", 17, func(): game.back())
	_show(first if row.is_empty() else row)

func _row_button(entry: Array) -> Button:
	var b := Button.new()
	b.text = "%s\n%s" % [entry[1], entry[0]]
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.custom_minimum_size = Vector2(326, 46)
	b.focus_mode = Control.FOCUS_NONE
	# A drag that starts on a row still scrolls the list.
	b.mouse_filter = Control.MOUSE_FILTER_PASS
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(func(): _show(entry))
	b.set_meta("entry", entry)
	row_buttons.append(b)
	return b

func _show(entry: Array) -> void:
	row = entry
	for b in row_buttons:
		var chosen: bool = b.get_meta("entry") == entry
		Style.style(b, Style.BLOOD if chosen else Color(0.2, 0.07, 0.11, 0.96), Style.BONE, Style.GOLD if chosen else Style.BLOOD)
		for state in ["normal", "hover", "pressed"]:
			var box: StyleBoxFlat = b.get_theme_stylebox(state)
			box.skew = Vector2.ZERO
			box.content_margin_left = 14.0
	caption.text = entry[1]
	view.play(pick, entry[2], entry[3])
	step_names = _spell(entry[2])

## The demo's script in the player's own keys, one entry per word of it.
func _spell(steps: String) -> PackedStringArray:
	var out := PackedStringArray()
	for word in steps.split(" ", false):
		if word.begins_with("wait"):
			out.append("")
			continue
		if word in ["dash", "backdash"]:
			out.append("tap %s twice" % ("toward" if word == "dash" else "away"))
			continue
		var held := "*" in word
		var bare: String = word.get_slice("*", 0).get_slice("@", 0).trim_suffix("!").trim_suffix("?")
		var parts: Array = Array(bare.split("+")).map(func(k):
			return game.controls.key_name(0, k) if k in Controls.ACTIONS else k)
		out.append(("hold " if held else "") + " + ".join(parts))
	return out

## Lights up the key the demonstration has just pressed.
func _follow_demo() -> void:
	if view == null or not is_instance_valid(view) or view.demo.sim == null:
		return
	var shown := PackedStringArray()
	for n in step_names.size():
		if step_names[n] != "":
			shown.append("[ %s ]" % step_names[n] if n == view.demo.at else step_names[n])
	keys_shown.text = "Keys:  " + "   ".join(shown)
