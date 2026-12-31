extends Node2D

const Sim := preload("res://scripts/sim.gd")
const Scenery := preload("res://scripts/scenery.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Clash := preload("res://scripts/sim/clash.gd")
const Powers := preload("res://scripts/sim/powers.gd")
const AI := preload("res://scripts/ai.gd")
const Anim := preload("res://scripts/anim.gd")
const FX := preload("res://scripts/fx.gd")
const Voice := preload("res://scripts/voice.gd")
const Sfx := preload("res://scripts/sfx.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Hazards := preload("res://scripts/sim/hazards.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Ninja := preload("res://scripts/sim/ninja.gd")
const Volt := preload("res://scripts/sim/volt.gd")
const VoltFX := preload("res://scripts/volt_fx.gd")
const Net := preload("res://scripts/net.gd")
const Touch := preload("res://scripts/touch.gd")
const Rounds := preload("res://scripts/sim/rounds.gd")
const Menu := preload("res://scripts/menu.gd")
const WalkIn := preload("res://scripts/walkin.gd")
const Announcer := preload("res://scripts/announcer.gd")

const KEYS := [
	{"left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "block": KEY_S, "punch": KEY_F, "kick": KEY_G, "ki": KEY_H},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "jump": KEY_UP, "block": KEY_DOWN, "punch": KEY_K, "kick": KEY_L, "ki": KEY_SEMICOLON},
]
const COLORS := [Color("1d5fd1"), Color("d1321d")]
const TINTS := [Color("4cc9ff"), Color("ff5d73")]
const SHADOW := Color("b06cff")   # the Ninja's gauge, and its clone
const POWER_NAMES := {"kame_fire": "KAMEHAMEHA!", "laser": "LASER EYES!", "volcano": "VOLCANO BEAM!", "bomb_throw": "SPIRIT BOMB!"}
# item kind: [callout when it is picked up, its color]
const PICKUPS := {"senzu": ["+25 HP", Color("7dff7d")], "orb": ["+40 KI", Color("ffd23f")], "kunai": ["KUNAI!", Color("dfe8f5")]}
const STEEL := Color("c9d3e0")
const KI_KEYS := ["H", ";"]   # what each side's Ki key (see KEYS) is called on screen

var sim := Sim.new()
var rounds := Rounds.new()
var on_title := false   # the intro screen is up
var walkin := -1   # ticks into the entrance, -1 when there is none
var menu: Menu
var announcer: Announcer
var bot := AI.new()
var use_ai := false
var anims: Array = [Anim.new(), Anim.new()]
var shades := {}         # owner: the Anim of that player's shadow clone
var puffs: Array = []    # smoke
var logs: Array = []     # what a Substitution leaves behind
var streaks: Array = []  # and the path it took
var found: Array = [0, 0]   # ticks left on the arrow over a Ninja that has just reappeared
var sparks: Array = []
var rings: Array = []
var impacts: Array = []
var ghosts: Array = []
var callouts: Array = []
var pop: Array = [0.0, 0.0]
var zoom := 1.0
var zoom_at := Vector2.ZERO
var slowmo := 0
var dim := 0.0
var last_move: Array = ["", ""]
var glow := Node2D.new()
var voice := Voice.new()
var sfx := Sfx.new()
var net := Net.new()
var mobile: bool = Touch.wanted()
var touch: Touch    # only on phones
var view_offset := Vector2.ZERO
var view_scale := 1.0
var cam_x := 450.0   # stage x in the middle of the screen
var cam_zoom := 1.0  # pulls back as the fighters separate
var last_hp: Array = [100, 100]
var shake := 0.0
var zaps: Array = []   # short-lived lightning: {kind, at, to, life, max}
var volt_seen: Array = [{}, {}]   # last tick's x, move and time, and the foe's health
var flash := 0.0

func _ready() -> void:
	Engine.physics_ticks_per_second = 60
	var w := get_window()
	w.content_scale_size = Vector2i(900, 520)
	w.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	if not OS.has_feature("mobile"):
		w.size = Vector2i(1350, 780)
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
	# Redraw the layer whenever the stage is redrawn.
	draw.connect(glow.queue_redraw)
	show_title()

## A tap or click skips the entrance.
func _unhandled_input(event: InputEvent) -> void:
	if walkin > 10 and (event is InputEventScreenTouch or event is InputEventMouseButton) and event.pressed:
		_restart()

func _unhandled_key_input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if not key.pressed or key.echo:
		return
	command(key.physical_keycode)

## A keyboard shortcut, or the menu button that stands for it on a phone.
func command(code: int) -> void:
	if net.handle_key(code):
		return
	if on_title:
		_title_key(code)
	elif walkin >= 0 and code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_restart()   # skip the entrance
	elif code == KEY_ESCAPE:
		show_title()
	elif code == KEY_R:
		_restart()
	elif code == KEY_N:
		choose_stage(Stage.next_id(sim.stage_id))
	elif code == KEY_P:
		use_ai = not use_ai
	elif code in [KEY_1, KEY_2]:
		var i := 0 if code == KEY_1 else 1
		cycle_fighter(i, 1)

# --- The intro screen ---

func show_title() -> void:
	if net.online():
		return   # leave an online game from its own panel
	on_title = true
	_restart()

func start_fight() -> void:
	on_title = false
	_restart()
	walkin = 0

func choose_stage(id: String) -> void:
	sim.stage_id = id
	_restart()

func cycle_fighter(i: int, way: int) -> void:
	var order: Array = Roster.ORDER
	sim.picks[i] = order[posmod(order.find(sim.picks[i]) + way, order.size())]
	_restart()

func _title_key(code: int) -> void:
	if code in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		start_fight()
	elif code == KEY_N:
		choose_stage(Stage.next_id(sim.stage_id))
	elif code == KEY_P:
		use_ai = mobile or not use_ai
		_refresh_menu()
	elif code in [KEY_A, KEY_D, KEY_1]:
		cycle_fighter(0, -1 if code == KEY_A else 1)
	elif code in [KEY_LEFT, KEY_RIGHT, KEY_2]:
		cycle_fighter(1, -1 if code == KEY_LEFT else 1)

func _refresh_menu() -> void:
	if menu != null:
		menu.refresh()

## A new match: the score goes back to nothing.
func _restart() -> void:
	walkin = -1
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

## A fresh match with nothing left over from the last one, so two computers
## start from exactly the same state.
func start_match(stage_id: String, picks: Array) -> void:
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
	if rounds.locked():
		inputs = [Sim.no_input(), Sim.no_input()]
	sim.step(inputs if not inputs.is_empty() else [_input_for(0), _input_for(1)])
	if not frozen:
		_animate()
	_effects()
	_volt_effects()
	voice.update(sim.fighters)
	sfx.update(sim)
	var over := rounds.step(sim)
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
	for action in out:
		out[action] = Input.is_physical_key_pressed(KEYS[i][action])
	if i == 0 and touch != null:
		var touched := touch.read()
		for action in out:
			out[action] = out[action] or touched[action]
	return out

func _animate() -> void:
	for ev in sim.events:
		if ev.type == "land":
			anims[ev.i].on_land(ev.hard)
		elif ev.type == "burst":
			anims[ev.i].on_burst()
		elif ev.type == "recover" or (ev.type == "jump" and ev.get("air", false)):
			anims[ev.i].on_air_jump()
		elif ev.type == "hit":
			if ev.get("parried", false):
				# A parried clone is gone; its owner never swung.
				if not ev.get("clone", false):
					anims[ev.i].on_parried()
				anims[1 - ev.i].on_parry()
			else:
				anims[1 - ev.i].on_hit(ev.move)
	for ev in sim.events:
		if ev.type == "item_pickup":
			var words: String = PICKUPS[ev.kind][0]
			if ev.kind == "orb" and not sim.fighters[ev.i].kit.ki:
				words = "+40 SHADOW"
			_callout(words, Vector2(ev.x, Sim.FLOOR - 120.0), PICKUPS[ev.kind][1])
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 5.0)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - 20.0), "v": v, "life": 18, "cool": ev.kind != "senzu"})
	for i in 2:
		anims[i].update(sim.fighters[i], sim)
	# Each shadow clone has a pose of its own.
	for i in shades.keys():
		if sim.clone_of(i) == null:
			shades.erase(i)
	for c in sim.clones:
		if not shades.has(c.owner):
			shades[c.owner] = Anim.new()
		shades[c.owner].update(c.body, sim)
	_leave_ghosts()
	for ev in sim.events:
		if ev.type == "hit" and not ev.get("parried", false):
			_impact(ev)

## Flash where the striking limb, or blade, meets the foe.
func _impact(ev: Dictionary) -> void:
	var p = sim.fighters[ev.i]
	var foe = sim.fighters[1 - ev.i]
	var anim = anims[ev.i]
	if ev.get("clone", false):
		# The clone struck, not its owner.
		var c = sim.clone_of(ev.i)
		p = c.body if c != null and shades.has(ev.i) else null
		anim = shades.get(ev.i)
	# A trade has already ended the attacker's move, so its limb is no longer out.
	var at := Vector2(ev.x, Sim.FLOOR - ev.y)
	if p != null and p.state == "attack":
		at = anim.strike_point(p)
	# Keep the flash on the foe's body, between shins and chin.
	at.x = clampf(at.x, foe.x - 16.0, foe.x + 16.0)
	at.y = clampf(at.y, Sim.FLOOR - foe.y - 96.0, Sim.FLOOR - foe.y - 10.0)
	# Flashes grow with the length of the combo.
	var size: float = (1.6 if ev.heavy else 1.0) + 0.12 * (mini(ev.combo, 7) - 1)
	var m := {"at": at, "dir": ev.dir, "life": 9, "blocked": ev.blocked, "size": size}
	if Anim.BLADES.has(ev.move):
		# A cut leaves a streak, not a burst: the way the blade was travelling,
		# leaning on through the foe.
		var cut := Vector2(ev.dir, 0.5).normalized()
		if p != null and p.state == "attack" and p.move == ev.move:
			cut = (anim.cut_dir(p) + Vector2(ev.dir * 0.6, 0.0)).normalized()
		m["cut"] = cut
		for n in 6:
			# Sparks fly on along the cut, or back off a guard.
			var v := cut.rotated(randf_range(-0.3, 0.3)) * randf_range(5.0, 13.0)
			if ev.blocked:
				v = Vector2(-ev.dir * randf_range(2.0, 7.0), randf_range(-6.0, 2.0))
			sparks.append({"at": at, "v": v, "life": 12, "cool": ev.blocked})
	impacts.append(m)
	if ev.blocked:
		return
	pop[ev.i] = 1.0
	var title: String = Moves.MOVES[ev.move].name
	if title != "":
		_callout(title, Vector2(foe.x, Sim.FLOOR - foe.y - 150.0))
		rings.append({"at": at, "life": 14})
		zoom = 1.07
		zoom_at = at

