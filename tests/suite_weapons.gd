extends RefCounted
## Weapons: the kunai comes from a drop, is thrown with the next standing punch,
## and is knocked out of the hand by anything that sends its holder flying.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Items := preload("res://scripts/sim/items.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

## A match with Blue already holding a kunai.
func _armed(x0: float, x1: float, id: String = "moon"):
	var sim = Sim.new(id)
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	sim.fighters[0].weapon = "kunai"
	return sim

## Blue presses punch on the first tick. Red holds its keys throughout, or presses
## them on red_tick only. Returns every event seen.
func _throw(sim, red: Array = [], ticks: int = 70, red_tick: int = -1) -> Array:
	var seen := []
	for i in ticks:
		sim.step([H.inp(["punch"] if i == 0 else []), H.inp(red if red_tick < 0 or i == red_tick else [])])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	return seen

func _of(seen: Array, type: String) -> Array:
	return seen.filter(func(ev): return ev.type == type)

func _kunai_at(x: float) -> Dictionary:
	return {"kind": "kunai", "x": x, "y": 0.0, "vy": 0.0, "ttl": 500}

func test_kunai_is_the_first_drop_on_item_stages(r) -> void:
	for id in Stage.ORDER:
		if Stage.get_stage(id).item_interval <= 0:
			continue
		var sim = Sim.new(id)
		sim.fighters[0].x = 30.0
		sim.fighters[1].x = 870.0
		H.idle(sim, Stage.get_stage(id).item_interval)
		r.check("%s: the first drop is a kunai" % id, sim.items.map(func(it): return it.kind), ["kunai"])

func test_touching_a_kunai_arms_the_fighter(r) -> void:
	var sim = Sim.new("moon")
	sim.fighters[0].x = 200.0
	sim.fighters[1].x = 870.0
	sim.items.append(_kunai_at(200.0))
	H.idle(sim, 1)
	r.check("the fighter now holds it", sim.fighters[0].weapon, "kunai")
	r.check("the other does not", sim.fighters[1].weapon, "")
	r.check("it is gone from the floor", sim.items.size(), 0)

func test_nobody_carries_two(r) -> void:
	var sim = _armed(200.0, 870.0)
	sim.items.append(_kunai_at(200.0))
	H.idle(sim, 1)
	r.check("an armed fighter leaves a second kunai lying", sim.items.size(), 1)
	sim.fighters[0].x = 30.0
	sim.fighters[1].x = 200.0
	H.idle(sim, 1)
	r.check("the unarmed fighter can take it", [sim.fighters[1].weapon, sim.items.size()], ["kunai", 0])

func test_punch_throws_only_when_armed(r) -> void:
	var sim = _armed(300.0, 600.0)
	_throw(sim, [], 1)
	r.check("armed: punch starts the throw", [sim.fighters[0].state, sim.fighters[0].move], ["power", "kunai_throw"])
	sim = Sim.new("moon")
	_throw(sim, [], 1)
	r.check("unarmed: punch is still a jab", [sim.fighters[0].state, sim.fighters[0].move], ["attack", "jab"])

func test_blade_leaves_the_hand_on_time(r) -> void:
	var sim = _armed(100.0, 800.0)
	_throw(sim, [], Weapons.RELEASE)
	r.check("still in hand during the wind-up", [sim.thrown.size(), sim.fighters[0].weapon], [0, "kunai"])
	H.idle(sim, 1)
	r.check("thrown once the wind-up ends", [sim.thrown.size(), sim.fighters[0].weapon], [1, ""])
	H.idle(sim, Weapons.TICKS - Weapons.RELEASE)
	r.check("thrower is free again", sim.fighters[0].state, "normal")

func test_kunai_hits_a_standing_foe(r) -> void:
	var sim = _armed(300.0, 600.0)
	var hits := _of(_throw(sim), "weapon_hit")
	r.check("one unblocked hit", hits.map(func(ev): return [ev.i, ev.blocked]), [[1, false]])
	r.check("it does its damage", sim.fighters[1].hp, 100 - Weapons.DMG)
	r.check("it knocks the target back", sim.fighters[1].x > 600.0, true)
	r.check("nobody gains Ki from it", [sim.fighters[0].ki, sim.fighters[1].ki], [25.0, 25.0])
	r.check("the blade is used up", [sim.thrown.size(), sim.fighters[0].weapon, sim.items.size()], [0, "", 0])

func test_kunai_hits_at_every_distance(r) -> void:
	var missed := []
	for gap in range(34, 801, 6):
		var sim = _armed(50.0, 50.0 + gap)
		_throw(sim)
		if sim.fighters[1].hp == 100:
			missed.append(gap)
	r.check("no gap where the blade skips through or stops short", missed, [])

func test_the_throw_is_single_use(r) -> void:
	var sim = _armed(300.0, 600.0)
	_throw(sim)
	sim.step([H.inp(["punch"]), H.inp([])])
	r.check("the next punch is a jab again", [sim.fighters[0].state, sim.fighters[0].move], ["attack", "jab"])

func test_block_takes_only_chip(r) -> void:
	var sim = _armed(300.0, 600.0)
	var hits := _of(_throw(sim, ["block"]), "weapon_hit")
	r.check("a blocked blade only chips", sim.fighters[1].hp, 100 - Weapons.CHIP)
	r.check("the hit is reported as blocked", hits.map(func(ev): return ev.blocked), [true])

