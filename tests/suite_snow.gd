extends RefCounted
## Snowballs: thrown with block + punch on the Frozen Lake, and nowhere else.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

func _lake(x0: float, x1: float):
	var sim = Sim.new("ice")
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	return sim

## Blue throws on the first tick while Red holds the given keys. Returns every event seen.
func _throw(sim, red: Array = [], ticks: int = 90) -> Array:
	var seen := []
	for i in ticks:
		sim.step([H.inp(["block", "punch"] if i == 0 else []), H.inp(red)])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	return seen

func _of(seen: Array, type: String) -> Array:
	return seen.filter(func(ev): return ev.type == type)

func test_block_and_punch_scoops_on_snow(r) -> void:
	var sim = _lake(300.0, 600.0)
	_throw(sim, [], 1)
	r.check("block + punch starts a snowball", [sim.fighters[0].state, sim.fighters[0].move], ["power", "snowball"])

func test_no_snowballs_off_the_snow(r) -> void:
	for id in Stage.ORDER:
		if Stage.get_stage(id).snowballs:
			continue
		var sim = Sim.new(id)
		_throw(sim, [], 1)
		r.check("%s: block + punch is still just a block" % id, [sim.fighters[0].move, sim.fighters[0].blocking], ["", true])

func test_ball_leaves_the_hand_on_time(r) -> void:
	var sim = _lake(100.0, 800.0)
	_throw(sim, [], Snow.SCOOP)
	r.check("no ball during the wind-up", sim.snowballs.size(), 0)
	H.idle(sim, 1)
	r.check("ball is thrown once the wind-up ends", sim.snowballs.size(), 1)
	H.idle(sim, Snow.TICKS - Snow.SCOOP)
	r.check("thrower is free again", sim.fighters[0].state, "normal")

func test_snowball_hits_a_standing_foe(r) -> void:
	var sim = _lake(300.0, 550.0)
	var hits := _of(_throw(sim), "snow_hit")
	r.check("one unblocked hit", hits.map(func(ev): return [ev.i, ev.blocked]), [[1, false]])
	r.check("it does a little damage", sim.fighters[1].hp, 100 - Snow.DMG)
	r.check("it sends the target sliding", sim.fighters[1].x > 580.0, true)
	r.check("nobody gains Ki from it", [sim.fighters[0].ki, sim.fighters[1].ki], [25.0, 25.0])

func test_snowball_reaches_every_distance_in_range(r) -> void:
	var missed := []
	for gap in range(60, 401, 20):
		var sim = _lake(300.0, 300.0 + gap)
		_throw(sim)
		if sim.fighters[1].hp == 100:
			missed.append(gap)
	r.check("no gap where the ball sails over or drops short", missed, [])

func test_block_stops_a_snowball(r) -> void:
	var sim = _lake(300.0, 550.0)
	var hits := _of(_throw(sim, ["block"]), "snow_hit")
	r.check("a blocked ball does no damage", sim.fighters[1].hp, 100)
	r.check("the hit is reported as blocked", hits.map(func(ev): return ev.blocked), [true])

func test_snowball_falls_short_of_a_far_foe(r) -> void:
	var sim = _lake(100.0, 800.0)
	var splats := _of(_throw(sim), "snow_splat")
	r.check("the ball breaks on the ice", splats.size(), 1)
	r.check("it lands between the two", splats[0].x > 400.0 and splats[0].x < 600.0, true)
	r.check("far foe is unhurt", sim.fighters[1].hp, 100)

func test_wind_up_can_be_punished(r) -> void:
	var sim = _lake(400.0, 460.0)
	var seen := []
	for i in 60:
		sim.step([H.inp(["block", "punch"] if i == 0 else []), H.inp(["punch"] if i == 2 else [])])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	r.check("a jab lands on the thrower", sim.fighters[0].hp < 100, true)
	r.check("and the ball is never thrown", _of(seen, "snow_throw").size(), 0)

func test_snowball_can_ko(r) -> void:
	var sim = _lake(300.0, 550.0)
	sim.fighters[1].hp = Snow.DMG
	_throw(sim)
	r.check("a snowball finishes a weak fighter", sim.winner, "Blue wins")

func test_reset_clears_snowballs(r) -> void:
	var sim = _lake(100.0, 800.0)
	_throw(sim, [], Snow.SCOOP + 3)
	sim.reset()
	r.check("no balls in the air after reset", sim.snowballs.size(), 0)

## The CPU against a passive foe: it should lob the odd ball on snow, never elsewhere.
func _bot_throws(id: String) -> int:
	var thrown := 0
	for n in 6:
		seed(300 + n)
		var sim = Sim.new(id)
		var bot = AI.new()
		for i in 600:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
			thrown += sim.events.filter(func(ev): return ev.type == "snow_throw").size()
	return thrown

func test_bot_throws_snowballs_only_on_snow(r) -> void:
	r.check("bot throws snowballs on the Frozen Lake", _bot_throws("ice") > 0, true)
	r.check("bot never tries to on the arena", _bot_throws("arena"), 0)

func test_bot_guards_incoming_snowballs(r) -> void:
	var guarded := 0
	for n in 10:
		seed(400 + n)
		var sim = _lake(300.0, 600.0)
		var bot = AI.new()
		bot.level = "hard"
		for i in 60:
			sim.step([H.inp(["block", "punch"] if i == 0 else []), bot.read(sim.fighters[1], sim.fighters[0], sim)])
		guarded += 1 if sim.fighters[1].hp == 100 else 0
	r.check("a hard bot stops most snowballs", guarded >= 7, true)

func test_snowball_sounds(r) -> void:
	for spec in [[[], "snow_hit"], [["block"], "block"]]:
		var sfx = Sfx.new()
		var sim = _lake(300.0, 550.0)
		var heard := []
		for i in 90:
			sim.step([H.inp(["block", "punch"] if i == 0 else []), H.inp(spec[0])])
			heard.append_array(sfx.cues(sim))
		sfx.free()
		r.check("sfx: a snowball is thrown, then heard as %s" % spec[1], heard, ["snow_throw", spec[1]])

func test_throw_animation_matches_the_rules(r) -> void:
	var keys: Array = Anim.POWERS.snowball
	r.check("anim: a pose is keyed on the release tick", keys.any(func(k): return k[0] == float(Snow.SCOOP)), true)
	r.check("anim: the clip ends with the throw", keys[-1][0], float(Snow.TICKS))
