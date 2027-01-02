extends "res://scripts/view/stage_view.gd"
## The game itself: menus, input, the tick and the order things are drawn in.

const WalkIn := preload("res://scripts/view/scenes/walkin.gd")
const Victory := preload("res://scripts/view/scenes/victory.gd")
const Panels := preload("res://scripts/ui/panels.gd")
const Fps := preload("res://scripts/ui/fps.gd")

var fps: Fps

func _init() -> void:
	voice = Voice.new()
	sfx = Sfx.new()
	net = Net.new()

func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	var w := get_window()
	w.content_scale_size = Vector2i(900, 520)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if not OS.has_feature("mobile"):
		w.size = Vector2i(1350, 780)
	controls.load_from()
	_add_glow_layer()
	add_child(voice)
	add_child(sfx)
	announcer = Announcer.new()
	add_child(announcer)
	net.name = "Net"   # the same path on both computers, for RPCs
	net.game = self
	if mobile:
		use_ai = true
		# Added before Net so the online panel draws over it.
		touch = Touch.new()
		touch.game = self
		add_child(touch)
	# Added before Net, like the touch layer, so the online panel draws over it.
	menu = Menu.new()
	menu.game = self
	add_child(menu)
	add_child(net)
	var panels := Panels.new()
	panels.game = self
	add_child(panels)
	fps = Fps.new()
	add_child(fps)
	show_title()

## A tap or click skips the entrance.
func _unhandled_input(event: InputEvent) -> void:
	if walkin > 10 and not paused and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		_restart()

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	command(key.physical_keycode)

## A keyboard shortcut, or the menu button that stands for it on a phone.
func command(code: int) -> void:
	if paused:
		if code == KEY_ESCAPE:
			back()
		return
	if net.handle_key(code):
		return
	if on_title:
		_title_key(code)
	elif walkin >= 0 and code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_restart()   # skip the entrance
	elif code == KEY_ESCAPE:
		overlay = "pause"
	elif code == KEY_R:
		_restart()
	elif code == KEY_N:
		choose_stage(Stage.next_id(sim.stage_id))
	elif code == KEY_P:
		use_ai = not use_ai
	elif code in [KEY_1, KEY_2]:
		var i := 0 if code == KEY_1 else 1
		cycle_fighter(i, 1)

## Out of the screen on top: back to the pause menu, or to what is behind it.
func back() -> void:
	overlay = "pause" if overlay != "pause" and not on_title else ""

## A shortcut chosen from the pause menu.
func command_from_menu(code: int) -> void:
	overlay = ""
	command(code)

# --- The intro screen ---

func show_title() -> void:
	if net.online():
		return   # leave an online game from its own panel
	_leave_training()
	on_title = true
	_restart()

func start_fight() -> void:
	_leave_training()
	on_title = false
	_restart()
	walkin = 0

func start_training() -> void:
	if net.online():
		return
	if training == null:
		before_training = [sim.stage_id, use_ai]
	training = Training.new()
	sim.stage_id = "arena"
	on_title = false
	use_ai = false
	_restart()

## The training arena with both fighters played by the CPU.
func start_watch() -> void:
	start_training()
	if training != null:
		set_watch(true)

## CPU fights are watched on the chosen stage; practice is on the plain arena.
func set_watch(on: bool) -> void:
	training.set_watch(on)
	sim.stage_id = before_training[0] if on else "arena"
	_restart()

## Puts back the stage and opponent chosen before training.
func _leave_training() -> void:
	if training == null:
		return
	training = null
	sim.stage_id = before_training[0]
	use_ai = before_training[1]

func choose_stage(id: String) -> void:
	sim.stage_id = id
	_restart()

func cycle_fighter(i: int, way: int) -> void:
	var order: Array = Roster.ORDER
	sim.picks[i] = order[posmod(order.find(sim.picks[i]) + way, order.size())]
	_restart()

