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
