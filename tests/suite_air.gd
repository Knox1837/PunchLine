extends RefCounted
## Air combos: state and limits, the six moves, the variety rule and the CPU.

const H := preload("res://tests/helpers.gd")
const Air := preload("res://scripts/sim/air.gd")
const Sim := preload("res://scripts/sim/sim.gd")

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

## As strike, but directions stay held until the hit, as a player would hold them.
static func air_hit(sim, keys: Array, n := 40) -> String:
	var held := H.inp(keys.filter(func(k): return k in ["left", "right"]))
	sim.step([H.inp(keys), H.inp([])])
	for i in n:
		for ev in sim.events:
			if ev.type == "hit":
				return ev.move
		sim.step([held, H.inp([])])
	return ""

func test_directions_pick_air_moves(r) -> void:
	var table := [[["punch"], "air_punch", "air_slash"], [["kick"], "air_kick", "air_kick"],
		[["right", "punch"], "air_rush", "air_lunge"], [["right", "kick"], "air_spin", "air_spin"],
		[["left", "kick"], "air_flip", "air_flip"], [["left", "punch"], "air_slam", "air_cleave"]]
	for row in table:
		var got := []
		for kit in ["brawler", "ninja"]:
			var sim = juggle_sim(kit)
			sim.step([H.inp(row[0]), H.inp([])])
			got.append(sim.fighters[0].move)
		r.check("air: %s" % [row[0]], got, [row[1], row[2]])

func test_air_hit_cancels_into_another(r) -> void:
	var sim = juggle_sim()
	air_hit(sim, ["punch"])
	sim.step([H.inp(["kick"]), H.inp([])])
	H.idle(sim, 5)
	r.check("air: a landed punch cancels into a kick", sim.fighters[0].move, "air_kick")

func test_landed_hit_allows_another_and_whiff_does_not(r) -> void:
	var sim = juggle_sim()
	air_hit(sim, ["punch"])
	H.idle(sim, 25)
	sim.step([H.inp(["punch"]), H.inp([])])
	r.check("air: after a hit, attack again", sim.fighters[0].move, "air_punch")
	sim = juggle_sim()
	sim.fighters[1].x = 900.0
	sim.fighters[0].y = 250.0
	sim.step([H.inp(["punch"]), H.inp([])])
	H.idle(sim, 18)
	sim.step([H.inp(["kick"]), H.inp([])])
	r.check("air: after a whiff, nothing", [sim.fighters[0].y > 0.0, sim.fighters[0].move], [true, ""])

func test_six_hit_chain_stays_airborne(r) -> void:
	var sim = juggle_sim()
	var got := []
	for keys in [["punch"], ["kick"], ["right", "punch"], ["right", "kick"], ["punch"], ["kick"]]:
		got.append(air_hit(sim, keys))
	r.check("air: six hits in one flight", got, ["air_punch", "air_kick", "air_rush", "air_spin", "air_punch", "air_kick"])
	r.check("air: both still up", [sim.fighters[0].y > 0.0, sim.fighters[1].y > 0.0], [true, true])