## Name, shake and dimming for the big Ki powers.
func _power_drama() -> void:
	var wanted := 0.0
	for i in 2:
		var p = sim.fighters[i]
		if p.move != last_move[i]:
			if POWER_NAMES.has(p.move):
				var color: Color = [Color("8fe0ff"), Color("ff9aa8")][i]
				_callout(POWER_NAMES[p.move], Vector2(_in_view(p.x), Sim.FLOOR - 275.0), color)
			last_move[i] = p.move
		if p.move in ["kame_charge", "bomb_charge"]:
			wanted = maxf(wanted, 0.2 + 0.3 * p.charge)
		elif p.move == "laser":
			wanted = maxf(wanted, 0.3)
			shake = maxf(shake, 2.0)
		elif p.move == "volcano":
			wanted = 0.65
			if p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				shake = maxf(shake, 14.0)
		elif p.move == "kame_fire":
			wanted = 0.5
			shake = maxf(shake, 3.0 + 4.0 * p.charge)
	if not sim.boom.is_empty() and sim.boom.ttl > 16:
		shake = 18.0
	dim = lerpf(dim, wanted, 0.15)

func _clash_drama() -> void:
	flash *= 0.86
	for ev in sim.events:
		if ev.type == "clash_meet":
			_callout("BEAM CLASH!", Vector2(cam_x, 170), Color.WHITE)
			flash = 0.7
		elif ev.type == "clash_end":
			flash = 0.9
	if sim.clash.is_empty():
		return
	if sim.clash.t == Clash.CUT_OUT:
		flash = 0.7
	if sim.clash.t >= Clash.MEET:
		# Push in on the struggle, harder as it breaks.
		shake = maxf(shake, 9.0 if sim.clash.t > Clash.PUSH else 6.0)
		zoom = lerpf(zoom, 1.12, 0.3)
		zoom_at = Vector2(Clash.point(sim), Sim.FLOOR - 68)

## Follows the middle of the fight, wide enough to hold both fighters.
func _camera(snap := false) -> void:
	var a: float = sim.fighters[0].x
	var b: float = sim.fighters[1].x
	var want := clampf(900.0 / (absf(b - a) + 300.0), 0.6, 1.0)
	cam_zoom = want if snap else lerpf(cam_zoom, want, 0.08)
	var half := 450.0 / cam_zoom
	var mid := clampf((a + b) * 0.5, Sim.LEFT + half, Sim.WIDTH - half)
	cam_x = mid if snap else lerpf(cam_x, mid, 0.15)

## Keeps a callout on screen.
func _in_view(x: float) -> float:
	var half := 450.0 / cam_zoom - 150.0
	return clampf(x, cam_x - half, cam_x + half)

func _effects() -> void:
	_camera()
	shake *= 0.85
	for ev in sim.events:
		if ev.type == "volcano_fire":
			flash = 0.9
		elif ev.type == "mark_impact":
			flash = 0.8
		elif ev.type == "mark_strike":
			flash = 1.0
	_power_drama()
	_clash_drama()
	for i in 2:
		var p = sim.fighters[i]
		var lost: int = last_hp[i] - p.hp
		if lost > 0:
			shake = minf(18.0, 3.0 + lost * 0.8)
			for n in 8 + lost:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
				sparks.append({"at": Vector2(p.x, Sim.FLOOR - p.y - 75), "v": v, "life": 18})
		last_hp[i] = p.hp
		# Ice sprays from the feet of anyone sliding rather than walking.
		if p.grip < 1.0 and p.y <= 0.0 and absf(p.vx) > 2.0 and (p.skid or p.state != "normal") and sim.tick % 2 == 0:
			var way := signf(p.vx)
			var v := Vector2(way * randf_range(1.0, 4.0), randf_range(-3.0, -0.5))
			sparks.append({"at": Vector2(p.x + way * 14.0, Sim.FLOOR - 2.0), "v": v, "life": 10, "cool": true})
	for ev in sim.events:
		if ev.type == "hit" and ev.move == "air_rasengan" and not ev.blocked:
			# Coming down from above, it shakes the floor.
			shake = 22.0
			var floor_at := Vector2(sim.fighters[1 - ev.i].x, Sim.FLOOR - 6.0)
			rings.append({"at": floor_at, "life": 14})
			for n in 14:
				var v := Vector2((n - 6.5) * 1.6, -randf_range(0.5, 2.5))
				puffs.append({"at": floor_at, "v": v, "life": 26, "r": 14.0})
		if ev.type == "tech":
			var mid := Vector2((sim.fighters[0].x + sim.fighters[1].x) * 0.5, Sim.FLOOR - 80.0)
			rings.append({"at": mid, "life": 14})
			shake = maxf(shake, 6.0)
			_callout("THROW BROKEN!", mid + Vector2(0, -80), Color.WHITE)
		if ev.type == "recover":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			_callout("RECOVER!", at + Vector2(0, -70), Color.WHITE)
			rings.append({"at": at, "life": 14})
		if ev.type == "overdrive":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			_callout("OVERDRIVE!", at + Vector2(0, -90), Color("ff8c1a"))
			rings.append({"at": at, "life": 14})
			shake = maxf(shake, 8.0)
		if ev.type == "burst":
			var p = sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70)
			_callout("BREAK!", at + Vector2(0, -80), Color.WHITE)
			rings.append({"at": at, "life": 14})
			for n in 24:
				var v := Vector2.from_angle(n * TAU / 24.0) * randf_range(9.0, 14.0)
				sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			shake = maxf(shake, 10.0)
		if ev.type == "hazard_warn":
			_callout("LAVA!", Vector2(ev.x, Sim.FLOOR - 50.0), Color("ff6a00"))
		if ev.type == "hazard_erupt":
			shake = maxf(shake, 8.0)
			for n in 28:
				var v := Vector2(randf_range(-5.0, 5.0), randf_range(-18.0, -6.0))
				sparks.append({"at": Vector2(ev.x + randf_range(-40.0, 40.0), Sim.FLOOR), "v": v, "life": 18})
		if ev.type in ["snow_hit", "snow_splat"]:
			# The ball bursts into powder.
			for n in 12:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 6.0)
				if ev.type == "snow_splat":
					v.y = -absf(v.y)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.get("y", 0.0)), "v": v, "life": 14, "cool": true})
		if ev.type == "weapon_hit":
			# The blade strikes home, or glances off a guard.
			var at := Vector2(ev.x - ev.dir * 12.0, Sim.FLOOR - ev.y)
			impacts.append({"at": at, "dir": ev.dir, "life": 9, "blocked": ev.blocked, "size": 1.0})
			if ev.blocked:
				for n in 8:
					var v := Vector2(-ev.dir * randf_range(2.0, 7.0), randf_range(-6.0, 2.0))
					sparks.append({"at": at, "v": v, "life": 12, "cool": true})
		if ev.type == "weapon_drop":
			_callout("DISARMED!", Vector2(ev.x, Sim.FLOOR - ev.y - 70.0), Color.WHITE)
		if ev.type == "substitute":
			# Smoke at both ends, a log left where the Ninja was, and a streak
			# and an arrow to where it went: the eye has to find it again.
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - 60.0)
			_smoke(at)
			_smoke(to)
			logs.append({"at": at, "vy": -4.0, "turn": randf() * TAU, "life": 50})
			streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			found[ev.i] = 50
			_callout("SUBSTITUTION!", Vector2(_in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "warp":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - ev.to_y - 60.0)
			_smoke(at)
			_smoke(to)
			streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			_callout("TELEPORT!", Vector2(_in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "clone_spawn":
			_smoke(Vector2(ev.x, Sim.FLOOR - 60.0))
			_callout("SHADOW CLONE!", Vector2(_in_view(ev.x), Sim.FLOOR - 190.0), SHADOW.lightened(0.4))
		if ev.type == "flash_hit" and not ev.blocked:
			_smoke(Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
			_callout("FLASH CUT!", Vector2(_in_view(ev.x), Sim.FLOOR - 190.0), [Color("8fe0ff"), Color("ff9aa8")][ev.i])
		if ev.type == "clone_end":
			_smoke(Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
		if ev.type == "clone_hit":
			for n in 6:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 7.0)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y - 60.0), "v": v, "life": 12, "cool": true})
		if ev.type == "jump" and ev.get("air", false):
			# A puff where the feet pushed off the air.
			for n in 5:
				var v := Vector2((n - 2) * 1.2, 1.5)
				puffs.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y) + v * 4.0, "v": v, "life": 16, "r": 8.0})
		if ev.type == "hazard_hit":
			_callout("BURNED!", Vector2(ev.x, Sim.FLOOR - ev.y - 150.0), Color("ff6a00"))
		if ev.type == "hit" and ev.get("parried", false):
			var at := Vector2(ev.x, Sim.FLOOR - ev.y)
			_callout("PERFECT PARRY!" if ev.perfect else "PARRY!", at + Vector2(0, -60), Color(0.7, 1.0, 1.0))
			rings.append({"at": at, "life": 14})
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)
				sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			shake = maxf(shake, 4.0)
	for q in sparks:
		q.at += q.v
		q.v *= 0.88
		q.life -= 1
	sparks = sparks.filter(func(q): return q.life > 0)
	for q in puffs:
		q.at += q.v
		q.v *= 0.9
		q.life -= 1
	puffs = puffs.filter(func(q): return q.life > 0)
	for g in logs:
		# The log tumbles to the floor and lies there a moment.
		g.vy += 0.7
		g.at.y = minf(Sim.FLOOR - 7.0, g.at.y + g.vy)
		g.turn = g.turn + 0.25 if g.at.y < Sim.FLOOR - 7.0 else lerp_angle(g.turn, 0.0, 0.3)
		g.life -= 1
	logs = logs.filter(func(g): return g.life > 0)
	for q in streaks:
		q.life -= 1
	streaks = streaks.filter(func(q): return q.life > 0)
	for i in 2:
		found[i] = maxi(0, found[i] - 1)
	for r in rings:
		r.life -= 1
	rings = rings.filter(func(r): return r.life > 0)
	for m in impacts:
		m.life -= 1
	impacts = impacts.filter(func(m): return m.life > 0)
	for g in ghosts:
		g.life -= 1
	ghosts = ghosts.filter(func(g): return g.life > 0)
	for c in callouts:
		c.life -= 1
	callouts = callouts.filter(func(c): return c.life > 0)
	zoom = lerpf(zoom, 1.0, 0.12)
	for i in 2:
		pop[i] *= 0.82
	for ev in sim.events:
		if ev.type == "ko":
			slowmo = 90
			zoom = 1.18
			var loser = sim.fighters[maxi(ev.i, 0)]
			zoom_at = Vector2(loser.x, Sim.FLOOR - loser.y - 60)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		sim.boom.ttl -= 1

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
	# The stage darkens while a big power is in play.
	if dim > 0.01:
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.05, dim))
	if sim.fighters.any(func(p): return Volt.gone(p)):
		draw_rect(Rect2(Sim.LEFT - 200.0, -500, 1900, 1200), Color(0, 0, 0.08, 0.45))
	for i in 2:
		_trail(anims[i].trail, VoltFX.OUTER if Volt.is_volt(sim.fighters[i]) else TINTS[i])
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
	if not on_title and walkin < 0:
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
		else:
			_volcano_cut()
	elif not on_title and walkin < 0:
		_hud()
	if flash > 0.01:
		draw_rect(Rect2(0, 0, 900, 520), Color(1, 1, 1, flash))
	if walkin >= 0:
		WalkIn.draw(self)

