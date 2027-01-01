extends RefCounted
## Cinder: speed, air dashes, and fire powers paid for with Heat.

const H := preload("res://tests/helpers.gd")
const Training := preload("res://scripts/game/training.gd")

func _sim(gap := 400.0):
	var sim = H.sim_at(300.0, 300.0 + gap)
	sim.picks[0] = "cinder"
	sim.reset()
	sim.fighters[0].x = 300.0
	sim.fighters[1].x = 300.0 + gap
	return sim

func test_fast_and_starts_cold(t) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	t.check("name, health, heat", [f.kit.name, f.max_hp, f.ki], ["Cinder", 80, 0.0])
	H.run(sim, ["right"], ["left"], 10)
	t.check("outwalks the Brawler", f.x - 300.0 > 700.0 - sim.fighters[1].x, true)

func test_flare_dash_takes_off_from_the_floor(t) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	H.run(sim, ["right", "ki"], [], 1)
	H.idle(sim, 6)
	t.check("airborne and far along", [f.state, f.y > 30.0, f.x > 370.0], ["air", true, true])

func test_two_air_dashes_a_flight(t) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 8)
	H.tap(sim, 0, "ki")
	var height: float = f.y
	var from: float = f.x
	H.idle(sim, 4)
	t.check("dashes level, toward the foe", [f.y == height, f.x > from + 40.0], [true, true])
	H.run(sim, ["left", "ki"], [], 1)
	from = f.x
	H.idle(sim, 3)
	t.check("and again, backwards", f.x < from, true)
	H.idle(sim, 1)
	H.tap(sim, 0, "ki")
	t.check("no third", f.flare <= 6, true)
	H.idle(sim, 90)
	t.check("landing gives them back", [f.state, f.flares], ["normal", 0])

func test_attack_out_of_a_dash(t) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 8)
	H.tap(sim, 0, "ki")
	H.run(sim, ["kick"], [], 1)
	t.check("the kick comes out at once", [f.move, f.flare], ["air_kick", 0])

func test_dash_cancels_an_air_hit(t) -> void:
	var sim = _sim(60.0)
	var f = sim.fighters[0]
	H.run(sim, ["left", "kick"], [], 1)
	for i in 30:
		if f.connected and sim.freeze == 0:
			break
		H.idle(sim, 1)
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 4)
	H.run(sim, ["punch"], [], 1)
	for i in 30:
		if f.connected and sim.freeze == 0:
			break
		H.idle(sim, 1)
	H.run(sim, ["ki"], [], 1)
	t.check("the hit is dashed out of", [f.state, f.flare > 0], ["air", true])

func test_scarf_whip_reaches_and_drags_up(t) -> void:
	var sim = _sim(165.0)
	var red = sim.fighters[1]
	H.run(sim, ["ki"], [], 1)
	H.idle(sim, 25)
	t.check("hit from far off and lifted", [red.hp < red.max_hp, red.y > 0.0, red.x < 465.0], [true, true, true])

func test_fire_pillar_costs_heat(t) -> void:
	var sim = _sim(60.0)
	var f = sim.fighters[0]
	H.run(sim, ["block", "ki"], [], 1)
	t.check("not without heat", f.move, "")
	H.idle(sim, 2)
	f.ki = 50.0
	H.run(sim, ["block", "ki"], [], 1)
	t.check("spent", [f.move, f.ki], ["fire_pillar", 20.0])

func test_comet_dive(t) -> void:
	var sim = _sim(80.0)
	var f = sim.fighters[0]
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 14)
	f.ki = 40.0
	H.run(sim, ["block", "ki"], [], 1)
	t.check("dives", [f.move, f.ki], ["comet", 15.0])
	H.idle(sim, 60)
	t.check("hits and lands free", [sim.fighters[1].hp < 100, f.state], [true, "normal"])

func test_supernova_needs_full_heat(t) -> void:
	var sim = _sim(100.0)
	var f = sim.fighters[0]
	f.ki = 99.0
	H.run(sim, ["left", "ki"], [], 1)
	t.check("not short of full", f.move, "")
	H.idle(sim, 2)
	f.ki = 100.0
	H.run(sim, ["left", "ki"], [], 1)
	t.check("all of it", [f.move, f.ki], ["supernova", 0.0])
	H.idle(sim, 30)
	t.check("a big hit", sim.fighters[1].max_hp - sim.fighters[1].hp >= 20, true)

func test_full_heat_burns(t) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	f.ki = 100.0
	H.idle(sim, 200)
	t.check("health drains", f.hp < f.max_hp, true)
	f.hp = 2
	H.idle(sim, 400)
	t.check("but never to a knockout", [f.hp, sim.winner], [1, ""])

func test_training_dummy_never_burns(t) -> void:
	var sim = _sim()
	sim.picks[1] = "cinder"
	sim.reset()
	var d = Training.new()
	for i in 200:
		sim.step([H.inp([]), H.inp([])])
		d.after(sim)
	t.check("no hits out of nowhere", [d.hits, d.damage], [0, 0])