func test_slam_knocks_down_and_ends(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	air_hit(sim, ["left", "punch"])
	var hp: int = red.hp
	r.check("air: the slam ends the combo", [red.knocked_away, red.air_combo], [true, false])
	sim.power_hit(sim.fighters[0], red, 5, Vector2.ZERO, 0.0)
	r.check("air: nothing follows it", red.hp, hp)
	H.idle(sim, 40)
	r.check("air: it ends on the floor", red.state, "down")

func test_air_trade_hits_both(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.state = "air"
	red.face = -1
	var both := H.inp(["punch"])
	sim.step([both, both])
	H.idle(sim, 20)
	r.check("air: a trade hurts both", [sim.fighters[0].hp < 100, red.hp < 100], [true, true])
	H.idle(sim, 120)
	r.check("air: and both recover", [sim.fighters[0].state, red.state], ["normal", "normal"])

func test_wall_and_moon_stay_together(r) -> void:
	for stage in ["arena", "moon"]:
		var sim = juggle_sim("brawler", stage)
		var a = sim.fighters[0]
		var b = sim.fighters[1]
		a.x = Sim.WIDTH - 120.0
		b.x = Sim.WIDTH - 60.0
		var landed := 0
		for keys in [["punch"], ["left", "kick"], ["right", "punch"], ["left", "kick"]]:
			landed += 1 if air_hit(sim, keys) != "" else 0
		r.check("air %s: four hits at the wall" % stage, landed, 4)
		r.check("air %s: together and on screen" % stage, [absf(a.x - b.x) < 100.0, a.y <= 400.0, b.y <= 400.0], [true, true, true])

func test_cyclone_once_per_jump(r) -> void:
	var sim = juggle_sim("volt")
	var a = sim.fighters[0]
	a.ki = 90.0
	a.y = 250.0
	sim.fighters[1].x = 900.0
	H.tap(sim, 0, "ki")
	r.check("air: cyclone", a.move, "volt_cyclone")
	H.idle(sim, 25)
	a.air_used = false
	a.y = 200.0
	a.state = "air"
	H.tap(sim, 0, "ki")
	r.check("air: only once until landing", a.move, "")

func test_direction_pressed_during_hit_pause_counts(r) -> void:
	var sim = juggle_sim()
	air_hit(sim, ["punch"])
	r.check("air: the hit pauses the fight", sim.freeze > 0, true)
	sim.step([H.inp(["left", "punch"]), H.inp([])])
	H.idle(sim, 6)
	r.check("air: a quick away+punch in the pause is still the slam", sim.fighters[0].move, "air_slam")

static func stales(sim) -> int:
	return sim.events.filter(func(e): return e.type == "stale").size()

## Red high up, with blue's punch, kick, punch landed: the third is a repeat.
static func repeat_sim(before_third := []):
	var sim = juggle_sim()
	sim.fighters[0].y = 180.0
	sim.fighters[1].y = 180.0
	air_hit(sim, ["punch"])
	air_hit(sim, ["kick"])
	for keys in before_third:
		H.idle(sim, sim.freeze)
		sim.step([H.inp([]), H.inp(keys)])
	air_hit(sim, ["punch"])
	return sim

static func escape(sim) -> void:
	sim.step([H.inp([]), H.inp(["jump"])])
	H.idle(sim, sim.freeze + 1)

func test_repeat_within_three_is_stale(r) -> void:
	var sim = repeat_sim()
	r.check("stale: punch, kick, punch flags the third", stales(sim), 1)
	r.check("stale: and pauses the fight", sim.freeze, Air.STALE_STOP)

func test_cycle_of_four_never_stale(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	var seen := 0
	for n in 8:
		Air.register(sim, red, ["air_punch", "air_kick", "air_rush", "air_spin"][n % 4], n)
		seen = stales(sim)
	r.check("stale: four moves in turn stay fresh", seen, 0)

func test_multi_hit_counts_once(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	for n in 3:
		Air.register(sim, red, "volt_cyclone", 7)
	r.check("stale: one move however often it hits", [stales(sim), red.air_recent.size()], [0, 1])

func test_tap_in_the_pause_escapes(r) -> void:
	var sim = repeat_sim()
	escape(sim)
	var red = sim.fighters[1]
	r.check("stale: a tap flips out", [red.state, red.air_combo], ["air", false])

func test_early_press_locks_out(r) -> void:
	var sim = repeat_sim([["jump"]])
	var red = sim.fighters[1]
	escape(sim)
	r.check("stale: mashing loses the chance", red.state, "launched")
	H.idle(sim, Air.STALE_WINDOW)
	air_hit(sim, ["kick"])
	escape(sim)
	r.check("stale: but only that one", red.state, "air")

func test_held_jump_does_not_escape(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	red.held = H.inp(["jump"])
	red.stale_ttl = Air.STALE_WINDOW
	sim.step([H.inp([]), H.inp(["jump"])])
	r.check("stale: a held key is not a tap", red.state, "launched")

func test_late_press_does_not_escape(r) -> void:
	var sim = repeat_sim()
	H.idle(sim, sim.freeze + 10)
	escape(sim)
	r.check("stale: too late", sim.fighters[1].air_combo, true)

func test_projectile_keeps_its_own_move(r) -> void:
	var sim = H.sim_at(100.0, 800.0)
	H.tap(sim, 0, "ki")
	H.idle(sim, 10)
	r.check("stale: a shot remembers its move", sim.projectiles.map(func(p): return p.get("src", "")), ["blast"])
	sim.fighters[0].start_move("jab")
	var red = sim.fighters[1]
	red.state = "launched"
	red.y = 40.0
	sim.projectiles[0].x = red.x - 12.0
	H.idle(sim, 1)
	r.check("stale: and counts as that move", red.air_recent, ["blast"] as Array[String])

func test_thrown_kunai_keeps_the_juggle(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	sim.thrown.append({"kind": "kunai", "x": red.x - 16.0, "y": red.y + 70.0, "vx": 16.0, "owner": 0, "dmg": 7, "chip": 1, "src": "kunai_throw", "use": 50})
	H.idle(sim, 1)
	r.check("stale: a thrown blade keeps them up and counts", [red.state, red.air_recent], ["launched", ["kunai_throw"] as Array[String]])

const AI := preload("res://scripts/ai/ai.gd")

func test_cpu_hard_varies_air_moves(r) -> void:
	seed(1)
	var seen := {}
	for n in 20:
		var sim = juggle_sim()
		var bot = AI.new()
		bot.level = "hard"
		for i in 100:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
			for ev in sim.events:
				if ev.type == "hit":
					seen[ev.move] = true
	r.check("cpu: hard uses four or more air moves (got %d)" % seen.size(), seen.size() >= 4, true)

static func escapes(level: String) -> int:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	var bot = AI.new()
	bot.level = level
	var taps := 0
	for n in 200:
		red.stale_ttl = Air.STALE_WINDOW
		for i in Air.STALE_WINDOW:
			if bot.read(red, sim.fighters[0], sim).jump:
				taps += 1
		red.stale_ttl = 0
		bot.read(red, sim.fighters[0], sim)
	return taps

func test_cpu_escapes_stale_by_level(r) -> void:
	seed(1)
	var easy := escapes("easy")
	var hard := escapes("hard")
	r.check("cpu: hard escapes more than easy (%d, %d)" % [hard, easy], [easy > 0, hard > easy * 2, hard <= 200], [true, true, true])

func test_cpu_does_not_mash_when_juggled(r) -> void:
	seed(1)
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.air_combo = true
	var bot = AI.new()
	bot.level = "hard"
	var taps := 0
	for i in 300:
		if bot.read(red, sim.fighters[0], sim).jump:
			taps += 1
	r.check("cpu: no jumping mid-combo without a repeat", taps, 0)

const Sfx := preload("res://scripts/audio/sfx.gd")

func test_stale_has_a_cue(r) -> void:
	var sim = juggle_sim()
	sim.events.append({"type": "stale", "i": 1, "locked": false})
	var sfx = Sfx.new()
	r.check("air: a repeat can be heard", sfx.cues(sim).has("parry"), true)
	sfx.free()

func test_air_rush_lands_from_near_and_far(r) -> void:
	for kit in ["brawler", "ninja"]:
		var missed := []
		for gap in [25.0, 40.0, 55.0, 70.0, 100.0]:
			var sim = juggle_sim(kit)
			sim.fighters[1].x = sim.fighters[0].x + gap
			if air_hit(sim, ["right", "punch"]) == "":
				missed.append(gap)
		r.check("air: the %s's rush does not fly past" % kit, missed, [])

func test_air_to_air_gets_no_juggle(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.state = "air"
	var got := []
	for keys in [["punch"], ["kick"], ["right", "punch"]]:
		got.append(air_hit(sim, keys, 25))
	r.check("air: a foe who was not launched gets only punch, kick", got, ["air_punch", "air_kick", ""])
	r.check("air: and is in no air combo", red.air_combo, false)

func test_powers_and_blades_do_not_juggle_a_throw(r) -> void:
	var sim = juggle_sim()
	var red = sim.fighters[1]
	red.juggle = 3
	sim.power_hit(sim.fighters[0], red, 5, Vector2.ZERO, 0.0)
	r.check("air: a power on a thrown foe starts no air combo", red.air_combo, false)
	sim = juggle_sim()
	red = sim.fighters[1]
	red.juggle = 3
	sim.thrown.append({"kind": "kunai", "x": red.x - 16.0, "y": red.y + 70.0, "vx": 16.0, "owner": 0, "dmg": 7, "chip": 1})
	H.idle(sim, 1)
	r.check("air: nor does a blade", [red.hp, red.air_combo], [93, false])

func test_online_version_moved_on(r) -> void:
	r.check("air: old copies are turned away online", preload("res://scripts/net/net.gd").PROTOCOL, 6)

func test_kicker_air_moves_are_all_kicks(r) -> void:
	var got := []
	var kicks := []
	for keys in [["punch"], ["kick"], ["right", "punch"], ["right", "kick"], ["left", "kick"], ["left", "punch"]]:
		var sim = juggle_sim("kicker")
		sim.step([H.inp(keys), H.inp([])])
		got.append(sim.fighters[0].move)
		kicks.append(Moves.MOVES[sim.fighters[0].move].limb.begins_with("f"))
	r.check("kicker: six air moves", got, ["bicycle", "pinwheel", "knee_drive", "air_spin", "air_flip", "air_heel"])
	r.check("kicker: every one a kick", kicks, [true, true, true, true, true, true])

func test_kicker_heel_ends_the_combo(r) -> void:
	var sim = juggle_sim("kicker")
	air_hit(sim, ["left", "punch"])
	var red = sim.fighters[1]
	r.check("kicker: the air heel is a slam", [red.knocked_away, red.air_combo], [true, false])

func test_kicker_dives_are_not_cancelled(r) -> void:
	var sim = juggle_sim("kicker")
	var blue = sim.fighters[0]
	blue.ki = 100.0
	blue.y = 130.0
	sim.fighters[1].x = 500.0
	sim.fighters[1].y = 150.0
	r.check("kicker: Ki in the air dives", [air_hit(sim, ["ki"]), blue.move], ["guillotine", "guillotine"])
	H.tap(sim, 0, "punch")
	H.idle(sim, sim.freeze + 2)
	r.check("kicker: and the dive is not cut short", blue.move in ["bicycle", "knee_drive"], false)

func test_eclipse_leaves_no_air_combo(r) -> void:
	var sim = juggle_sim("kicker")
	var red = sim.fighters[1]
	red.air_combo = true
	red.air_n = 3
	Eclipse._release(sim.fighters[0], red, 400.0)
	r.check("kicker: the finisher ends the juggle", [red.air_combo, red.air_n], [false, 0])

const Moves := preload("res://scripts/sim/moves.gd")
const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")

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
	r.check("air: a thrown foe was launched", red.juggle, 3)
	red.x = sim.fighters[0].x + 50.0
	red.y = 20.0
	sim.fighters[0].start_move("jab")
	H.idle(sim, 20)
	r.check("air: a melee hit cannot juggle a throw", red.hp, before)

func test_meter_stops_after_four_air_hits(r) -> void:
	var sim = juggle_sim()
	var blue = sim.fighters[0]
	sim.fighters[1].air_combo = true
	sim.fighters[1].air_n = 5
	var before: float = blue.ki
	var move := strike(sim, ["punch"])
	r.check("air: the late hit lands", move, "air_punch")
	r.check("air: but builds no Ki", blue.ki, before)