## What hangs in the sky: a plain disc, or the stage's own scene.

func _sky(st: Dictionary) -> void:
	var at := Vector2(720, 110)
	match st.scene:
		"space":
			# Stars at fixed, evenly scattered spots, each twinkling at its own pace.
			for n in 80:
				var star := Vector2(fposmod(n * 0.7548777, 1.0) * 940.0 - 20.0, fposmod(n * 0.5698403, 1.0) * 330.0 - 20.0)
				var twinkle: float = 0.6 + 0.4 * sin(sim.tick * 0.05 + n * 1.7)
				draw_circle(star, 0.8 + (n % 3) * 0.5, Color(1, 1, 1, twinkle))
			_earth(at, 46.0, st.orb)
		"snow":
			# A pale sun behind haze.
			for n in 3:
				draw_circle(at, 88.0 - n * 14.0, Color(st.orb, 0.08))
			draw_circle(at, 46, st.orb)
		_:
			draw_circle(at, 46, st.orb)

## The Earth seen from the Moon: sea, land, cloud and a night side.
func _earth(at: Vector2, r: float, sea: Color) -> void:
	draw_circle(at, r + 5.0, Color(0.5, 0.75, 1.0, 0.2))
	draw_circle(at, r, sea)
	for land in [[-14, -16, 15], [-22, 6, 10], [8, -4, 12], [16, 16, 11], [-4, 24, 8], [20, -22, 7]]:
		draw_circle(at + Vector2(land[0], land[1]), land[2], Color("3f9b4b"))
	for cloud in [[30.0, -0.9, -0.2], [22.0, 0.3, 1.1], [36.0, 2.2, 2.9], [14.0, 3.6, 4.6]]:
		draw_arc(at, cloud[0], cloud[1], cloud[2], 12, Color(1, 1, 1, 0.8), 5.0)
	# The night side: from the right-hand edge in to a curved terminator.
	var night := PackedVector2Array()
	for n in 17:
		night.append(at + Vector2.from_angle(-PI / 2 + PI * n / 16.0) * r)
	for n in range(15, 0, -1):
		var a: float = -PI / 2 + PI * n / 16.0
		night.append(at + Vector2(cos(a) * r * 0.3, sin(a) * r))
	draw_colored_polygon(night, Color(0, 0, 0.06, 0.62))

func _ellipse(at: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for n in 24:
		pts.append(at + Vector2(cos(n * TAU / 24.0) * rx, sin(n * TAU / 24.0) * ry))
	draw_colored_polygon(pts, color)

func _snowball(at: Vector2, v := Vector2.ZERO) -> void:
	for n in 3:
		draw_circle(at - v * (n + 1) * 0.8, 6.0 - n * 1.5, Color(1, 1, 1, 0.3 - n * 0.08))
	draw_circle(at, 9.0, Color("9fc6e6"))
	draw_circle(at + Vector2(-1.5, -1.5), 7.0, Color.WHITE)

## The Rasengan: a spinning ball of chakra, r across its core.
func _rasengan(at: Vector2, r: float) -> void:
	draw_circle(at, r * 1.6, Color(0.3, 0.65, 1.0, 0.25))
	draw_circle(at, r, Color("4cb4ff"))
	draw_circle(at, r * 0.5, Color(1, 1, 1, 0.9))
	for n in 3:
		var turn: float = sim.tick * 0.55 + n * TAU / 3.0
		draw_arc(at, r * (0.7 + 0.3 * n), turn, turn + 2.2, 12, Color(0.85, 0.96, 1.0, 0.9), 1.5)

## A kunai with its point along d: ring, wrapped grip, leaf blade.
func _kunai(at: Vector2, d: Vector2, s := 1.0) -> void:
	var n := d.orthogonal() * s
	d *= s
	draw_line(at - d * 12.0, at, Color("3a3340"), 4.0 * s)
	draw_arc(at - d * 15.0, 3.5 * s, 0.0, TAU, 12, STEEL, 1.5 * s)
	draw_colored_polygon(PackedVector2Array([at + n * 4.5, at + d * 16.0, at - n * 4.5, at - d * 2.0]), STEEL)
	draw_line(at - d, at + d * 15.0, Color.WHITE, 1.0)

## A katana from the hand that holds it to its point: wrapped grip, guard, blade.
func _katana(hand: Vector2, point: Vector2, alpha := 1.0) -> void:
	var d := (point - hand).normalized()
	var n := d.orthogonal()
	draw_line(hand - d * 12.0, hand + d * 5.0, Color(Color("3a3340"), alpha), 5.0)
	draw_line(hand + d * 5.0 - n * 5.0, hand + d * 5.0 + n * 5.0, Color(Color("d9b24a"), alpha), 3.0)
	draw_line(hand + d * 6.0, point, Color(Color("0a0814"), alpha), 6.0)
	draw_line(hand + d * 6.0, point, Color(STEEL, alpha), 3.5)
	draw_line(hand + d * 8.0, point - d * 3.0, Color(1, 1, 1, alpha), 1.0)

## The scabbard, from its mouth back along d.
func _scabbard(mouth: Vector2, d: Vector2, alpha := 1.0) -> void:
	var end := mouth + d * Anim.SCABBARD
	draw_line(mouth, end, Color(Color("0a0814"), alpha), 10.0)
	draw_line(mouth + d, end - d, Color(Color("3a3340"), alpha), 6.0)
	draw_line(mouth + d, mouth + d * 5.0, Color(Color("d9b24a"), alpha), 6.0)

## The Ninja's mask and headband, its tails streaming behind.
func _headband(head: Vector2, lean: Callable, alpha: float) -> void:
	var cloth := Color(Color("1b1430"), alpha)
	var mask := PackedVector2Array()
	for n in 7:
		var v := Vector2.from_angle(0.1 + n * 0.3) * 11.0
		mask.append(head + lean.call(v.x, v.y))
	draw_polyline(mask, cloth, 8.0)
	var knot: Vector2 = head + lean.call(-13, -8)
	draw_line(knot, head + lean.call(13, -9), cloth, 5.0)
	for n in 2:
		var sway: float = sin(sim.tick * 0.2 + n * 1.3) * 4.0
		draw_line(knot, knot + lean.call(-17 - n * 3, -3 + n * 8 + sway), cloth, 3.0)

## Smoke where a Ninja or its clone appears or vanishes.
func _smoke(at: Vector2) -> void:
	for n in 10:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.5, 3.0) + Vector2(0, -0.8)
		puffs.append({"at": at + v * 5.0, "v": v, "life": 26, "r": randf_range(10.0, 20.0)})

func _glow(at: Vector2, r: float, color: Color) -> void:
	r *= 1.0 + 0.12 * sin(sim.tick * 0.7)
	for n in 4:
		draw_circle(at, r * (2.0 - n * 0.35), Color(color, 0.12 + n * 0.1))
	draw_circle(at, r * 0.55, Color.WHITE)

func _bend(a: Vector2, b: Vector2, side: float) -> PackedVector2Array:
	var d := b - a
	var mid := a + d * 0.5 + d.orthogonal().normalized() * side * maxf(0.0, 26.0 - d.length() * 0.3)
	return PackedVector2Array([a, mid, b])

func _trail(pts: Array, color: Color) -> void:
	for n in range(1, pts.size()):
		if pts[n].id != pts[n - 1].id:
			continue
		var k: float = float(n) / pts.size() * pts[n].life / Anim.TRAIL_LIFE
		if pts[n].has("inner"):
			# A blade sweeps a crescent: bright where its point passed, fading toward the hilt.
			var edge := Color(color.lerp(Color.WHITE, 0.5), 0.8 * k)
			var none := Color(color, 0.0)
			draw_primitive(PackedVector2Array([pts[n - 1].inner, pts[n - 1].at, pts[n].at, pts[n].inner]), PackedColorArray([none, edge, edge, none]), PackedVector2Array())
			draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.9 * k), 3.0 * k + 1.0)
			continue
		draw_line(pts[n - 1].at, pts[n].at, Color(color, 0.45 * k), 20.0 * k + 2.0)
		draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.7 * k), 7.0 * k + 1.0)

