extends RefCounted
## Beam clash: two Kamehamehas at once, decided by Ki.

const H := preload("res://tests/helpers.gd")
const Clash := preload("res://scripts/sim/clash.gd")

## Both hold Ki, then release on the given ticks. Runs until the clash is over.
func _duel(ki0: float, ki1: float, release0 := 60, release1 := 60, x1 := 750.0) -> Dictionary:
	var sim = H.sim_at(150.0, x1)
	sim.fighters[0].ki = ki0
	sim.fighters[1].ki = ki1
	var out := {"sim": sim, "clashed": false}
	for i in 400:
		sim.step([H.inp(["ki"] if i < release0 else []), H.inp(["ki"] if i < release1 else [])])
		if not sim.clash.is_empty() and not out.clashed:
			out.clashed = true
			out.paid = [ki0 - sim.fighters[0].ki, ki1 - sim.fighters[1].ki]
		if out.clashed and sim.clash.is_empty():
			break
	out.hp = [sim.fighters[0].hp, sim.fighters[1].hp]
	return out

func test_more_ki_wins_the_clash(r) -> void:
	for spec in [[90.0, 50.0, 0], [50.0, 90.0, 1]]:
		var out := _duel(spec[0], spec[1])
		var loser: int = 1 - spec[2]
		r.check("clash: both beams collide", out.clashed, true)
		r.check("clash: both pay the same 30 ki", out.paid, [30.0, 30.0])
		r.check("clash: ki %d beats %d" % [maxf(spec[0], spec[1]), minf(spec[0], spec[1])],
			out.hp[loser] < 100 and out.hp[spec[2]] == 100, true)

func test_firing_at_a_charging_foe_clashes(r) -> void:
	var out := _duel(50.0, 90.0, 60, 400)
	r.check("clash: a charging foe answers the beam", [out.clashed, out.hp[0] < 100, out.hp[1]], [true, true, 100])

func test_beams_stop_against_each_other(r) -> void:
	# Together, well staggered, and from close range.
	for spec in [[60, 60, 750.0], [60, 78, 750.0], [60, 60, 200.0], [60, 60, 870.0]]:
		var sim = H.sim_at(150.0, spec[2])
		sim.fighters[0].ki = 90.0
		sim.fighters[1].ki = 50.0
		var worst := 0.0
		var gap_at_meet := -1.0
		for i in 400:
			sim.step([H.inp(["ki"] if i < spec[0] else []), H.inp(["ki"] if i < spec[1] else [])])
			if sim.clash.is_empty():
				continue
			var f: Array = sim.fighters
			var hands: float = absf(f[1].x - f[0].x) - Clash.HANDS * 2.0
			var both: float = Clash.reach(sim, 0) + Clash.reach(sim, 1)
			if hands > 0.0:
				worst = maxf(worst, both - hands)
			if sim.clash.t == Clash.MEET:
				gap_at_meet = hands - both
		r.check("clash: beams never pass through (%d, %d, %d)" % spec, worst < 0.5, true)
		r.check("clash: beams touch (%d, %d, %d)" % spec, absf(gap_at_meet) < 0.5, true)

func test_beams_fire_on_release(r) -> void:
	var sim = H.sim_at(150.0, 750.0)
	for f in sim.fighters:
		f.ki = 90.0
	H.run(sim, ["ki"], ["ki"], 60)
	H.run(sim, [], [], 2)
	r.check("clash: both beams are out right after release",
		[sim.fighters[0].move, sim.fighters[1].move, Clash.reach(sim, 0) > 0.0], ["kame_fire", "kame_fire", true])

func test_even_clash_hurts_nobody(r) -> void:
	var out := _duel(80.0, 80.0)
	r.check("clash: equal ki and charge is a draw", [out.clashed, out.hp], [true, [100, 100]])
	r.check("clash: a draw throws both back", [out.sim.fighters[0].vx < 0.0, out.sim.fighters[1].vx > 0.0], [true, true])

func test_close_clash_makes_room(r) -> void:
	var out := _duel(90.0, 50.0, 60, 60, 200.0)
	var f: Array = out.sim.fighters
	r.check("clash: close fighters are moved apart, on stage", f[1].x - f[0].x > 400.0 and f[0].x >= out.sim.LEFT + 25.0, true)

func test_single_beam_does_not_clash(r) -> void:
	var out := _duel(90.0, 90.0, 60, 0)
	r.check("clash: one beam alone just hits", [out.clashed, out.hp[1] < 100], [false, true])

func test_clash_can_knock_out(r) -> void:
	var sim = H.sim_at(150.0, 750.0)
	sim.fighters[0].ki = 90.0
	sim.fighters[1].ki = 50.0
	sim.fighters[1].hp = 5
	for i in 330:
		var keys := ["ki"] if i < 60 else []
		sim.step([H.inp(keys), H.inp(keys)])
	r.check("clash: can end the match", sim.winner, "Blue wins")
