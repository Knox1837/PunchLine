extends RefCounted
## Air combos: state and limits, the six moves, the variety rule and the CPU.

const H := preload("res://tests/helpers.gd")
const Air := preload("res://scripts/sim/air.gd")
const Sim := preload("res://scripts/sim.gd")

## Blue in the air chasing a launched Red, both 100 up and in reach.
static func juggle_sim(kit := "brawler", stage := "arena"):
	var sim = Sim.new(stage, [kit, "brawler"])
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	a.x = 400.0
	b.x = 460.0
	a.y = 100.0
	b.y = 100.0
	a.state = "air"
	a.chasing = true
	b.state = "launched"
	return sim

## Press keys for one tick, then step until something lands (or n ticks pass).
static func strike(sim, keys: Array, n := 30) -> String:
	var idle := H.inp([])
	sim.step([H.inp(keys), idle])
	for i in n:
		for ev in sim.events:
			if ev.type == "hit":
				return ev.move
		sim.step([idle, idle])
	return ""

func test_damage_falls_and_full_combo_is_about_35(r) -> void:
	var total := 8   # the uppercut that launched
	for n in 16:
		total += Air.damage([4, 6, 6, 5][n % 4], n)
	r.check("air: a full melee combo takes about 35 (got %d)" % total, total >= 28 and total <= 40, true)
	r.check("air: damage never falls to nothing", Air.damage(4.0, 40), 1)

func test_more_than_three_juggle_hits(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	var landed := 0
	for i in 5:
		var before: int = red.hp
		sim.power_hit(sim.fighters[0], red, 1, Vector2.ZERO, 0.0)
		if red.hp < before:
			landed += 1
	r.check("air: five hits in a row all land", landed, 5)
	r.check("air: a powered hit keeps the foe up", red.state, "launched")

func test_seventh_hit_does_not_knock_away_in_air(r) -> void:
	var sim = juggle_sim()
	sim.fighters[1].chain_hits = 6
	strike(sim, ["punch"])
	r.check("air: the string cap does not knock away", sim.fighters[1].knocked_away, false)

func test_time_limit_spikes(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	red.air_ticks = Air.LIMIT
	var move := strike(sim, ["punch"])
	r.check("air: the hit past the limit lands", move, "air_punch")
	r.check("air: it spikes the foe", [red.knocked_away, red.vy < 0.0], [true, true])
	r.check("air: and ends the air combo", red.air_combo, false)
	H.idle(sim, 60)
	r.check("air: the foe ends up knocked down", red.state in ["down", "getup", "normal"], true)

func test_no_early_recovery_inside_air_combo(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	red.y = 200.0
	H.idle(sim, 1)
	for i in 12:
		sim.step([H.inp([]), H.inp(["jump"] if i % 2 == 0 else [])])
	r.check("air: jump does not flip out mid-combo", red.state, "launched")

func test_breaker_and_knockdown_clear_the_combo(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	strike(sim, ["punch"])
	r.check("air: a juggle hit starts the air combo", [red.air_combo, red.air_n], [true, 1])
	red.ki = 100.0
	for i in 20:
		H.idle(sim, 1)
	red.state = "launched"
	red.air_combo = true
	H.tap(sim, 1, "ki")
	r.check("air: the breaker clears it", [red.air_combo, red.air_n], [false, 0])
	sim = juggle_sim()
	red = sim.fighters[1]
	strike(sim, ["punch"])
	H.idle(sim, 200)
	r.check("air: landing clears it", [red.air_combo, red.air_n, red.air_ticks], [false, 0, 0])

func test_throw_still_cannot_be_juggled(r) -> void:
	var sim = H.sim_at(400.0, 450.0)
	var red = sim.fighters[1]
	H.run(sim, ["punch", "kick"], [], 1)
	for i in 40:
		H.idle(sim, 1)
		if red.state == "launched":
			break
	var before: int = red.hp
	sim.power_hit(sim.fighters[0], red, 1, Vector2.ZERO, 0.0)
	r.check("air: a thrown foe was launched", red.juggle, 3)
	red.x = sim.fighters[0].x + 50.0
	red.y = 20.0
	sim.fighters[0].start_move("jab")
	H.idle(sim, 20)
	r.check("air: a melee hit cannot juggle a throw", red.hp, before - 1)

func test_meter_stops_after_four_air_hits(r) -> void:
	var sim = juggle_sim()
	var blue = sim.fighters[0]
	sim.fighters[1].air_combo = true
	sim.fighters[1].air_n = 5
	var before: float = blue.ki
	var move := strike(sim, ["punch"])
	r.check("air: the late hit lands", move, "air_punch")
	r.check("air: but builds no Ki", blue.ki, before)