func _draw_impact(m: Dictionary) -> void:
	var k: float = m.life / 9.0
	if m.blocked:
		var facing := PI if m.dir > 0 else 0.0
		draw_arc(m.at, 30.0 - 12.0 * k, facing - 1.0, facing + 1.0, 16, Color(0.7, 0.9, 1.0, k), 5.0 * k + 1.0)
		return
	if m.has("cut"):
		# A blade's hit: a streak along the cut that carries on through and thins out.
		var d: Vector2 = m.cut * 52.0 * m.size
		var n: Vector2 = m.cut.orthogonal()
		var mid: Vector2 = m.at + d * (1.0 - k) * 0.5
		mid.y = minf(mid.y, Sim.FLOOR - absf(d.y))   # it stops at the floor
		for pass_no in 2:
			var w: float = (12.0 if pass_no == 0 else 5.0) * k * m.size
			var c := Color(1.0, 0.85, 0.4, 0.7 * k) if pass_no == 0 else Color(1, 1, 1, k)
			draw_primitive(PackedVector2Array([mid - d, mid + n * w, mid + d, mid - n * w]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		return
	for n in 8:
		var spoke: Vector2 = Vector2.from_angle(n * TAU / 8.0 + 0.2) * m.size
		var length := 34.0 if n % 2 == 0 else 20.0
		draw_line(m.at + spoke * length * (1.0 - k), m.at + spoke * length, Color(1.0, 0.85, 0.4, k), 6.0 * k + 1.0)
	draw_circle(m.at, 15.0 * k * m.size, Color(1, 1, 1, k))

func _fighter(i: int) -> void:
	if Volt.gone(sim.fighters[i]):
		return   # up in the sky
	var p = sim.fighters[i]
	# A Ninja lands out of a Substitution or a teleport still half smoke.
	var landing: bool = p.state == "power" and p.move in ["substitute", "warp"]
	var ticks := Ninja.WARP_TICKS if p.move == "warp" else Ninja.SUB_TICKS
	_body(p, anims[i], TINTS[i], clampf(0.35 + p.t / float(ticks), 0.0, 1.0) if landing else 1.0)

## What a side's Ki key is called. Online, each player uses Blue's keys.
func _ki_key(i: int) -> String:
	if mobile:
		return "KI"
	return KI_KEYS[0] if net.online() else KI_KEYS[i]

## Over a Ninja's head: the key that gets it out of a combo or teleports it to
## its kunai while that is on offer, how long until a Substitution when it is
## not, and an arrow once it has substituted.
func _prompts() -> void:
	for i in 2:
		var p = sim.fighters[i]
		if p.kit.ki or p.hp <= 0:
			continue
		var at := Vector2(clampf(p.x, Sim.LEFT + 60.0, Sim.WIDTH - 60.0), Sim.FLOOR - p.y - 142.0)
		if p.can_warp() and not (i == 1 and use_ai):
			_keycap(at, _ki_key(i), "TELEPORT!", 1.0, 1.0 + 0.12 * sin(sim.tick * 0.6))
		elif found[i] > 0:
			var k: float = minf(1.0, found[i] / 15.0)
			var point := at + Vector2(0, 16.0 + 3.0 * sin(found[i] * 0.4))
			draw_colored_polygon(PackedVector2Array([point + Vector2(-10, -15), point + Vector2(10, -15), point]), Color(TINTS[i], k))
		elif i == 1 and use_ai:
			continue
		elif p.can_burst():
			_keycap(at, _ki_key(i), "SUBSTITUTE!", 1.0, 1.0 + 0.12 * sin(sim.tick * 0.6))
		elif p.state in ["hitstun", "launched"] and p.sub_cd > 0:
			_keycap(at, _ki_key(i), "%d s" % ceili(p.sub_cd / 60.0), 0.4, 0.8)

## A key to press, with what it does written over it.
func _keycap(at: Vector2, key: String, label: String, lit: float, grow: float) -> void:
	var box := Rect2(at - Vector2(12, 12) * grow, Vector2(24, 24) * grow)
	draw_rect(box.grow(2.5), Color(Color("0a0814"), lit))
	draw_rect(box, Color(1, 1, 1, lit))
	_text(key, at.x - 20.0, at.y + 7.0 * grow, int(19 * grow), Color(Color("0a0814"), lit), 40)
	_text(label, at.x - 100.0, at.y - 20.0, 14, Color(1, 1, 1, lit), 200)

## A shadow clone: its owner's figure in violet, flickering as its time runs out,
## under a bar of the health it has left.
func _shade(c: Dictionary) -> void:
	if shades.has(c.owner) and (c.life > 60 or (c.life / 4) % 2 == 0):
		_body(c.body, shades[c.owner], SHADOW.darkened(0.5), 0.8)
		# Its health, over its head.
		var bar := Rect2(c.body.x - 20.0, Sim.FLOOR - c.body.y - 136.0, 40.0, 4.0)
		draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * c.body.hp / c.body.max_hp, bar.size.y)), SHADOW.lightened(0.4))

func _body(p, anim, color: Color, alpha: float, shadow := true) -> void:
	var body := _skeleton(p, anim)
	var limbs: Array = body.limbs
	var neck: Vector2 = body.neck
	var ink := Color(Color("0a0814"), alpha)
	color.a = alpha
	if shadow:
		draw_circle(Vector2(p.x, Sim.FLOOR + 8), 22, Color(0, 0, 0, 0.3 * alpha))
	var lean := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(anim.rot)
		return Vector2(v.x * p.face, v.y)
	# The katana rides on the back while the hands are busy with a power.
	var sheathed: bool = p.kit.sword and p.state == "power" and not Anim.POWER_BLADES.has(p.move)
	if sheathed:
		_katana(neck + lean.call(-13, -20), neck + lean.call(11, 42), alpha)
	# Dark outline first, then the colour.
	for pass_no in 2:
		for n in limbs.size():
			var c := ink if pass_no == 0 else (color.darkened(0.35) if n < 2 else color)
			draw_polyline(limbs[n], c, 14.0 if pass_no == 0 else 8.0, true)
		var head: Vector2 = body.head
		draw_circle(head, 18 if pass_no == 0 else 15, ink if pass_no == 0 else color)
	# The face and headband turn with the head.
	var gaze := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(anim.rot + anim.nod)
		return Vector2(v.x * p.face, v.y)
	if p.kit.sword:
		_headband(body.head, gaze, alpha)
	draw_line(body.head + gaze.call(4, -4), body.head + gaze.call(13, -2), Color(1, 1, 1, alpha), 4)
	if p.kit.sword and not sheathed:
		var point: Vector2 = anim.tip(p) + body.rattle
		point.y = minf(point.y, Sim.FLOOR)
		_katana(limbs[3][2], point, alpha)
	if anim.scabbard > 0.0:
		# A Flash Cut's scabbard, at the hip, over as much of the blade as is still in it.
		var mouth: Vector2 = limbs[2][1] + lean.call(Anim.MOUTH.x, Anim.MOUTH.y)
		var back := Vector2.from_angle(deg_to_rad(Anim.SHEATHED))
		_scabbard(mouth, lean.call(back.x, back.y), alpha * anim.scabbard)
	if anim.striking(p) and not Anim.BLADES.has(p.move):
		_glow(anim.joint(p, anim.striking_joint(p)), 7, color)

## Screen positions of a fighter's limbs and head for its current pose.
func _skeleton(p, anim) -> Dictionary:
	# The struck fighter rattles during hit-stop.
	var rattle := Vector2.ZERO
	if sim.freeze > 0 and p.state in ["hitstun", "blockstun", "launched"]:
		rattle.x = minf(sim.freeze, 5.0) * (1.0 if sim.tick % 2 == 0 else -1.0)
	var at := func(j: int) -> Vector2: return anim.joint(p, j) + rattle
	var neck: Vector2 = at.call(0)
	var hip: Vector2 = at.call(2)
	var limbs := [_bend(neck, at.call(6), -p.face), _bend(hip, at.call(10), p.face),
		PackedVector2Array([neck, hip]), _bend(neck, at.call(4), -p.face), _bend(hip, at.call(8), p.face)]
	for limb in limbs:
		for n in limb.size():
			limb[n].y = minf(limb[n].y, Sim.FLOOR)
	var up := Vector2(4, -16).rotated(anim.rot)
	return {"limbs": limbs, "neck": neck, "head": neck + Vector2(up.x * p.face, up.y), "rattle": rattle}

## Fading silhouettes behind dashes, air chases and finishers.
func _leave_ghosts() -> void:
	for i in 2:
		var p = sim.fighters[i]
		var finisher: bool = anims[i].striking(p) and Moves.MOVES[p.move].name != ""
		if (p.state == "dash" or p.chasing or finisher) and sim.tick % 3 == 0:
			var body := _skeleton(p, anims[i])
			ghosts.append({"limbs": body.limbs, "head": body.head, "i": i, "life": 12})

func _draw_ghost(g: Dictionary) -> void:
	var color := Color(TINTS[g.i], g.life / 30.0)
	for limb in g.limbs:
		draw_polyline(limb, color, 8.0)
	draw_circle(g.head, 15, color)

## A pickup: a green bean, a golden orb or a kunai, bobbing, blinking when about to vanish.
func _item(it: Dictionary) -> void:
	if it.ttl < 120 and (it.ttl / 6) % 2 == 0:
		return
	var at := Vector2(it.x, Sim.FLOOR - it.y - 14.0 - 3.0 * sin(sim.tick * 0.12))
	if it.kind == "kunai":
		# Point down, as if stuck in the ground.
		_glow(at, 14.0, Color("9db4ff"))
		_kunai(at + Vector2(-3.0, -6.0), Vector2(0.3, 0.954), 1.3)
	elif it.kind == "senzu":
		_glow(at, 16.0, Color("7dff7d"))
		draw_circle(at, 7.0, Color("4fbf3a"))
		draw_arc(at, 7.0, 0.0, TAU, 16, Color("d6ffb0"), 2.0)
	else:
		_glow(at, 20.0, Color("ffd23f"))
		draw_circle(at, 9.0, Color("ffe680"))
		draw_arc(at, 9.0, 0.0, TAU, 16, Color.WHITE, 2.0)

## The geyser's telegraph: the floor glows and pulses faster as the eruption nears.
func _geyser_warning() -> void:
	var hz: Dictionary = sim.hazard
	if hz.is_empty() or Hazards.erupting(hz):
		return
	var k: float = float(hz.t) / Hazards.WARN
	var pulse: float = 0.5 + 0.5 * sin(hz.t * (0.15 + 0.5 * k))
	var left := Vector2(hz.x - Hazards.REACH, Sim.FLOOR)
	var wide: float = Hazards.REACH * 2.0
	# A faint column shows exactly where the lava will rise.
	draw_rect(Rect2(left.x, -20.0, wide, Sim.FLOOR + 20.0), Color(1.0, 0.4, 0.05, 0.06 + 0.14 * k * pulse))
	draw_rect(Rect2(left, Vector2(wide, 14.0)), Color(1.0, 0.35, 0.05, 0.45 + 0.5 * pulse))
	draw_line(left, left + Vector2(wide, 0.0), Color(1.0, 0.85, 0.35, 0.6 + 0.4 * pulse), 5.0)
	_text("!", hz.x - 50.0, Sim.FLOOR - 200.0, 44, Color(1.0, 0.8, 0.2, 0.5 + 0.5 * pulse), 100)
	# Embers rise from the crack.
	for n in 6:
		var rise: float = fmod(hz.t * 2.0 + n * 23.0, 90.0)
		var x: float = hz.x + (n - 2.5) * Hazards.REACH * 0.36
		draw_circle(Vector2(x, Sim.FLOOR - rise), 2.5, Color(1.0, 0.6, 0.1, k * (1.0 - rise / 90.0)))

## The eruption: a column of lava that shoots up, then thins out and fades.
func _geyser() -> void:
	var hz: Dictionary = sim.hazard
	if not Hazards.erupting(hz):
		return
	var k: float = float(hz.t - Hazards.WARN) / Hazards.ACTIVE
	var height: float = 460.0 * minf(1.0, k * 5.0)
	var fade: float = minf(1.0, (1.0 - k) * 3.0)
	for layer in [[1.0, Color("c1280a")], [0.7, Color("ff6a00")], [0.4, Color("ffd23f")], [0.15, Color.WHITE]]:
		var w: float = Hazards.REACH * 2.0 * layer[0] * (1.0 + 0.06 * sin(sim.tick * 0.9 + layer[0] * 7.0))
		draw_rect(Rect2(hz.x - w * 0.5, Sim.FLOOR - height, w, height), Color(layer[1], fade * 0.85))

func _callout(text: String, at: Vector2, color := Color("ffd23f")) -> void:
	callouts.append({"text": text, "at": at, "life": 40, "color": color})

