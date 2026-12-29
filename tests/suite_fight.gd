extends RefCounted
## Fight flow: falling, escaping pressure and the two-player tools.

const H := preload("res://tests/helpers.gd")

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
