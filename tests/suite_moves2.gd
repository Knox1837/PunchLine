extends RefCounted
## Air recovery, the perfect parry, overdrive and the two eye beams.

const H := preload("res://tests/helpers.gd")

## Red, launched from the floor by a power.
func _launched():
	var sim = H.sim_at(300.0, 500.0)
	sim.power_hit(sim.fighters[0], sim.fighters[1], 5, Vector2(3, 12), 0.0)
	H.idle(sim, 8)   # sit out the hit-stop
	return sim

func test_a_tap_recovers_from_a_launch(r) -> void:
	var sim = _launched()
	H.tap(sim, 1, "jump")
	H.idle(sim, 12)
	r.check("recover: a tapped jump flips out", sim.fighters[1].state, "air")

func test_no_tap_no_recovery(r) -> void:
	var sim = _launched()
	H.idle(sim, 14)
	r.check("recover: without it the launch carries on", sim.fighters[1].state, "launched")

func test_a_late_tap_does_nothing(r) -> void:
	var sim = _launched()
	H.idle(sim, 20)
	H.tap(sim, 1, "jump")
	r.check("recover: too late", sim.fighters[1].state, "launched")

func test_no_recovery_from_the_hit_cap(r) -> void:
	var sim = _launched()
	sim.fighters[1].knocked_away = true
	H.tap(sim, 1, "jump")
	H.idle(sim, 12)
	r.check("recover: not out of a knock-away", sim.fighters[1].state, "launched")

## Blue jabs; Red presses block `early` ticks before the fist lands.
func _parry(early: int):
	var sim = H.sim_at(400.0, 460.0)
	H.run(sim, ["punch"], [], 1)
	H.idle(sim, 6 - early)
	H.run(sim, [], ["block"], early + 1)
	return sim

func test_a_late_press_is_a_perfect_parry(r) -> void:
	var red = _parry(1).fighters[1]
	r.check("parry: perfect pays extra Ki and a dash", [red.ki, red.free_dash > 0], [55.0, true])

func test_an_early_press_is_an_ordinary_parry(r) -> void:
	var red = _parry(5).fighters[1]
	r.check("parry: ordinary pays the usual Ki only", [red.ki, red.free_dash], [35.0, 0])

func test_one_tap_dashes_after_a_perfect_parry(r) -> void:
	var sim = _parry(1)
	H.idle(sim, 10)
	H.run(sim, [], ["left"], 1)
	r.check("parry: a single tap dashes", sim.fighters[1].state, "dash")

func test_low_health_starts_overdrive_once(r) -> void:
	var sim = H.sim_at(200.0, 700.0)
	var blue = sim.fighters[0]
	blue.hp = 30
	H.idle(sim, 1)
	r.check("overdrive: starts at low health", [blue.overdrive, blue.speed() > 1.0], [300, true])
	H.idle(sim, 300)
	H.idle(sim, 5)
	r.check("overdrive: runs out and does not come back", [blue.overdrive, blue.speed()], [0, 1.0])

func test_overdrive_halves_ki_costs(r) -> void:
	var sim = H.sim_at(200.0, 700.0)
	var blue = sim.fighters[0]
	blue.hp = 20
	blue.ki = 40.0
	H.idle(sim, 1)
	H.tap(sim, 0, "ki")
	r.check("overdrive: a blast costs half", blue.ki, 32.5)

func _lasering(ki: float):
	var sim = H.sim_at(250.0, 650.0)
	sim.fighters[0].ki = ki
	H.run(sim, ["jump", "ki"], [], 20)
	return sim

func test_the_laser_lasts_while_held(r) -> void:
	var sim = _lasering(80.0)
	H.run(sim, ["jump", "ki"], [], 40)
	var blue = sim.fighters[0]
	r.check("laser: still firing, burning Ki, hurting", [blue.move, blue.ki < 65.0, sim.fighters[1].hp < 100], ["laser", true, true])
	H.idle(sim, 10)
	r.check("laser: stops when the keys are let go", blue.move, "")

func test_the_laser_stops_when_ki_runs_out(r) -> void:
	var sim = _lasering(20.0)
	H.run(sim, ["jump", "ki"], [], 80)
	r.check("laser: an empty meter ends it", [sim.fighters[0].move, sim.fighters[0].ki], ["", 0.0])

func test_the_laser_gives_no_ki_back(r) -> void:
	var sim = _lasering(60.0)
	var before: float = sim.fighters[0].ki
	H.run(sim, ["jump", "ki"], [], 30)
	r.check("laser: it cannot feed itself", sim.fighters[0].ki < before, true)

const Powers := preload("res://scripts/sim/powers.gd")

func _erupt(x0: float, x1: float):
	var sim = H.sim_at(x0, x1)
	sim.fighters[0].ki = 100.0
	H.run(sim, ["jump", "ki"], [], 1)
	return sim

func test_a_full_meter_turns_the_laser_into_a_volcano(r) -> void:
	var sim = _erupt(200.0, 650.0)
	r.check("volcano: a cutscene and all the Ki", [sim.fighters[0].move, sim.cine.is_empty(), sim.fighters[0].ki], ["volcano", false, 0.0])
	var at: int = sim.fighters[0].t
	H.idle(sim, Powers.VOLCANO_CUT)
	r.check("volcano: the fight waits for the cutscene", [sim.fighters[0].t, sim.cine.is_empty()], [at, true])
	H.idle(sim, 60)
	r.check("volcano: then it burns the far side", sim.fighters[1].hp, 100 - Powers.VOLCANO_DMG)

func test_close_in_is_out_of_the_volcanos_way(r) -> void:
	var sim = _erupt(400.0, 450.0)
	H.idle(sim, Powers.VOLCANO_CUT + 200)
	r.check("volcano: nothing lands under it", [sim.fighters[1].hp, sim.fighters[0].move], [100, ""])

func test_a_block_takes_only_chip_from_the_volcano(r) -> void:
	var sim = _erupt(200.0, 650.0)
	H.run(sim, [], ["block"], Powers.VOLCANO_CUT + 80)
	r.check("volcano: blocked", sim.fighters[1].hp, 100 - int(Powers.VOLCANO_DMG * 0.25))