func _title_key(code: int) -> void:
	var blue: Dictionary = controls.keys[0]
	var red: Dictionary = controls.keys[1]
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		start_fight()
	elif code == KEY_N:
		choose_stage(Stage.next_id(sim.stage_id))
	elif code == KEY_P:
		use_ai = mobile or not use_ai
		_refresh_menu()
	elif code in [blue.left, blue.right, KEY_1]:
		cycle_fighter(0, -1 if code == blue.left else 1)
	elif code in [red.left, red.right, KEY_2]:
		cycle_fighter(1, -1 if code == red.left else 1)

func _refresh_menu() -> void:
	if menu != null:
		menu.refresh()

## A new match: the score goes back to nothing.
func _restart() -> void:
	overlay = ""
	walkin = -1
	for a in anims:
		a.forced = ""
	rounds = Rounds.new()
	if announcer != null:
		announcer.stop()
	_new_round()
	_refresh_menu()

## A fresh match with nothing left over from the last one, so two computers
## start from exactly the same state.
func start_match(stage_id: String, picks: Array) -> void:
	_leave_training()
	sim = Sim.new(stage_id, picks)
	on_title = false
	use_ai = mobile and not net.online()   # a phone has no second player
	_restart()

func _physics_process(_delta: float) -> void:
	if on_title:
		# Only the poses and the scenery move; no rules run.
		sim.tick += 1
		for i in 2:
			anims[i].update(sim.fighters[i], sim)
		queue_redraw()
		return
	if paused and not net.online():
		return
	if walkin >= 0:
		WalkIn.step(self)
		return
	# The knockout plays out at a third of the speed.
	if slowmo > 0:
		slowmo -= 1
		if slowmo % 3 != 0:
			queue_redraw()
			return
	if net.online():
		net.step()
	elif touch == null or not touch.covered():   # a phone pauses behind its menus
		tick()
	queue_redraw()

## One tick of the game: read input, step the rules. Online play passes in
## both players' inputs.
func tick(inputs: Array = []) -> void:
	var frozen := sim.freeze > 0
	if training != null and training.watch:
		if inputs.is_empty():
			inputs = training.watch_inputs(sim)
	elif training != null:
		if inputs.is_empty():
			inputs = [_input_for(0), training.dummy_input(sim)]
	elif rounds.locked():
		inputs = [Sim.no_input(), Sim.no_input()]
	sim.step(inputs if not inputs.is_empty() else [_input_for(0), _input_for(1)])
	_react(frozen)
	voice.update(sim.fighters)
	sfx.update(sim)
	if training != null:
		if not training.watch:
			training.after(sim)   # no rounds to win here
		elif training.referee(sim):
			_new_round()
		return
	var over := rounds.step(sim)
	Victory.step(self)
	if announcer != null:
		announcer.update(rounds)
	if over:
		_new_round()

func _input_for(i: int) -> Dictionary:
	if i == 1 and use_ai:
		return bot.read(sim.fighters[1], sim.fighters[0], sim)
	if net.panel_open():
		return Sim.no_input()   # typing an invite code is not fighting
	return read_keys(i)

func read_keys(i: int) -> Dictionary:
	var out := Sim.no_input()
	if paused:
		return out   # a menu is taking the keys
	for action in out:
		out[action] = Input.is_physical_key_pressed(controls.keys[i][action])
	if i == 0 and touch != null:
		var touched := touch.read()
		for action in out:
			out[action] = out[action] or touched[action]
	return out

func _draw_prompts() -> void:
	if not on_title and walkin < 0 and Victory.time(self) < 0:
		Hud.prompts(self)

func _draw_hud() -> void:
	if not on_title and walkin < 0 and Victory.time(self) < 0:
		Hud.hud(self)

func _draw_over() -> void:
	if walkin >= 0:
		WalkIn.draw(self)
	elif not on_title and Victory.time(self) >= 0:
		Victory.draw(self)