func _world_fx() -> void:
	for it in sim.items:
		_item(it)
	_geyser()
	for p in sim.fighters:
		var hands := _hands(p)
		if p.move == "kame_charge":
			FX.charge(self, hands - Vector2(p.face * 84, -18), 8 + 18 * p.charge, sim.tick)
		elif p.move == "kame_fire":
			FX.beam(self, hands, p.face, _beam_length(p), _beam_width(p), sim.tick, _beam_color(p))
	if _beams_locked():
		FX.clash(self, _clash_at(), _clash_size(), sim.tick)
	for b in sim.projectiles:
		var c: Color = [Color("38b6ff"), Color("ff4d6d")][b.owner]
		if b.get("dragon", false):
			VoltFX.dragon(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick, absf(b.x - b.x0))
			continue
		if b.get("spear", false):
			VoltFX.spear(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick)
			continue
		if b.get("spark", false):
			VoltFX.spark(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick)
			continue
		FX.blast(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, sim.tick)
	_draw_lightning()
	for i in 2:
		_volt_shapes(i)
	_cages(true)
	for i in 2:
		var p = sim.fighters[i]
		# The ball being packed, in the throwing hand.
		if p.move == "snowball" and p.t >= 7 and p.t < Snow.SCOOP:
			_snowball(anims[i].joint(p, 4))
	for b in sim.snowballs:
		_snowball(Vector2(b.x, Sim.FLOOR - b.y), Vector2(b.vx, -b.vy))
	for i in 2:
		var p = sim.fighters[i]
		# The weapon in hand, point up until it is thrown.
		if p.weapon != "" or (p.state == "power" and p.move == "kunai_throw" and p.t < Weapons.RELEASE):
			_kunai(anims[i].joint(p, 4), Vector2(p.face * 0.5, -0.866))
		# The Rasengan in the free hand: growing as it forms, flickering as it fades.
		var forming: bool = p.state == "power" and p.move == "rasengan_form"
		var thrusting: bool = p.state == "attack" and p.move in ["rasengan", "air_rasengan"] \
				and p.t <= int(Moves.MOVES[p.move].startup) + int(Moves.MOVES[p.move].hold)
		if forming:
			_rasengan(anims[i].joint(p, 6), 3.0 + 9.0 * p.t / float(Ninja.RASEN_FORM))
		elif thrusting:
			_rasengan(anims[i].joint(p, 6), 17.0)
		elif p.rasengan > 60 or (p.rasengan > 0 and (p.rasengan / 4) % 2 == 0):
			_rasengan(anims[i].joint(p, 6), 12.0)
	for b in sim.thrown:
		var at := Vector2(b.x, Sim.FLOOR - b.y)
		var d := Vector2(signf(b.vx), 0.0)
		draw_line(at - d * 46.0, at - d * 16.0, Color(1, 1, 1, 0.35), 2.0)
		_kunai(at, d, 1.2)
	for p in sim.fighters:
		if p.move == "volcano" and sim.cine.is_empty():
			if p.t < Powers.VOLCANO_WARN:
				FX.volcano_warning(self, _volcano_edge(p), p.face, Sim.FLOOR, float(p.t) / Powers.VOLCANO_WARN, sim.tick)
			elif p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				FX.volcano(self, _eyes(p), _volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, sim.tick)
				# Whoever is caught in it still shows through.
				_fighter(1 - sim.idx_of(p))
	for p in sim.fighters:
		if _lasering(p):
			FX.optic(self, _eyes(p), _beam_end(p), sim.tick)
	if not sim.bomb.is_empty():
		FX.bomb(self, Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 48, sim.tick)
	for p in sim.fighters:
		if p.move == "bomb_charge":
			FX.bomb(self, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, sim.tick)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		FX.explosion(self, Vector2(sim.boom.x, Sim.FLOOR), 1.0 - sim.boom.ttl / 20.0, sim.tick)

## Watches Volt from tick to tick and sets off the lightning for what changed.
func _volt_effects() -> void:
	for z in zaps.duplicate():
		z.life -= 1
		if z.life <= 0:
			zaps.erase(z)
	for i in 2:
		var p = sim.fighters[i]
		var foe = sim.fighters[1 - i]
		var was: Dictionary = volt_seen[i]
		volt_seen[i] = {"x": p.x, "y": p.y, "move": p.move, "t": p.t, "foe_hp": foe.hp}
		if not Volt.is_volt(p) or was.is_empty():
			continue
		var from := Vector2(was.x, Sim.FLOOR - was.y - 70.0)
		var here := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
		# Flash Step and Chain Rush leave the path they took hanging in the air.
		if p.move in ["flash_step", "chain_rush", "barrage"] and absf(p.x - was.x) > 30.0:
			_zap("path", from, here, 14)
			_zap("nova", here, here, 10)
		if foe.hp < was.foe_hp:
			var at := Vector2(foe.x, Sim.FLOOR - foe.y - 70.0)
			_zap("nova", at, at, 12)
			shake = maxf(shake, 5.0)
		if p.move == "thunder_drop" and p.t >= Volt.DROP_LAND and was.t < Volt.DROP_LAND:
			var foot := Vector2(p.strike_x, Sim.FLOOR)
			_zap("strike", foot, foot, 24)
			shake = 24.0
			flash = maxf(flash, 0.5)
		if p.move == "thunder_dragon" and p.t >= Volt.DRAGON_AT and was.t < Volt.DRAGON_AT:
			shake = maxf(shake, 18.0)
			flash = maxf(flash, 0.4)
		if p.move == "thunderclap" and p.t == Volt.CLAP_TICK and was.t != Volt.CLAP_TICK:
			_zap("clap", Vector2(p.x, Sim.FLOOR), Vector2(p.x, Sim.FLOOR), 18)
			shake = maxf(shake, 14.0)
		if p.move == "rising_arc" and p.t >= Volt.ARC_HIT and was.t < Volt.ARC_HIT:
			var foot := Vector2(p.x + p.face * 55.0, Sim.FLOOR)
			_zap("pillar", foot, foot - Vector2(0, Volt.ARC_TOP + 40.0), 16)
			shake = maxf(shake, 9.0)
	for ev in sim.events:
		if ev.type == "hit" and ev.move in ["thunder_fist", "volt_upper"] and not ev.blocked:
			var hit_at := Vector2(ev.x, Sim.FLOOR - ev.y)
			_zap("discharge", hit_at, hit_at, 12)
			shake = maxf(shake, 9.0)
	for ev in sim.events:
		if ev.type == "cage":
			var foot := Vector2(ev.x, Sim.FLOOR)
			_zap("nova", foot - Vector2(0, 70), foot - Vector2(0, 70), 14)
			shake = maxf(shake, 8.0)
	for ev in sim.events:
		if ev.type == "burst" and Volt.is_volt(sim.fighters[ev.i]):
			var p = sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
			_zap("discharge", at, at, 20)
			shake = maxf(shake, 14.0)
			flash = maxf(flash, 0.35)

func _zap(kind: String, at: Vector2, to: Vector2, life: int) -> void:
	zaps.append({"kind": kind, "at": at, "to": to, "life": life, "max": life})

## Electric Cage: where it will close, then the cage itself.
func _cages(front: bool) -> void:
	for p in sim.fighters:
		if p.state == "power" and p.move == "electric_cage" and p.t < Volt.CAGE_AT:
			VoltFX.cage(self, p.strike_x, Sim.FLOOR, sim.tick, front, 0.2 + 0.4 * p.t / Volt.CAGE_AT)
		elif p.caged > 0:
			VoltFX.cage(self, p.x, Sim.FLOOR - p.y, sim.tick, front)

## The new powers' shapes that sit on Volt himself.
func _volt_shapes(i: int) -> void:
	var p = sim.fighters[i]
	if p.state != "power":
		return
	if p.move == "volt_cyclone":
		VoltFX.cyclone(self, Vector2(p.x, Sim.FLOOR - p.y - 55.0), sim.tick, float(p.t) / Volt.CYCLONE_TICKS)
	elif p.move == "spear_charge":
		VoltFX.spear(self, anims[i].joint(p, 4), p.face, sim.tick, p.charge, false)
	elif p.move == "thunder_dragon" and p.t < Volt.DRAGON_AT:
		var hands: Vector2 = anims[i].joint(p, 4)
		var k := float(p.t) / Volt.DRAGON_AT
		for n in 8:   # current drawn in from all round
			var way := Vector2.from_angle(n * TAU / 8.0 + sim.tick * 0.12)
			VoltFX.bolt(self, hands + way * (130.0 - 90.0 * k), hands, 2.0, sim.tick / 2 + n, k, 0)
		draw_circle(hands, 8.0 + 16.0 * k, Color(VoltFX.MID, 0.8))
		draw_circle(hands, 4.0 + 8.0 * k, VoltFX.CORE)

func _draw_lightning() -> void:
	for i in 2:
		var p = sim.fighters[i]
		if p.mark > 0:
			var body := Vector2(p.x, Sim.FLOOR - p.y - 65.0)
			VoltFX.crackle(self, body, 50.0, 110.0, 3, 1.2, sim.tick, i * 100.0)
			_mark(Vector2(p.x, Sim.FLOOR - p.y - 150.0))
		if not Volt.is_volt(p):
			continue
		if Volt.gone(p):
			VoltFX.warning(self, p.strike_x, Sim.FLOOR, Volt.DROP_WIDE, float(p.t - Volt.DROP_GONE) / (Volt.DROP_LAND - Volt.DROP_GONE), sim.tick)
			continue
		var centre := Vector2(p.x, Sim.FLOOR - p.y - 65.0)
		# The fuller the meter, the more Volt crackles.
		VoltFX.crackle(self, centre, 40.0, 110.0, (12 if Volt.overloaded(p) else int(p.ki / 20.0)), 1.0, sim.tick, 40.0 + i)
		# Every punch and kick drags lightning along the limb's path.
		var trail: Array = anims[i].trail
		for n in range(1, trail.size()):
			if trail[n].id == trail[n - 1].id:
				VoltFX.bolt(self, trail[n - 1].at, trail[n].at, 2.6, sim.tick / 2 + n, 0.9, 1)
		if p.state == "power" and p.move in ["spark", "flash_step", "rising_arc", "thunder_drop", "chain_rush", "barrage", "volt_cyclone", "electric_cage", "spear_charge", "thunder_dragon"]:
			VoltFX.crackle(self, centre, 70.0, 130.0, 7, 1.8, sim.tick, 80.0 + i)
	for z in zaps:
		var k: float = 1.0 - float(z.life) / z.max
		match z.kind:
			"path":
				VoltFX.bolt(self, z.at, z.to, 5.0 * (1.0 - k) + 1.0, sim.tick / 2, 1.0 - k, 4)
			"nova":
				VoltFX.nova(self, z.at, 60.0, 7, 2.2, k, sim.tick)
			"discharge":
				VoltFX.nova(self, z.at, 190.0, 14, 4.0, k, sim.tick)
				draw_arc(z.at, 30.0 + 150.0 * k, 0.0, TAU, 48, Color(VoltFX.MID, 1.0 - k), 4.0, true)
			"pillar":
				VoltFX.bolt(self, z.at, z.to, 8.0 * (1.0 - k) + 1.0, sim.tick / 2, 1.0 - k, 4)
				VoltFX.bolt(self, z.at, z.to + Vector2(30, 20), 3.0, sim.tick / 2 + 9, 1.0 - k, 2)
				VoltFX.crackle(self, z.at, 110.0, 20.0, 8, 1.6, sim.tick, 7.0, 1.0 - k)
			"strike":
				VoltFX.strike(self, z.at.x, z.at.y, k, sim.tick)
			"clap":
				VoltFX.clap(self, z.at, Volt.CLAP_RANGE, k, sim.tick)

