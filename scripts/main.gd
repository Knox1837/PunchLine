extends "res://scripts/view/feedback.gd"
## The game itself: menus, input, the tick and the order things are drawn in.

const EclipseCut := preload("res://scripts/view/scenes/eclipse_cut.gd")
const WalkIn := preload("res://scripts/view/scenes/walkin.gd")
const Victory := preload("res://scripts/view/scenes/victory.gd")
const Panels := preload("res://scripts/ui/panels.gd")

func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	var w := get_window()
	w.content_scale_size = Vector2i(900, 520)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if not OS.has_feature("mobile"):
		w.size = Vector2i(1350, 780)
	controls.load_from()
	var additive := CanvasItemMaterial.new()
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	glow.material = additive
	glow.draw.connect(_draw_glow)
	add_child(glow)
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
	# Redraw the layer whenever the stage is redrawn.
	draw.connect(glow.queue_redraw)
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

## Puts the fighters back and clears the screen. The score is kept.
func _new_round() -> void:
	sim.reset()
	if on_title:
		# Stand them further apart, one under each side's plate.
		sim.fighters[0].x = 250.0
		sim.fighters[1].x = 650.0
		cam_x = 450.0
	anims = [Anim.new(), Anim.new()]
	shades = {}
	puffs = []
	logs = []
	streaks = []
	found = [0, 0]
	last_hp = sim.fighters.map(func(f): return f.hp)
	impacts = []
	zaps = []
	volt_seen = [{}, {}]
	ghosts = []
	callouts = []
	sparks = []
	rings = []
	pop = [0.0, 0.0]
	last_move = ["", ""]
	shake = 0.0
	flash = 0.0
	dim = 0.0
	slowmo = 0
	zoom = 1.0
	_camera(true)
	if on_title:
		# Close in, so the two being picked fill their sides.
		cam_zoom = 1.4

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
	if not frozen:
		_animate()
	_effects()
	_volt_effects()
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

func _draw() -> void:
	var jitter := Vector2(randf_range(-1, 1), randf_range(-1, 1)) * shake
	# The camera, then a push in on the point of a finisher.
	var floor_at := Vector2(450, Sim.FLOOR)
	var cam: Vector2 = floor_at - Vector2(cam_x, Sim.FLOOR) * cam_zoom
	var on_screen := cam + zoom_at * cam_zoom
	view_scale = cam_zoom * zoom
	view_offset = cam * zoom + on_screen * (1.0 - zoom) + jitter
	# The sky and scenery are drawn to the screen, sliding by their depth.
	draw_set_transform(jitter)
	var st: Dictionary = sim.stage
	for n in 14:
		draw_rect(Rect2(-20, n * 32 - 20, 940, 53), st.sky_top.lerp(st.sky_bottom, n / 13.0))
	_sky(st)
	Scenery.draw(self, st, cam_x, cam_zoom, sim.tick)
	draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	_geyser_warning()
	if training != null:
		_training_floor()
	# The stage darkens while a big power is in play.
	if dim > 0.01:
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.05, dim))
	if sim.fighters.any(func(p): return Volt.gone(p)):
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.08, 0.45))
	for i in 2:
		_trail(anims[i].trail, VoltFX.OUTER if Volt.is_volt(sim.fighters[i]) else (CinderFX.palette(TINTS[i]).mid if sim.fighters[i].kit.get("heat", false) else TINTS[i]))
	for c in sim.clones:
		if shades.has(c.owner):
			_trail(shades[c.owner].trail, SHADOW)
	for g in ghosts:
		_draw_ghost(g)
	for g in logs:
		var d := Vector2.from_angle(g.turn) * 17.0
		var fade: float = minf(1.0, g.life / 12.0)
		draw_line(g.at - d, g.at + d, Color(Color("6b4423"), fade), 13.0)
		draw_circle(g.at + d, 6.0, Color(Color("c79a63"), fade))
	for q in streaks:
		# Thin where the Ninja left, wide where it landed.
		var k: float = q.life / 16.0
		var c := Color(TINTS[q.i], 0.6 * k)
		var up := Vector2(0, 30.0 * k)
		draw_primitive(PackedVector2Array([q.from, q.to - up, q.to + up]), PackedColorArray([Color(c, 0.0), c, c]), PackedVector2Array())
	for c in sim.clones:
		_shade(c)
	_cages(false)
	for i in 2:
		_fighter(i)
	for q in puffs:
		var k: float = q.life / 26.0
		draw_circle(q.at, q.r * (1.7 - k), Color(0.8, 0.78, 0.9, 0.5 * k))
	for m in impacts:
		_draw_impact(m)
	_world_fx()
	for q in sparks:
		var c := Color(0.6, 0.95, 1.0, q.life / 14.0) if q.get("cool", false) else Color(1.0, 0.85, 0.3, q.life / 18.0)
		draw_line(q.at, q.at - q.v * 2.5, c, 3)
	for r in rings:
		var k: float = 1.0 - r.life / 14.0
		draw_arc(r.at, 12.0 + k * 40.0, 0.0, TAU, 32, Color(0.7, 1.0, 1.0, 1.0 - k), 3.0)
	if not on_title and walkin < 0 and Victory.time(self) < 0:
		_prompts()
	for c in callouts:
		var rise: float = (40 - c.life) * 0.6
		_text(c.text, c.at.x - 150.0, c.at.y - rise, 26, Color(c.color, minf(1.0, c.life / 15.0)), 300)
	draw_set_transform(Vector2.ZERO)
	if Clash.in_cutscene(sim):
		_close_ups()
	elif not sim.cine.is_empty():
		if sim.cine.get("kind", "") == "flash":
			_flash_cut()
		elif sim.cine.get("kind", "") == "kunai":
			_kunai_cut()
		elif sim.cine.get("kind", "") == "eclipse":
			EclipseCut.draw(self)
		else:
			_volcano_cut()
	elif not on_title and walkin < 0 and Victory.time(self) < 0:
		_hud()
	if flash > 0.01:
		draw_rect(Rect2(0, 0, 900, 520), Color(1, 1, 1, flash))
	if walkin >= 0:
		WalkIn.draw(self)
	elif not on_title and Victory.time(self) >= 0:
		Victory.draw(self)
