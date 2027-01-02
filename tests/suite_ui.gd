extends RefCounted
## Key bindings, the combo list, the pause menu's state and the training arena.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Main := preload("res://scripts/main.gd")
const Controls := preload("res://scripts/game/controls.gd")
const MoveList := preload("res://scripts/ui/move_list.gd")
const Training := preload("res://scripts/game/training.gd")
const Demo := preload("res://scripts/game/combo_demo.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Quiet := preload("res://tests/suite_rounds.gd").Quiet

func test_rebinding_swaps_and_refuses_shortcuts(t) -> void:
	var c = Controls.new()
	t.check("defaults", [c.keys[0].punch, c.keys[1].punch], [KEY_F, KEY_K])
	t.check("a free key is taken", [c.rebind(0, "punch", KEY_J), c.keys[0].punch], [true, KEY_J])
	c.rebind(0, "kick", KEY_J)
	t.check("a used key is swapped", [c.keys[0].kick, c.keys[0].punch], [KEY_J, KEY_G])
	c.rebind(0, "jump", KEY_UP)
	t.check("also across players", [c.keys[0].jump, c.keys[1].jump], [KEY_UP, KEY_SPACE])
	for code in [KEY_ESCAPE, KEY_ENTER, KEY_R, KEY_N, KEY_P, KEY_M, KEY_1, KEY_2]:
		t.check("shortcut %d is refused" % code, c.rebind(0, "ki", code), false)
	c.reset()
	t.check("reset restores", c.keys[0].punch, KEY_F)

func test_bindings_are_saved(t) -> void:
	var path := "user://test_controls.cfg"
	var c = Controls.new()
	c.rebind(0, "punch", KEY_J)
	c.save(path)
	var d = Controls.new()
	d.load_from(path)
	t.check("saved keys come back", d.keys[0].punch, KEY_J)
	var bad := FileAccess.open(path, FileAccess.WRITE)
	bad.store_string("[p0]\npunch=\"x\"\nkick=%d\n" % KEY_ESCAPE)
	bad.close()
	d = Controls.new()
	d.load_from(path)
	t.check("a damaged file leaves the defaults", [d.keys[0].punch, d.keys[0].kick], [KEY_F, KEY_G])
	DirAccess.remove_absolute(path)

func test_key_names(t) -> void:
	var c = Controls.new()
	t.check("names", [c.key_name(0, "jump"), c.key_name(0, "punch"), c.key_name(1, "jump"), c.key_name(1, "ki")], ["SPACE", "F", "UP", ";"])

func test_every_fighter_has_a_combo_list(t) -> void:
	var c = Controls.new()
	c.rebind(0, "punch", KEY_J)
	for id in Roster.ORDER:
		var sections: Array = MoveList.for_kit(id, c)
		var text := str(sections)
		t.check("%s: lists air moves" % id, ["Air" in text, "Slam" in text or "slam" in text], [true, true])
		t.check("%s: shows the bound key" % id, ["J" in text, "{" in text], [true, false])

## Presses each input as the one before it lands, and counts what connected.
func _perform(id: String, inputs: Array) -> int:
	var sim = H.sim_at(300.0, 360.0)
	sim.picks[0] = id
	sim.reset()
	sim.fighters[0].x = 300.0
	sim.fighters[1].x = 360.0
	var blue = sim.fighters[0]
	var hits := 0
	var next := 0
	var was: int = sim.fighters[1].hp
	var waited := 0
	for i in 500:
		var ready: bool = next == 0 or (blue.state == "air" and blue.move == "") or blue.hit_done
		if inputs[mini(next, inputs.size() - 1)] == "jump":
			ready = blue.connected
		if next < inputs.size() and ready and waited >= 2 and sim.freeze == 0:
			var keys: Array = Array(inputs[next].replace("toward", "right").replace("away", "left").split("+"))
			H.run(sim, keys, [], 1)
			next += 1
			waited = 0
		else:
			H.idle(sim, 1)
			waited += 1
		if sim.fighters[1].hp < was:
			hits += 1
		was = sim.fighters[1].hp
	return hits

func test_listed_air_combos_work(t) -> void:
	var starter := ["away+kick", "jump", "punch", "kick", "away+punch"]
	var long := ["away+kick", "jump", "punch", "kick", "toward+punch", "toward+kick", "punch", "kick", "away+punch"]
	var high := ["punch", "punch", "punch", "jump", "punch", "toward+kick", "away+kick", "toward+punch", "away+punch"]
	for id in Roster.ORDER:
		t.check("%s: starter, long, high" % id, [_perform(id, starter), _perform(id, long), _perform(id, high)], [4, 8, 8])

class Mute extends "res://scripts/audio/voice.gd":
	func update(_fighters) -> void:
		pass

## Every row of every list, played until it starts over.
func test_every_demo_does_what_it_says(t) -> void:
	var c = Controls.new()
	for id in Roster.ORDER:
		for section in MoveList.for_kit(id, c):
			for row in section[1]:
				var demo = Demo.new()
				demo.play(id, row[2], row[3])
				var run: int = demo.runs
				var seen := {}
				var landed := {}
				for i in 900:
					demo.step()
					if demo.runs != run:
						break
					var p = demo.sim.fighters[0]
					if p.move != "":
						seen[p.move] = true
					seen[p.state] = true
					for ev in demo.sim.events:
						seen[ev.type] = true
						if ev.type == "hit" and ev.i == 0:
							landed[ev.move] = true
						if ev.type == "clone_spawn":
							seen["clone"] = true
				var missing: Array = Array(row[4].split(" ")).filter(func(w): return not seen.has(w))
				t.check("%s demo: %s" % [id, row[1]], [missing, demo.runs > run], [[], true])
				if "combos" in section[0]:
					t.check("%s demo connects: %s" % [id, row[1]], row[4] in landed, true)

func _game():
	var game = Main.new()
	game.voice.free()
	game.voice = Mute.new()
	game.sfx.free()
	game.sfx = Quiet.new()
	game.net.panel = PanelContainer.new()
	game.net.panel.visible = false
	return game

func test_escape_pauses_the_fight(t) -> void:
	var game = _game()
	game.start_match("arena", ["brawler", "brawler"])
	game.command(KEY_ESCAPE)
	t.check("Esc pauses, it does not leave", [game.paused, game.on_title], [true, false])
	var before: int = game.sim.tick
	game._physics_process(0.0)
	t.check("time stands still", game.sim.tick, before)
	game.command(KEY_R)
	t.check("shortcuts wait while paused", game.paused, true)
	game.command(KEY_ESCAPE)
	game._physics_process(0.0)
	t.check("Esc resumes", [game.paused, game.sim.tick], [false, before + 1])
	game.command(KEY_ESCAPE)
	game.show_title()
	t.check("leaving for the title unpauses", [game.paused, game.on_title], [false, true])

func test_training_dummy_takes_no_damage(t) -> void:
	var game = _game()
	game.start_training()
	var red = game.sim.fighters[1]
	red.x = 360.0
	var punch := H.inp(["punch"])
	var none := H.inp([])
	game.tick([punch, none])
	var hurt := false
	for i in 60:
		game.tick([none, none])
		hurt = hurt or red.state == "hitstun"
	t.check("the hit is felt", hurt, true)
	t.check("but costs nothing", [red.hp, game.sim.winner], [red.max_hp, ""])
	t.check("and is counted", [game.training.hits, game.training.damage], [1, 4])
	for n in 60:
		game.tick([punch, none])
		for i in 30:
			game.tick([none, none])
	t.check("no knockout however long", [red.hp, game.sim.winner], [red.max_hp, ""])
	game.command(KEY_R)
	t.check("restart stays in training", game.training != null, true)
	game.show_title()
	t.check("the title leaves it", game.training, null)

func test_training_has_no_round_intro(t) -> void:
	var game = _game()
	game.start_training()
	game.tick([H.inp(["right"]), H.inp([])])
	t.check("you can move at once", game.sim.fighters[0].x > 300.0, true)

func test_cpu_against_cpu(t) -> void:
	var game = _game()
	game.sim.picks = ["cinder", "ninja"]
	game.start_watch()
	t.check("both are on the screen", [game.training.watch, game.sim.fighters[0].kit_id, game.sim.fighters[1].kit_id], [true, "cinder", "ninja"])
	seed(7)
	var rounds := 0
	for i in 12000:
		game.tick()
		rounds = game.training.wins[0] + game.training.wins[1]
		if rounds >= 2:
			break
	t.check("they fight to a finish, again and again", rounds, 2)
	game.training.watch = false
	game.set_watch(false)
	t.check("and it can be switched off", [game.training.watch, game.sim.fighters[1].hp], [false, 90])
	game.show_title()
	t.check("the title leaves it", game.training, null)

func test_training_dummy_modes_and_meter(t) -> void:
	var d = Training.new()
	var sim = Sim.new()
	t.check("stand does nothing", d.dummy_input(sim), Sim.no_input())
	d.mode = "block"
	t.check("block holds block", d.dummy_input(sim).block, true)
	d.mode = "jump"
	var jumps := 0
	for i in 120:
		sim.tick = i
		jumps += 1 if d.dummy_input(sim).jump else 0
	t.check("jump hops now and then", jumps > 0 and jumps < 10, true)
	d.mode = "escape"
	sim.fighters[1].stale_ttl = 6
	t.check("escape taps jump on a repeat", d.dummy_input(sim).jump, true)
	sim.fighters[0].ki = 0.0
	d.after(sim)
	t.check("meters stay full", sim.fighters[0].ki, 100.0)
	d.full_meter = false
	sim.fighters[0].ki = 0.0
	d.after(sim)
	t.check("unless switched off", sim.fighters[0].ki, 0.0)