## Additive light behind the lightning, on the glow layer.
func _volt_glow() -> void:
	for p in sim.fighters:
		if Volt.is_volt(p) and not Volt.gone(p) and p.ki >= 40.0:
			FX.aura_glow(glow, Vector2(p.x, Sim.FLOOR - p.y), VoltFX.OUTER, 1.0 if Volt.overloaded(p) else p.ki / 250.0, sim.tick)
	for b in sim.projectiles:
		if b.get("dragon", false):
			FX.charge_glow(glow, Vector2(b.x - signf(b.vx) * 46.0, Sim.FLOOR - b.y), 15.0, sim.tick)
		elif b.get("spark", false):
			FX.charge_glow(glow, Vector2(b.x, Sim.FLOOR - b.y), 14.0, sim.tick)
	for z in zaps:
		var fade: float = float(z.life) / z.max
		var size := 420.0 if z.kind == "strike" else (260.0 if z.kind in ["discharge", "pillar"] else 110.0)
		var at: Vector2 = z.to if z.kind == "path" else (z.at + z.to) * 0.5
		FX._sprite(glow, "orb", at, Vector2(size, size), Color(VoltFX.OUTER, fade))

## A small bolt over a fighter that Volt has Marked.
func _mark(at: Vector2) -> void:
	draw_polyline(PackedVector2Array([at + Vector2(5, -14), at + Vector2(-4, 0), at + Vector2(3, 0), at + Vector2(-6, 14)]), Color("7df9ff"), 3.0)

## Textured light for the powers, drawn on the additive layer.
func _draw_glow() -> void:
	if Clash.in_cutscene(sim):
		_close_up_glow()
		return
	if not sim.cine.is_empty():
		if sim.cine.get("kind", "") == "":   # only the Volcano Beam's has a glow
			_volcano_glow()
		return
	glow.draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	_volt_glow()
	if _beams_locked():
		FX.clash_glow(glow, _clash_at(), _clash_size(), sim.tick)
	for i in 2:
		var p = sim.fighters[i]
		var feet := Vector2(p.x, Sim.FLOOR - p.y)
		if p.overdrive > 0:
			FX.aura_glow(glow, feet, Color("ff5a00"), 0.55, sim.tick)
		if p.move == "powerup":
			FX.aura_glow(glow, feet, Color("ffc52f"), 0.7, sim.tick)
		elif p.move in ["kame_charge", "bomb_charge"]:
			FX.aura_glow(glow, feet, Color("3f9dff"), p.charge, sim.tick)
		if p.move == "kame_charge":
			FX.charge_glow(glow, _hands(p) - Vector2(p.face * 84, -18), 8 + 18 * p.charge, sim.tick)
		elif p.move == "kame_fire":
			FX.beam_glow(glow, _hands(p), p.face, _beam_length(p), _beam_width(p), sim.tick, _beam_color(p))
		elif p.move == "bomb_charge":
			FX.bomb_glow(glow, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, sim.tick)
	for b in sim.projectiles:
		var c: Color = [Color("2f8dff"), Color("ff2f55")][b.owner]
		if b.get("spark", false):
			c = Color("7df9ff")
		FX.blast_glow(glow, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, sim.tick)
	for p in sim.fighters:
		if p.move == "volcano" and p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
			FX.volcano_glow(glow, _eyes(p), _volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, sim.tick)
	for p in sim.fighters:
		if _lasering(p):
			FX.optic_glow(glow, _eyes(p), _beam_end(p), sim.tick)
	if not sim.bomb.is_empty():
		FX.bomb_glow(glow, Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 48, sim.tick)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		FX.explosion_glow(glow, Vector2(sim.boom.x, Sim.FLOOR), 1.0 - sim.boom.ttl / 20.0, sim.tick)

## Stage x where the Volcano Beam's reach begins.
func _volcano_edge(p) -> float:
	return p.x + p.face * Powers.VOLCANO_SAFE

## The caster's face, filling the screen.
func _volcano_view() -> Transform2D:
	var p = sim.fighters[sim.cine.owner]
	var k: float = sim.cine.t / float(Powers.VOLCANO_CUT)
	var size := 3.6 + 2.4 * k
	var at := Vector2(450.0 - p.face * 90.0, 270.0)
	at += Vector2(sin(sim.cine.t * 2.3), cos(sim.cine.t * 1.9)) * 5.0 * k
	return Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - p.y - Powers.EYES) * size)

func _volcano_cut() -> void:
	var i: int = sim.cine.owner
	var t: int = sim.cine.t
	var k := t / float(Powers.VOLCANO_CUT)
	draw_set_transform(Vector2.ZERO)
	FX.volcano_backdrop(self, t, k)
	draw_set_transform_matrix(_volcano_view())
	_fighter(i)
	draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * minf(1.0, t / 10.0)
	draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	if t > 30:
		var grow := 1.0 + maxf(0.0, (42 - t) / 12.0)
		_text("VOLCANO BEAM", 0, 440, int(58 * grow), Color("ffb01f"), 900)
	_text("%s HAS FULL KI" % sim.fighters[i].title.to_upper(), 0, 40, 20, TINTS[i], 900)

## Flash Cut: the Ninja in close-up over speed lines, sliding the blade from its scabbard.
## The cut itself is left for the stage.
func _flash_cut() -> void:
	var i: int = sim.cine.owner
	var p = sim.fighters[i]
	var t: int = sim.cine.t
	var span: int = sim.cine.len
	var k := t / float(span)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.05, 0.12))
	for n in 28:
		var a := n * TAU / 28.0 + 0.1
		var near := 120.0 + 60.0 * fmod(n * 7.0, 5.0) + t * 6.0
		draw_line(Vector2(450, 270) + Vector2.from_angle(a) * near, Vector2(450, 270) + Vector2.from_angle(a) * (near + 260.0), Color(TINTS[i], 0.35), 2.0)
	# The crouched figure and its scabbard fill the space between the bars.
	var size := 2.5 + 0.4 * k
	var at := Vector2(450.0 - p.face * 30.0, 252.0)
	draw_set_transform_matrix(Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - p.y - 52.0) * size))
	_fighter(i)
	# The steel catches the light as it first shows.
	var glint := 1.0 - absf(t - 10.0) / 6.0
	if glint > 0.0:
		var mouth: Vector2 = anims[i].joint(p, 2) + Vector2(p.face * (Anim.MOUTH.x + 4.0), Anim.MOUTH.y)
		for spoke in [Vector2(11, 0), Vector2(0, 11), Vector2(3, 3), Vector2(3, -3)]:
			draw_line(mouth - spoke * glint, mouth + spoke * glint, Color(1, 1, 1, glint), 1.0)
		draw_circle(mouth, 2.0 * glint, Color.WHITE)
	draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * minf(1.0, t / 8.0)
	draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)
	if t > span - 24:
		var grow := 1.0 + maxf(0.0, (span - 16 - t) / 16.0)
		_text("FLASH CUT", 0, 456, int(40 * grow), Color("8fe0ff"), 900)

## A kunai striking home while its thrower holds a Rasengan: the one struck in
## close-up, the blade flying in, then the thrower diving on it from above.
func _kunai_cut() -> void:
	var i: int = sim.cine.owner
	var p = sim.fighters[1 - i]
	var t: int = sim.cine.t
	var from: float = p.face   # the side of the screen the blade comes from
	var since := float(t - Ninja.MARK_IMPACT)
	if t >= Ninja.MARK_STRIKE:
		_slam_cut()
		_bars(t)
		return
	var warped := float(t - Ninja.MARK_WARP)
	var dive := clampf(warped / (Ninja.MARK_STRIKE - Ninja.MARK_WARP), 0.0, 1.0)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 900, 520), Color(0.03, 0.05, 0.12).lerp(Color(0.0, 0.2, 0.26), dive))
	# Speed lines run the way the blade flies, then the way the dive falls.
	var run := Vector2(-from, 0.0) if warped < 0.0 else Vector2(from * 0.6, 0.8).normalized()
	for n in 40:
		var start := Vector2(fposmod(n * 263.0, 1300.0) - 200.0, fposmod(n * 97.0, 700.0) - 90.0)
		start += run * t * 60.0
		start = Vector2(fposmod(start.x + 200.0, 1300.0) - 200.0, fposmod(start.y + 90.0, 700.0) - 90.0)
		draw_line(start, start + run * (180.0 + 120.0 * dive), Color(TINTS[i].lerp(Color.WHITE, dive * 0.5), 0.35), 2.0 + 2.0 * dive)
	# The camera pulls out and tilts up as the Ninja appears, to show the height.
	var tilt := smoothstep(0.0, 6.0, warped)
	var size := lerpf(2.4 + 0.3 * minf(1.0, t / float(Ninja.MARK_WARP)), 1.5, tilt)
	var chest := Vector2(450.0, lerpf(270.0, 385.0, tilt))
	if since >= 0.0:
		chest.x += sin(t * 2.6) * maxf(0.0, 10.0 - since * 0.6)
	var height: float = sim.cine.y
	var view := Transform2D(0.0, Vector2(size, size), 0.0, chest - Vector2(p.x, Sim.FLOOR - p.y - height) * size)
	draw_set_transform_matrix(view)
	_fighter(1 - i)
	draw_set_transform(Vector2.ZERO)
	var d := Vector2(-from, 0.0)
	# The torso, wherever the flinch has put it.
	var tip: Vector2 = view * anims[1 - i].joint(p, 0).lerp(anims[1 - i].joint(p, 2), 0.4)
	if since < 0.0:
		var at := tip - d * (-since * 34.0 + 48.0)
		draw_line(at - d * 170.0, at - d * 40.0, Color(1, 1, 1, 0.5), 4.0)
		_kunai(at, d, 3.0)
	else:
		_kunai(tip - d * 30.0, d, 3.0)
		var k := maxf(0.0, 1.0 - since / 16.0)
		for n in 10:
			var spoke := Vector2.from_angle(n * TAU / 10.0 + 0.15)
			var length := 190.0 if n % 2 == 0 else 110.0
			draw_line(tip + spoke * length * (1.0 - k), tip + spoke * length, Color(1.0, 0.85, 0.4, k), 9.0 * k + 1.0)
		draw_circle(tip, 46.0 * k, Color(1, 1, 1, k))
	if warped >= 0.0:
		# Out of nowhere, high above and behind, falling faster all the way down.
		var target := tip + Vector2(-from * 20.0, 0.0)
		var start := target + Vector2(-from * 190.0, -190.0)
		var smoke := 1.0 - warped / 10.0
		if smoke > 0.0:
			for n in 9:
				var puff := Vector2.from_angle(n * TAU / 9.0) * (25.0 + warped * 9.0)
				draw_circle(start + Vector2(-from * 30.0, -10.0) + puff, 42.0 * smoke, Color(0.8, 0.78, 0.9, 0.8 * smoke))
		# Afterimages first, so the Ninja itself is on top.
		for ghost in [3, 2, 1, 0]:
			var k: float = maxf(0.0, dive - ghost * 0.11)
			var at := start.lerp(target, pow(k, 2.2))
			var orb := _posed(i, "dive", 2.35, 75.0, size, at, [6, 6, 0.0], 1.0 if ghost == 0 else 0.3 - ghost * 0.07)
			if ghost == 0:
				draw_line(orb - (target - start) * 0.45 * dive, orb, Color(0.7, 0.95, 1.0, 0.5 * dive), 30.0 * dive)
				_orb_light(orb, 26.0 + 34.0 * dive)
				_rasengan(orb, 14.0 + 10.0 * dive)
	_bars(t)

