extends RefCounted
## Fight flow: falling, escaping pressure and the two-player tools.

const H := preload("res://tests/helpers.gd")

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
