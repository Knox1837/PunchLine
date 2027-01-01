extends CanvasLayer
## The screens laid over the game: the pause menu, the key bindings and the
## combo list. game.overlay says which one is up.

const Style := preload("res://scripts/ui_style.gd")
const Controls := preload("res://scripts/controls.gd")
const MoveList := preload("res://scripts/move_list.gd")
const Training := preload("res://scripts/training.gd")
const Roster := preload("res://scripts/sim/roster.gd")

var game: Node2D          # main.gd
var root: Control
var shown := ""           # the screen that is built
var dirty := false
var pick := "brawler"     # whose combo list is open
var waiting: Array = []   # [side, action] while a key press is awaited
var note := ""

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
		dirty = true
	visible = shown != "" and not game.net.panel_open()
	if dirty:
		dirty = false
		_build()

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
	var t = game.training
	if t != null:
		rows.append(["Dummy: " + Training.MODE_NAMES[t.mode], func(): _change(t.next_mode)])
		rows.append(["Full meter: " + ("on" if t.full_meter else "off"), func(): _change(func(): t.full_meter = not t.full_meter)])
		rows.append(["My fighter: " + game.sim.fighters[0].kit.name, func(): _change(_cycle.bind(0))])
		rows.append(["Dummy fighter: " + game.sim.fighters[1].kit.name, func(): _change(_cycle.bind(1))])
	if not online:
		if t == null:
			rows.append(["Restart match", func(): game.command_from_menu(KEY_R)])
		rows.append(["Main menu", func(): game.show_title()])
	for n in rows.size():
		Style.button(root, Rect2(80 - n * 4, 104 + n * 46, 330, 38), rows[n][0], 20, rows[n][1])
	var hint := "The match goes on while this is open." if online else "Esc: resume"
	Style.label(root, Rect2(0, 488, 880, 20), hint, 14, Style.DIM, HORIZONTAL_ALIGNMENT_RIGHT)

func _change(what: Callable) -> void:
	what.call()
	dirty = true

## Changing fighter starts over, but leaves the menu open.
func _cycle(side: int) -> void:
	game.cycle_fighter(side, 1)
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

func _combos() -> void:
	for n in Roster.ORDER.size():
		var id: String = Roster.ORDER[n]
		var tab := Style.button(root, Rect2(60 + n * 196, 92, 180, 34), Roster.get_kit(id).name, 17, func(): _change(func(): pick = id))
		if id == pick:
			Style.style(tab, Style.RED, Color.WHITE, Style.BONE)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root.add_child(scroll)
	scroll.position = Vector2(60, 136)
	scroll.size = Vector2(780, 318)
	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	# A finger or the mouse on a row can drag the list.
	list.mouse_filter = Control.MOUSE_FILTER_PASS
	scroll.add_child(list)
	for section in MoveList.for_kit(pick, game.controls):
		_line(list, section[0].to_upper(), 20, Style.RED, 760)
		for row in section[1]:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 14)
			line.mouse_filter = Control.MOUSE_FILTER_PASS
			list.add_child(line)
			_line(line, row[0], 15, Style.GOLD, 440)
			_line(line, row[1], 15, Style.BONE, 300)
	Style.label(root, Rect2(60, 462, 520, 36), "Scroll for more. Keys shown are Blue's; toward means toward your foe.", 13, Style.DIM, HORIZONTAL_ALIGNMENT_LEFT)
	Style.button(root, Rect2(670, 464, 170, 36), "Back", 17, func(): game.back())

func _line(parent: Node, text: String, size: int, color: Color, width: float) -> void:
	var label := Label.new()
	label.text = text
	label.custom_minimum_size = Vector2(width, 0)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	parent.add_child(label)