## The dive arriving: the one struck slammed flat, the Rasengan grinding into its
## back, and everything bursting outward from there.
func _slam_cut() -> void:
	var i: int = sim.cine.owner
	var t: int = sim.cine.t
	var from: float = sim.fighters[1 - i].face
	var struck := float(t - Ninja.MARK_STRIKE)
	var jolt := Vector2(sin(t * 3.7), cos(t * 4.3)) * maxf(0.0, 16.0 - struck * 0.35)
	# Both are driven down through the first few ticks.
	var drop := clampf(struck / 4.0, 0.0, 1.0)
	var at := Vector2(450.0 - from * 20.0, lerpf(270.0, 340.0, drop)) + jolt
	var ground := at + Vector2(0.0, 55.0)
	draw_set_transform(Vector2.ZERO)
	draw_rect(Rect2(0, 0, 900, 520), Color(0.0, 0.27, 0.33))
	for n in 72:
		var a := n * TAU / 72.0 + fmod(n * 7.3, 1.0) * 0.1
		var near := 70.0 + fmod(n * 37.0, 110.0) + sin(struck * 0.9 + n * 2.1) * 30.0
		var wide := 0.008 + fmod(n * 0.618, 1.0) * 0.028
		var c := Color(0.8, 1.0, 1.0, 0.85) if n % 3 == 0 else Color(0.15, 0.78, 0.76, 0.8)
		draw_primitive(PackedVector2Array([at + Vector2.from_angle(a) * near, at + Vector2.from_angle(a - wide) * 1100.0, at + Vector2.from_angle(a + wide) * 1100.0]),
				PackedColorArray([Color(c, 0.0), c, c]), PackedVector2Array())
	_orb_light(at, 300.0 + 20.0 * sin(struck * 0.8))
	# Shockwaves race out along the ground.
	draw_set_transform(ground, 0.0, Vector2(1.0, 0.26))
	for n in 3:
		var r := fposmod(struck * 26.0 + n * 190.0, 570.0)
		if struck * 26.0 + n * 190.0 >= 190.0 * n:
			draw_arc(Vector2.ZERO, 40.0 + r, 0.0, TAU, 64, Color(1, 1, 1, 0.9 * (1.0 - r / 570.0)), 20.0 * (1.0 - r / 570.0) + 3.0)
	draw_set_transform(Vector2.ZERO)
	var dust := maxf(0.0, 1.0 - struck / 44.0)
	for n in 16:
		var side := -1.0 if n % 2 == 0 else 1.0
		var out := 50.0 + (n / 2) * 26.0 + struck * (4.0 + n % 5)
		draw_circle(ground + Vector2(side * out, -(n % 3) * 12.0), 24.0 + struck * 0.8 + (n % 4) * 7.0, Color(0.85, 0.95, 0.97, 0.55 * dust))
	var size := 2.1 + 0.1 * clampf(struck / 30.0, 0.0, 1.0)
	_posed(1 - i, "slammed", PI / 2.0, -90.0, size, at + Vector2(0.0, 24.0), [0, 2, 0.5], 1.0)
	_posed(i, "dive", 2.35, 75.0, size, at, [6, 6, 0.0], 1.0)
	_orb_light(at, 62.0)
	_rasengan(at, 22.0 + 7.0 * clampf(struck / 10.0, 0.0, 1.0) + 2.0 * sin(struck * 2.0))
	for n in 14:
		var a := n * TAU / 14.0 + struck * 0.4
		draw_arc(at, 40.0 + 9.0 * (n % 3), a, a + 0.6, 8, Color(0.92, 0.98, 1.0, 0.9), 3.0)
	# Chunks of the floor thrown up.
	for n in 18:
		var v := Vector2((n - 8.5) * 2.4, -9.0 - (n * 5 % 11))
		var chunk := ground + v * struck + Vector2(0.0, 0.3 * struck * struck)
		var spin := n + struck * 0.3
		var r := 5.0 + (n % 4) * 3.0
		draw_colored_polygon(PackedVector2Array([chunk + Vector2.from_angle(spin) * r, chunk + Vector2.from_angle(spin + 2.2) * r, chunk + Vector2.from_angle(spin + 4.1) * r]), Color("0a2a33"))

## A fighter in a cutscene's own pose, turned by `turn`, placed so that the point
## `pin` ([joint, joint, share of the way between]) lands at `at` on screen.
## Returns where its free hand is.
func _posed(i: int, pose: String, turn: float, blade: float, size: float, at: Vector2, pin: Array, alpha: float) -> Vector2:
	var p = sim.fighters[i]
	var figure := Anim.new()
	figure.pose = Anim.POSES[pose].duplicate()
	figure.rot = turn
	# Diving, the head is raised to keep the eyes on the one below.
	figure.nod = -PI / 2.0 if pose == "dive" else 0.0
	figure.blade = blade
	var held: Vector2 = figure.joint(p, pin[0]).lerp(figure.joint(p, pin[1]), pin[2])
	var view := Transform2D(0.0, Vector2(size, size), 0.0, at - held * size)
	draw_set_transform_matrix(view)
	_body(p, figure, TINTS[i], alpha, false)
	draw_set_transform(Vector2.ZERO)
	return view * figure.joint(p, 6)

## A soft white-blue light around the Rasengan.
func _orb_light(at: Vector2, r: float) -> void:
	for n in 6:
		draw_circle(at, r * (1.0 - n * 0.15), Color(0.85, 1.0, 1.0, 0.14))

func _bars(t: int) -> void:
	var bar := 60.0 * minf(1.0, t / 6.0)
	draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	draw_rect(Rect2(0, 520.0 - bar, 900, bar), Color.BLACK)

func _volcano_glow() -> void:
	var p = sim.fighters[sim.cine.owner]
	var k: float = sim.cine.t / float(Powers.VOLCANO_CUT)
	glow.draw_set_transform(Vector2.ZERO)
	var eye: Vector2 = _volcano_view() * (Vector2(p.x + p.face * 8.0, Sim.FLOOR - p.y - Powers.EYES))
	FX.volcano_eyes(glow, eye, p.face, k, sim.cine.t)

func _lasering(p) -> bool:
	return p.move == "laser" and p.t >= Powers.LASER_FIRST

func _eyes(p) -> Vector2:
	return Vector2(p.x + p.face * 14.0, Sim.FLOOR - p.y - Powers.EYES)

func _beam_end(p) -> Vector2:
	return Vector2(p.beam_to.x, Sim.FLOOR - p.beam_to.y)

func _hands(p) -> Vector2:
	return Vector2(p.x + p.face * 52, Sim.FLOOR - p.y - 68)

func _beam_length(p) -> float:
	if not sim.clash.is_empty():
		return Clash.reach(sim, sim.idx_of(p))
	return minf(p.t * 25.0, Sim.WIDTH - Sim.LEFT)

## The beam thins out over its last ticks.
func _beam_width(p) -> float:
	return (30 + 30 * p.charge + 5 * sin(sim.tick)) * minf(1.0, (61 - p.t) / 9.0)

## Red's beam turns red in a clash, so it is clear who is pushing whom.
func _beam_color(p) -> Color:
	return Color("ff3b5c") if not sim.clash.is_empty() and sim.idx_of(p) == 1 else FX.KI

func _beams_locked() -> bool:
	return not sim.clash.is_empty() and sim.clash.t >= Clash.MEET

func _clash_at() -> Vector2:
	return Vector2(Clash.point(sim), Sim.FLOOR - 68)

func _clash_size() -> float:
	return 26.0 + minf(16.0, (sim.clash.t - Clash.MEET) * 0.2) + 4.0 * sin(sim.tick * 0.9)

## 0 = close-up panels off screen, 1 = in place.
func _close_up_slide() -> float:
	return smoothstep(0.0, 12.0, float(sim.clash.t - Clash.CUT_IN))

## Maps the stage so fighter i's head and shoulders fill its side of the screen.
func _close_up_view(i: int) -> Transform2D:
	var p = sim.fighters[i]
	var size := 3.4
	var at := Vector2(130.0 if p.face > 0 else 770.0, 225.0)
	at.x -= (1.0 - _close_up_slide()) * 600.0 * p.face
	# A tremor of effort, the same for both layers.
	at += Vector2(sin(sim.tick * 2.3 + i), cos(sim.tick * 1.9 + i)) * 3.0
	return Transform2D(0.0, Vector2(size, size), 0.0, at - Vector2(p.x, Sim.FLOOR - 82.0) * size)

## Where the beams press together in the close-up.
func _close_up_point() -> Vector2:
	return Vector2(450.0 + 0.6 * (Clash.point(sim) - (sim.fighters[0].x + sim.fighters[1].x) * 0.5), 272.0)

func _close_up_beam(i: int) -> Dictionary:
	var p = sim.fighters[i]
	var hands: Vector2 = _close_up_view(i) * _hands(p)
	return {"at": hands, "length": maxf(0.0, (_close_up_point().x - hands.x) * p.face), "width": 80.0 + 6.0 * sin(sim.tick + i)}

func _close_up_glow() -> void:
	glow.draw_set_transform(Vector2.ZERO)
	for i in 2:
		var p = sim.fighters[i]
		var b := _close_up_beam(i)
		FX.beam_glow(glow, b.at, p.face, b.length, b.width, sim.tick, _beam_color(p))
	if _close_up_slide() >= 1.0:
		FX.clash_glow(glow, _close_up_point(), 48.0, sim.tick)

