extends RefCounted
## Fight flow: falling, escaping pressure and the two-player tools.

const H := preload("res://tests/helpers.gd")
const AI := preload("res://scripts/ai/ai.gd")

## Blue mashes a button on a timer; returns how Red came out of it.
func _mash(key: String, every: int, ticks: int) -> Dictionary:
	var sim = H.sim_at(800.0, 860.0)
	var red = sim.fighters[1]
	var out := {"free": 0, "longest": 0}
	var hit_yet := false
	for i in ticks:
		sim.step([H.inp([key] if i % every == 0 else []), H.inp([])])
		out.longest = maxi(out.longest, red.chain_hits)
		hit_yet = hit_yet or red.hp < 100
		if hit_yet and red.state == "normal":
			out.free += 1
	return out

func test_mashed_strings_cannot_lock_forever(r) -> void:
	for spec in [["punch", 14], ["punch", 17], ["punch", 20], ["kick", 24]]:
		var out := _mash(spec[0], spec[1], 600)
		r.check("lock: %s every %d leaves gaps" % spec, out.free > 30, true)
		r.check("lock: %s every %d is capped" % spec, out.longest <= 7, true)

func test_holding_block_escapes_a_string(r) -> void:
	var sim = H.sim_at(800.0, 860.0)
	var red = sim.fighters[1]
	var escaped := false
	var open_hits := 0
	for i in 600:
		sim.step([H.inp(["punch"] if i % 17 == 0 else []), H.inp(["block"] if i > 6 else [])])
		for ev in sim.events:
			if ev.type == "hit":
				escaped = escaped or ev.blocked
				if escaped and not ev.blocked:
					open_hits += 1
	r.check("lock: a held block gets out of the string", escaped, true)
	r.check("lock: and nothing gets through it afterwards", open_hits, 0)