func test_kunai_can_be_jumped(r) -> void:
	for id in ["moon", "ice"]:
		var sim = _armed(300.0, 600.0, id)
		var seen := _throw(sim, ["jump"], 70, 2)
		r.check("%s: a jump clears the blade" % id, [sim.fighters[1].hp, _of(seen, "weapon_hit").size()], [100, 0])
		r.check("%s: which flies off the stage" % id, sim.thrown.size(), 0)

func test_wind_up_can_be_punished(r) -> void:
	var sim = _armed(400.0, 450.0)
	var seen := _throw(sim, ["punch"], 40, 0)
	r.check("a jab lands on the thrower", sim.fighters[0].hp < 100, true)
	r.check("and the blade is never thrown", _of(seen, "weapon_throw").size(), 0)
	r.check("an ordinary hit does not disarm", sim.fighters[0].weapon, "kunai")

func test_being_sent_flying_drops_the_kunai(r) -> void:
	var sim = _armed(400.0, 450.0)
	var seen := []
	for i in 12:
		sim.step([H.inp([]), H.inp(["punch", "kick"] if i == 0 else [])])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	r.check("Red's throw launches Blue", sim.fighters[0].state, "launched")
	r.check("the kunai is knocked loose", [sim.fighters[0].weapon, _of(seen, "weapon_drop").map(func(ev): return ev.i)], ["", [0]])
	r.check("and falls where Blue stood", sim.items.map(func(it): return [it.kind, it.x]), [["kunai", 400.0]])
	for i in 240:
		sim.step([H.inp([]), H.inp(["left"] if sim.fighters[1].x > 400.0 else [])])
	r.check("Red walks over and takes it", [sim.fighters[1].weapon, sim.fighters[0].weapon, sim.items.size()], ["kunai", "", 0])

func test_kunai_can_ko(r) -> void:
	var sim = _armed(300.0, 600.0)
	sim.fighters[1].hp = Weapons.DMG
	_throw(sim)
	r.check("a kunai finishes a weak fighter", sim.winner, "Blue wins")
	sim = _armed(300.0, 600.0)
	sim.fighters[1].hp = Weapons.CHIP
	_throw(sim, ["block"])
	r.check("and its chip finishes a blocking one", sim.winner, "Blue wins")

func test_reset_clears_weapons(r) -> void:
	var sim = _armed(100.0, 800.0)
	_throw(sim, [], Weapons.RELEASE + 3)
	r.check("a blade is in flight", sim.thrown.size(), 1)
	sim.reset()
	r.check("none after reset", sim.thrown.size(), 0)
	sim = _armed(100.0, 800.0)
	sim.reset()
	r.check("nobody starts a match armed", sim.fighters.map(func(f): return f.weapon), ["", ""])

func test_snowballs_still_work_while_armed(r) -> void:
	var sim = _armed(300.0, 600.0, "ice")
	sim.step([H.inp(["block", "punch"]), H.inp([])])
	r.check("block + punch is still a snowball", [sim.fighters[0].move, sim.fighters[0].weapon], ["snowball", "kunai"])
	sim = _armed(300.0, 600.0, "ice")
	_throw(sim, [], 1)
	r.check("a plain punch throws the kunai", sim.fighters[0].move, "kunai_throw")

func test_bot_fetches_a_kunai_only_when_unarmed(r) -> void:
	var sim = Sim.new("moon")
	sim.fighters[0].x = 100.0
	sim.fighters[1].x = 800.0
	sim.items.append(_kunai_at(300.0))
	r.check("an unarmed bot wants the kunai", AI.new()._wanted_item(sim.fighters[0], sim.fighters[1], sim), sim.items[0])
	sim.fighters[0].weapon = "kunai"
	r.check("an armed bot does not want another", AI.new()._wanted_item(sim.fighters[0], sim.fighters[1], sim), null)

## The CPU, armed, against a passive foe across the stage.
func test_bot_throws_its_kunai(r) -> void:
	var threw := 0
	for n in 6:
		seed(500 + n)
		var sim = _armed(200.0, 700.0)
		var bot = AI.new()
		var seen := 0
		for i in 300:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
			seen += sim.events.filter(func(ev): return ev.type == "weapon_throw").size()
		threw += 1 if seen == 1 else 0
	r.check("an armed bot throws it, once, in nearly every match", threw >= 5, true)

func test_bot_guards_incoming_kunai(r) -> void:
	var guarded := 0
	for n in 10:
		seed(600 + n)
		var sim = _armed(300.0, 600.0)
		var bot = AI.new()
		bot.level = "hard"
		for i in 60:
			sim.step([H.inp(["punch"] if i == 0 else []), bot.read(sim.fighters[1], sim.fighters[0], sim)])
		guarded += 1 if sim.fighters[1].hp >= 100 - Weapons.CHIP else 0
	r.check("a hard bot stops most thrown kunai", guarded >= 7, true)

func test_kunai_sounds(r) -> void:
	for spec in [[[], "weapon_hit"], [["block"], "block"]]:
		var sfx = Sfx.new()
		var sim = _armed(300.0, 600.0)
		var heard := []
		for i in 70:
			sim.step([H.inp(["punch"] if i == 0 else []), H.inp(spec[0])])
			heard.append_array(sfx.cues(sim))
		sfx.free()
		r.check("sfx: a kunai is thrown, then heard as %s" % spec[1], heard, ["weapon_throw", spec[1]])

func test_throw_animation_matches_the_rules(r) -> void:
	var keys: Array = Anim.POWERS.kunai_throw
	r.check("anim: a pose is keyed on the release tick", keys.any(func(k): return k[0] == float(Weapons.RELEASE)), true)
	r.check("anim: the clip ends with the throw", keys[-1][0], float(Weapons.TICKS))