## The cutscene: both fighters straining, split across the screen.
func _close_ups() -> void:
	var k := _close_up_slide()
	for i in 2:
		var left: bool = sim.fighters[i].face > 0
		var color: Color = [Color("4cc9ff"), Color("ff5d73")][i]
		draw_set_transform(Vector2((1.0 - k) * (-600.0 if left else 600.0), 0))
		var edge := -60.0 if left else 960.0
		draw_colored_polygon(PackedVector2Array([Vector2(edge, 0), Vector2(500, 0), Vector2(400, 520), Vector2(edge, 520)]),
			color.darkened(0.78))
		for n in 16:
			var y := 60.0 + n * 26.0
			var run := fposmod(n * 137.0 + sim.tick * (14.0 + n % 5 * 5.0), 620.0) - 160.0
			var ends := Vector2(run - 130.0, run) if left else Vector2(1030.0 - run, 900.0 - run)
			# Stop the speed lines at the slanted divider.
			var wall := 500.0 - y * 100.0 / 520.0
			for axis in 2:
				ends[axis] = minf(ends[axis], wall) if left else maxf(ends[axis], wall)
			draw_line(Vector2(ends.x, y), Vector2(ends.y, y), Color(color, 0.35), 2.0 + n % 3 * 2.0)
	draw_set_transform(Vector2.ZERO)
	draw_line(Vector2(500, 0), Vector2(400, 520), Color(1, 1, 1, k), 7.0)
	for i in 2:
		draw_set_transform_matrix(_close_up_view(i))
		_fighter(i)
	draw_set_transform(Vector2.ZERO)
	for i in 2:
		var p = sim.fighters[i]
		var b := _close_up_beam(i)
		FX.beam(self, b.at, p.face, b.length, b.width, sim.tick, _beam_color(p))
	if k >= 1.0:
		FX.clash(self, _close_up_point(), 48.0, sim.tick)
	draw_rect(Rect2(0, 0, 900, 52.0 * k), Color.BLACK)
	draw_rect(Rect2(0, 520.0 - 62.0 * k, 900, 62.0 * k), Color.BLACK)
	for i in 2:
		var p = sim.fighters[i]
		var color := Color([Color("4cc9ff"), Color("ff5d73")][i], k)
		_text("%s   KI %d" % [p.title.to_upper(), roundi(p.ki)], 20.0 if p.face > 0 else 480.0, 500, 28, color, 400)

func _hud() -> void:
	for i in 2:
		var p = sim.fighters[i]
		var x := 510.0 if i == 1 else 20.0
		var color: Color = TINTS[i]
		draw_rect(Rect2(x - 3, 17, 376, 40), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(x, 20, 3.7 * p.max_hp, 20), Color(color, 0.16))
		draw_rect(Rect2(x, 20, 3.7 * p.hp, 20), color)
		_text("%s  %s" % [p.title, p.kit.name], x, 13, 12, Color(1, 1, 1, 0.85), 370)
		var clone = sim.clone_of(i)
		var can_cast: bool = not p.kit.ki and p.shadow >= Ninja.FULL and clone == null
		if p.kit.ki:
			draw_rect(Rect2(x, 44, 3.7 * p.ki, 9), Color("7df9ff") if p.kit.get("static", false) else Color("ffd23f"))
		else:
			# The shadow gauge: it flashes once it can buy a clone, and drains
			# with the clone's time while one is out. Under it, the pouch.
			var fill: float = p.shadow if clone == null else Ninja.FULL * clone.life / Ninja.LIFE
			var lit: float = 0.35 + 0.35 * sin(sim.tick * 0.3) if can_cast else 0.0
			draw_rect(Rect2(x, 44, 3.7 * fill, 9), SHADOW.lightened(lit))
			for n in p.pouch:
				_kunai(Vector2(x + 20.0 + n * 34.0, 69.0), Vector2.RIGHT, 0.9)
		if p.kit.ki and not p.kit.get("static", false) and p.ki >= 100.0:
			_text("VOLCANO BEAM READY:  JUMP + KI", x, 74, 13, Color("ff8c1a"), 370)
		if Volt.is_volt(p) and p.ki >= Volt.DROP_COST:
			_text("THUNDER DROP READY:  AWAY + KI", x, 74, 13, Color("7df9ff"), 370)
		if Volt.overloaded(p):
			_text("OVERLOAD  %d s" % ceili(p.overload / 60.0), x, 146, 16, Color("7df9ff"), 370)
		if p.overdrive > 0:
			_text("OVERDRIVE  %d" % ceili(p.overdrive / 60.0), x, 146, 16, Color("ff8c1a"), 370)
		var comboing: bool = p.combo > 1 and sim.fighters[1 - i].state in ["hitstun", "launched"]
		# The key by name, unless the CPU is the one holding it.
		var key: String = "KI" if i == 1 and use_ai else _ki_key(i)
		if p.can_burst():
			_text("PRESS KI TO BREAK FREE" if p.kit.ki else "PRESS %s NOW TO SUBSTITUTE" % key, x, 74, 15, Color.WHITE, 370)
		elif p.can_warp():
			_text("PRESS %s TO TELEPORT" % key, x, 74, 15, Color.WHITE, 370)
		elif p.rasengan > 0:
			_text("RASENGAN:  PUNCH TO STRIKE", x, 74, 13, Color("8fd4ff"), 370)
		elif p.weapon != "":
			_text("KUNAI:  PUNCH TO THROW", x, 74, 13, STEEL, 370)
		elif can_cast:
			_text("SHADOW CLONE:  AWAY + KI", x, 74, 13, SHADOW.lightened(0.4), 370)
		elif not p.kit.ki and not comboing:
			# Substitution: when it can be used, or a bar filling until it can.
			var lit: float = 0.9 if p.sub_cd == 0 else 0.5
			var wait: String = "READY:  %s WHILE BEING HIT" % key if p.sub_cd == 0 else "%d s" % ceili(p.sub_cd / 60.0)
			_text("SUBSTITUTION  " + wait, x + 85, 74, 12, Color(1, 1, 1, lit), 285)
			draw_rect(Rect2(x + 167, 79, 120, 3), Color(1, 1, 1, 0.16))
			draw_rect(Rect2(x + 167, 79, 120.0 * (1.0 - p.sub_cd / float(Ninja.SUB_COOLDOWN)), 3), Color(1, 1, 1, lit))
		var notes: Array[String] = []
		if not p.kit.ki and p.rasengan == 0 and p.shadow >= Ninja.RASEN_COST:
			notes.append("RASENGAN:  BLOCK + KI")
		if p.warp_cd > 0:
			notes.append("TELEPORT  %d s" % ceili(p.warp_cd / 60.0))
		if not comboing and not notes.is_empty():
			_text("     ".join(notes), x, 94, 12, Color(1, 1, 1, 0.7), 370)
		if comboing:
			# The counter swells on each hit and earns a title as it grows.
			var title: String = "UNSTOPPABLE!" if p.combo >= 6 else ("BRUTAL!" if p.combo >= 4 else "")
			_text("%d HIT COMBO" % p.combo, x, 100, 28 + int(14 * pop[i]) + mini(p.combo, 7), Color("ffd23f"), 370)
			if title != "":
				_text(title, x, 126, 20, Color("ff9e64"), 370)
	_text(sim.stage.name, 0, 90, 16, Color.WHITE, 900)
	if sim.stage.tip != "":
		_text(sim.stage.tip, 0, 108, 13, Color(1, 1, 1, 0.8), 900)
	var help := "A D S, Space, F G H     1 / 2: fighter   P: CPU   R: restart   N: stage   M: online   Esc: menu     Arrows, K L ;"
	if net.online():
		help = "A D S, Space, F G H     1: your fighter   R: restart   N: stage   M: online"
	if not mobile:
		_text(help, 0, 505, 13, Color.WHITE, 900)
	_round_marks()
	_announce()

## Rounds won, at the inner end of each health bar: one pip per round needed.
func _round_marks() -> void:
	for i in 2:
		for n in Rounds.NEEDED:
			var inset := 12.0 + n * 20.0
			var at := Vector2(510.0 + inset if i == 1 else 390.0 - inset, 9.0)
			# The newest pip swells as it is won.
			var fresh: bool = i == rounds.taker and n == rounds.wins[i] - 1 and rounds.since_ko >= 0
			var grow: float = 1.0 + (maxf(0.0, 1.0 - rounds.since_ko / 20.0) if fresh else 0.0)
			draw_circle(at, 8.0 * grow, Color(0, 0, 0, 0.6))
			if n < rounds.wins[i]:
				draw_circle(at, 6.0 * grow, TINTS[i])
				draw_circle(at, 2.5 * grow, Color.WHITE)
			else:
				draw_arc(at, 5.0, 0.0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	_text(rounds.title(), 0, 70, 14, Color("ffd23f"), 900)

## The big words: the round's number, "FIGHT!", and who took it.
func _announce() -> void:
	var gold := Color("ffd23f")
	# The screen says "Perfect" when the announcer does.
	var flawless: bool = rounds.perfect and rounds.since_ko >= Announcer.PERFECT_AT
	if rounds.locked():
		_banner(rounds.title(), 200, 56, gold)
	elif sim.winner == "":
		if rounds.age < Rounds.SHOUT:
			_banner("FIGHT!", 200, 64, Color.WHITE)
	elif rounds.champion >= 0:
		var name: String = ["BLUE", "RED"][rounds.champion]
		var score := "%d - %d" % [rounds.wins[rounds.champion], rounds.wins[1 - rounds.champion]]
		var again := "MENU to play again" if mobile else ("R: rematch" if net.online() else "R: rematch     Esc: character select")
		_banner("%s WINS THE MATCH" % name, 190, 48, TINTS[rounds.champion])
		_banner(score, 232, 30, gold)
		if flawless:
			_banner("PERFECT!  FLAWLESS VICTORY", 140, 30, gold)
		_banner(again, 264, 18, Color.WHITE)
	else:
		_banner("PERFECT!" if flawless else "K.O.", 190, 64, gold)
		if rounds.taker >= 0:
			var line := "%s takes round %d" % [["Blue", "Red"][rounds.taker], rounds.number]
			_banner("Flawless victory. " + line if flawless else line, 228, 24, TINTS[rounds.taker])
		else:
			_banner("Draw. The round is fought again", 228, 24, Color.WHITE)

func _banner(text: String, y: float, size: int, color: Color) -> void:
	draw_string_outline(ThemeDB.fallback_font, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, 900, size, maxi(4, size / 6), Color(0.04, 0.03, 0.08, 0.85))
	_text(text, 0, y, size, color, 900)

func _text(text: String, x: float, y: float, size: int, color: Color, width: float) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)