func test_seventh_hit_knocks_clear(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var red = sim.fighters[1]
	red.chain_hits = 6
	red.state = "hitstun"
	red.stun = 30
	H.tap(sim, 0, "punch")
	H.idle(sim, 12)
	r.check("lock: seventh hit launches the victim untouchable", red.invulnerable() and red.state == "launched", true)
	H.idle(sim, 120)
	r.check("lock: victim gets up with a fresh count", red.state == "normal" and red.chain_hits == 0, true)

func test_burst_breaks_a_combo(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var blue = sim.fighters[0]
	var red = sim.fighters[1]
	red.ki = 50.0
	H.tap(sim, 0, "punch")
	H.idle(sim, 10)
	H.tap(sim, 1, "ki")
	r.check("burst: victim is free and protected", red.state == "normal" and red.invulnerable(), true)
	r.check("burst: costs ki", red.ki < 25.0, true)
	r.check("burst: attacker is blown back", blue.state, "hitstun")

func test_burst_needs_ki(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	sim.fighters[1].ki = 0.0
	H.tap(sim, 0, "punch")
	H.idle(sim, 10)
	H.tap(sim, 1, "ki")
	r.check("burst: no ki, no escape", sim.fighters[1].state, "hitstun")

func test_double_tap_dashes(r) -> void:
	var sim = H.sim_at(200.0, 700.0)
	var blue = sim.fighters[0]
	H.tap(sim, 0, "right")
	H.tap(sim, 0, "right")
	H.idle(sim, 30)
	r.check("dash: double tap covers ground", blue.x > 320.0 and blue.state == "normal", true)

func test_slow_taps_do_not_dash(r) -> void:
	var sim = H.sim_at(200.0, 700.0)
	H.tap(sim, 0, "right")
	H.idle(sim, 30)
	H.tap(sim, 0, "right")
	r.check("dash: slow taps only walk", sim.fighters[0].state, "normal")

func test_backdash_is_briefly_safe(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	H.tap(sim, 1, "right")
	H.tap(sim, 1, "right")
	r.check("dash: backdash starts invulnerable", sim.fighters[1].invulnerable(), true)

func test_throw_beats_block(r) -> void:
	var sim = H.sim_at(400.0, 450.0)
	H.run(sim, [], ["block"], 3)
	H.run(sim, ["punch", "kick"], ["block"], 1)
	H.run(sim, [], ["block"], 20)
	r.check("throw: goes through a block", sim.fighters[1].hp, 88)

func test_throw_allows_slightly_uneven_presses(r) -> void:
	var sim = H.sim_at(400.0, 450.0)
	H.run(sim, ["punch"], [], 1)
	H.run(sim, ["punch", "kick"], [], 1)
	r.check("throw: kick a tick after punch still throws", sim.fighters[0].move, "throw")

func test_throw_misses_a_jumper(r) -> void:
	var sim = H.sim_at(400.0, 450.0)
	H.tap(sim, 1, "jump")
	H.idle(sim, 4)
	H.run(sim, ["punch", "kick"], [], 1)
	H.idle(sim, 20)
	r.check("throw: cannot grab an airborne foe", sim.fighters[1].hp, 100)

func test_two_throws_cancel(r) -> void:
	var sim = H.sim_at(400.0, 450.0)
	H.run(sim, ["punch", "kick"], ["punch", "kick"], 1)
	H.idle(sim, 20)
	r.check("throw: a mutual grab hurts nobody", [sim.fighters[0].hp, sim.fighters[1].hp], [100, 100])

## Press keys at given ticks (tick -> Blue's keys) and list Blue's moves in order.
func _play(sim, script: Dictionary, ticks: int) -> Array:
	var moves := []
	var prev := ""
	for i in ticks:
		sim.step([H.inp(script.get(i, [])), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and m != prev:
			moves.append(m)
		prev = m
	return moves

func test_direction_changes_the_opener(r) -> void:
	for spec in [[["right", "punch"], "elbow"], [["right", "kick"], "knee"], [["left", "punch"], "hammer"], [["left", "kick"], "flip"]]:
		var moves := _play(H.sim_at(400.0, 470.0), {0: spec[0]}, 3)
		r.check("command: %s" % spec[1], moves, [spec[1]])

func test_dash_attacks(r) -> void:
	for spec in [["punch", "rush"], ["kick", "slide"]]:
		var sim = H.sim_at(200.0, 370.0)
		var moves := _play(sim, {0: ["right"], 2: ["right"], 8: [spec[0]]}, 60)
		r.check("dash: %s becomes %s" % spec, moves, [spec[1]])
		r.check("dash: %s reaches the foe" % spec[1], sim.fighters[1].hp < 100, true)

func test_new_branches(r) -> void:
	var moves := _play(H.sim_at(400.0, 470.0), {0: ["right", "punch"], 4: ["kick"], 6: [], 20: ["punch"]}, 90)
	r.check("branch: elbow, knee, hammer", moves, ["elbow", "knee", "hammer"])

func test_one_press_chains_once(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	# The second punch arrives just as the jab is ready to cancel, and is held.
	var moves := _play(sim, {0: ["punch"], 7: ["punch"], 8: ["punch"]}, 60)
	r.check("chain: one press, one step", moves, ["jab", "cross"])

func test_uppercut_into_air_combo(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var hits := []
	var blue = sim.fighters[0]
	var script := {0: ["punch"], 3: ["punch"], 8: ["punch"]}
	var jumped := -1
	for i in 140:
		var keys: Array = script.get(i, [])
		if jumped < 0 and blue.move == "uppercut" and blue.connected:
			keys = ["jump"]
			jumped = i
		elif jumped >= 0 and i - jumped == 12:
			keys = ["punch"]
		elif jumped >= 0 and i - jumped == 20:
			keys = ["left", "punch"]
		sim.step([H.inp(keys), H.inp([])])
		for ev in sim.events:
			if ev.type == "hit":
				hits.append(ev.move)
	r.check("air combo: launcher, jump cancel, air string", hits, ["jab", "cross", "uppercut", "air_punch", "air_slam"])

## The CPU plays a dummy that only holds the given keys; returns the moves it used.
func _cpu_moves(dummy: Array, ticks: int) -> Dictionary:
	seed(7)
	var sim = H.sim_at(300.0, 600.0)
	var bot = AI.new()
	bot.level = "hard"
	var used := {}
	for i in ticks:
		sim.fighters[0].hp = 100
		sim.step([H.inp(dummy), bot.read(sim.fighters[1], sim.fighters[0], sim)])
		if sim.fighters[1].move != "":
			used[sim.fighters[1].move] = true
	return used

func test_cpu_plays_combos(r) -> void:
	var used := _cpu_moves([], 1800)
	var follow_ups := ["cross", "sweep", "uppercut", "roundhouse", "spin", "axe"].filter(func(m): return used.has(m))
	r.check("cpu: chains its attacks", follow_ups.size() >= 2, true)

func test_cpu_throws_a_turtle(r) -> void:
	r.check("cpu: grabs a blocking foe", _cpu_moves(["block"], 1800).has("throw"), true)

## Blue holds Ki for some ticks; returns the moves used, blasts fired and Ki left.
func _hold_ki(ki: float, ticks: int) -> Dictionary:
	var sim = H.sim_at(100.0, 800.0)
	sim.fighters[0].ki = ki
	var out := {"moves": [], "blasts": 0}
	for i in ticks + 40:
		sim.step([H.inp(["ki"] if i < ticks else []), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and not out.moves.has(m):
			out.moves.append(m)
		out.blasts = maxi(out.blasts, sim.projectiles.size())
		if m == "kame_fire":
			break
	out.ki = sim.fighters[0].ki
	return out

func test_holding_ki_skips_the_blast(r) -> void:
	var out := _hold_ki(30.0, 60)
	r.check("kame: holding fires no blast", out.blasts, 0)
	r.check("kame: holding charges then fires", out.moves.slice(-2), ["kame_charge", "kame_fire"])
	r.check("kame: costs 30 ki in all", out.ki, 0.0)

func test_tapping_ki_fires_one_blast(r) -> void:
	for ticks in [1, 7, 12]:
		var out := _hold_ki(100.0, ticks)
		r.check("blast: a %d tick tap is only a blast" % ticks, [out.moves, out.blasts, out.ki], [["blast"], 1, 85.0])

func test_slow_taps_stay_blasts_after_a_kamehameha(r) -> void:
	var sim = H.sim_at(100.0, 800.0)
	var blue = sim.fighters[0]
	blue.ki = 100.0
	H.run(sim, ["ki"], [], 60)
	H.idle(sim, 100)
	for n in 3:
		blue.ki = 100.0
		var charged := false
		for i in 60:
			sim.step([H.inp(["ki"] if i < 12 else []), H.inp([])])
			charged = charged or blue.move == "kame_charge"
		r.check("blast: slow tap %d after a kamehameha is a blast" % (n + 1), [charged, blue.ki < 100.0], [false, true])

func test_holding_ki_again_mid_blast_does_not_charge(r) -> void:
	var sim = H.sim_at(100.0, 800.0)
	sim.fighters[0].ki = 100.0
	H.tap(sim, 0, "ki")
	H.idle(sim, 10)
	var charged := false
	for i in 14:
		sim.step([H.inp(["ki"]), H.inp([])])
		charged = charged or sim.fighters[0].move == "kame_charge"
	r.check("blast: holding ki during a blast does not charge", charged, false)

func test_holding_without_enough_ki_still_blasts(r) -> void:
	var out := _hold_ki(25.0, 60)
	r.check("blast: too little ki for a kamehameha", [out.moves, out.blasts], [["blast"], 1])

func test_early_air_kick_still_lands(r) -> void:
	var sim = H.sim_at(300.0, 700.0)
	H.tap(sim, 0, "jump")
	H.idle(sim, 5)
	H.tap(sim, 0, "kick")
	H.idle(sim, 60)
	r.check("air kick: fighter comes back down", sim.fighters[0].y, 0.0)

func test_fighter_hit_in_the_air_falls(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var red = sim.fighters[1]
	red.y = 100.0
	red.state = "hitstun"
	red.stun = 60
	H.idle(sim, 40)
	r.check("hitstun: an airborne fighter falls", red.y, 0.0)
