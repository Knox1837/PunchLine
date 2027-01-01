extends RefCounted
## Lava geyser: schedule, telegraph, damage, fairness, and the CPU stepping clear.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Hazards := preload("res://scripts/sim/hazards.gd")

## A volcano match with the fighters at the given spots, run until the first warning.
func _warned(x0: float, x1: float):
	var sim = Sim.new("volcano")
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	for i in 1000:
		H.idle(sim, 1)
		if not sim.hazard.is_empty():
			return sim
	return sim

func test_other_stages_have_no_hazard(r) -> void:
	for id in ["arena", "moon", "ice"]:
		var sim = Sim.new(id)
		var seen := false
		for i in 2000:
			H.idle(sim, 1)
			seen = seen or not sim.hazard.is_empty()
		r.check("%s never has a geyser" % id, seen, false)

func test_first_geyser_warns_on_schedule(r) -> void:
	var sim = _warned(50.0, 850.0)
	r.check("first warning tick", sim.tick, 420)
	r.check("first geyser x", sim.hazard.x, Hazards.SPOTS[0])
	r.check("warning is announced", sim.events.any(func(ev): return ev.type == "hazard_warn"), true)

## The quiet before each of the first n geysers of an undisturbed match.
func _quiets(n: int) -> Array:
	var sim = Sim.new("volcano")
	sim.fighters[0].x = 50.0
	sim.fighters[1].x = 850.0
	var out := []
	var free_at := 0   # tick the last geyser ended on
	while out.size() < n and sim.tick < 20000:
		H.idle(sim, 1)
		if sim.events.any(func(ev): return ev.type == "hazard_warn"):
			out.append(sim.tick - free_at)
			free_at = sim.tick + Hazards.WARN + Hazards.ACTIVE
	return out

func test_geysers_come_faster_as_the_match_goes_on(r) -> void:
	var st: Dictionary = Sim.new("volcano").stage
	var quiets := _quiets(8)
	var want := range(8).map(func(n): return maxi(st.hazard_min, st.hazard_interval - st.hazard_step * n))
	r.check("each quiet is shorter by the stage's step, down to its floor", quiets, want)
	r.check("the second and third geysers already come sooner", quiets[0] > quiets[1] and quiets[1] > quiets[2], true)
	r.check("the pace settles at the floor", quiets[-1], st.hazard_min)
	r.check("the floor leaves time to move between geysers", st.hazard_min >= 60, true)

func test_reset_slows_the_geysers_again(r) -> void:
	var sim = Sim.new("volcano")
	H.idle(sim, 3000)
	sim.reset()
	r.check("the first quiet is back to full length", Hazards.quiet(sim), 420)

func test_warning_does_no_damage(r) -> void:
	var sim = _warned(450.0, 850.0)
	H.idle(sim, Hazards.WARN - 1)
	r.check("still warning", Hazards.erupting(sim.hazard), false)
	r.check("no damage while it warns", sim.fighters[0].hp, 100)

func test_eruption_burns_and_launches_once(r) -> void:
	var sim = _warned(450.0, 850.0)
	H.idle(sim, Hazards.WARN)
	r.check("eruption burns", sim.fighters[0].hp, 100 - Hazards.DMG)
	r.check("eruption launches", sim.fighters[0].state, "launched")
	r.check("fighter outside is unharmed", sim.fighters[1].hp, 100)
	H.idle(sim, Hazards.ACTIVE + 60)
	r.check("one eruption burns only once", sim.fighters[0].hp, 100 - Hazards.DMG)

func test_eruption_is_fair_to_both(r) -> void:
	var sim = _warned(430.0, 470.0)
	H.idle(sim, Hazards.WARN)
	r.check("blue burned", sim.fighters[0].hp, 100 - Hazards.DMG)
	r.check("red burned", sim.fighters[1].hp, 100 - Hazards.DMG)
	r.check("blue thrown left", sim.fighters[0].vx < 0.0, true)
	r.check("red thrown right", sim.fighters[1].vx > 0.0, true)

func test_block_does_not_stop_lava(r) -> void:
	var sim = _warned(450.0, 850.0)
	H.run(sim, ["block"], [], Hazards.WARN)
	r.check("blocking fighter still burned", sim.fighters[0].hp, 100 - Hazards.DMG)

func test_edge_of_column(r) -> void:
	var sim = _warned(450.0 - Hazards.REACH - 1.0, 450.0 + Hazards.REACH)
	H.idle(sim, Hazards.WARN)
	r.check("just outside is safe", sim.fighters[0].hp, 100)
	r.check("just inside is burned", sim.fighters[1].hp, 100 - Hazards.DMG)

func test_downed_fighter_is_spared(r) -> void:
	var sim = _warned(450.0, 850.0)
	H.idle(sim, Hazards.WARN - 1)
	sim.fighters[0].state = "down"
	sim.fighters[0].t = 0
	H.idle(sim, Hazards.ACTIVE)
	r.check("a knocked-down fighter is not burned", sim.fighters[0].hp, 100)

func test_geyser_ends_and_moves_on(r) -> void:
	var sim = _warned(50.0, 850.0)
	H.idle(sim, Hazards.WARN + Hazards.ACTIVE)
	r.check("geyser is gone", sim.hazard.is_empty(), true)
	for i in 1000:
		H.idle(sim, 1)
		if not sim.hazard.is_empty():
			break
	r.check("next geyser uses the next spot", sim.hazard.x, Hazards.SPOTS[1])

func test_reset_clears_hazard(r) -> void:
	var sim = _warned(50.0, 850.0)
	sim.reset()
	r.check("no geyser after reset", sim.hazard.is_empty(), true)
	r.check("hazard schedule restarts", sim.hazard_timer, 0)

func test_lava_can_ko(r) -> void:
	var sim = _warned(450.0, 850.0)
	sim.fighters[0].hp = 5
	H.idle(sim, Hazards.WARN)
	r.check("lava finishes a weak fighter", sim.winner, "Red wins")

## The CPU fights a passive foe inside the column; it must be out before it erupts.
func test_bot_steps_clear_of_the_geyser(r) -> void:
	for n in 6:
		seed(100 + n)
		var sim = _warned(455.0, 405.0)
		var bot = AI.new()
		for i in Hazards.WARN + Hazards.ACTIVE:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
		r.check("bot dodges the geyser (seed %d)" % n, sim.fighters[0].hp, 100)

func test_eruption_is_heard(r) -> void:
	var sfx = preload("res://scripts/audio/sfx.gd").new()
	var sim = _warned(50.0, 850.0)
	var heard := []
	for i in Hazards.WARN:
		H.idle(sim, 1)
		heard.append_array(sfx.cues(sim))
	sfx.free()
	r.check("sfx: the eruption booms once", heard, ["explosion"])
