extends RefCounted
## Task 2: combo strings, launches, juggles, knockdown, combo counter, air kick.

const H := preload("res://tests/helpers.gd")

func test_ppp_sequence(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var moves := []
	var red_launched := false
	for i in 120:
		var key := ""
		if i == 0 or i == 3 or i == 8:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and (moves.size() == 0 or moves[-1] != m):
			moves.append(m)
		for ev in sim.events:
			if ev.type == "hit" and ev.move == "uppercut":
				red_launched = sim.fighters[1].state == "launched"
	r.check("ppp: distinct moves are jab, cross, uppercut", moves, ["jab", "cross", "uppercut"])
	r.check("ppp: red launched after uppercut", red_launched, true)
	r.check("ppp: blue combo == 3", sim.fighters[0].combo, 3)

func test_ppk_roundhouse_launches_far(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var launch_tick := -1
	var red_x_at_40 := 0.0
	for i in 120:
		var key := ""
		if i == 0 or i == 3:
			key = "punch"
		elif i == 10:
			key = "kick"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		for ev in sim.events:
			if ev.type == "hit" and ev.move == "roundhouse":
				launch_tick = i
		if launch_tick >= 0 and i == launch_tick + 40:
			red_x_at_40 = sim.fighters[1].x
	r.check("ppk: roundhouse launches red far", red_x_at_40 >= 560.0, true)

func test_pk_sweep_knocks_down(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var down_reached := false
	for i in 80:
		var key := ""
		if i == 0:
			key = "punch"
		elif i == 3:
			key = "kick"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		if sim.fighters[1].state == "down":
			down_reached = true
	r.check("pk: sweep knocks red down within 80 ticks", down_reached, true)

func test_kkk_axe_slams(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var bounced := false
	var down_within_40 := false
	var axe_tick := -1
	for i in 100:
		var key := ""
		if i == 0 or i == 3 or i == 13:
			key = "kick"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		for ev in sim.events:
			if ev.type == "hit" and ev.move == "axe":
				axe_tick = i
		if sim.fighters[1].bounced:
			bounced = true
		if axe_tick >= 0 and i - axe_tick <= 40 and sim.fighters[1].state == "down":
			down_within_40 = true
	r.check("kkk: red bounced on the axe slam", bounced, true)
	r.check("kkk: red down within 40 ticks of axe", down_within_40, true)

func test_kp_branches_into_cross(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var moves := []
	for i in 80:
		var key := ""
		if i == 0:
			key = "kick"
		elif i == 3:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and (moves.size() == 0 or moves[-1] != m):
			moves.append(m)
	r.check("kp: kick then cross", moves, ["kick", "cross"])

func test_late_press_starts_new_string(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var moves := []
	var jab_done := false
	var prev := ""
	for i in 100:
		var key := ""
		if i == 0:
			key = "punch"
		elif i == 30:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		var m: String = sim.fighters[0].move
		if m == "jab":
			jab_done = true
		# Compare with the last tick, so a second jab after a gap is counted.
		if m != "" and m != prev:
			moves.append(m)
		prev = m
	r.check("late press: a jab was thrown", jab_done, true)
	# The second press (after blue is normal again) must start a fresh jab, not cross.
	var second := ""
	var seen_jab := false
	for m in moves:
		if m == "jab":
			if seen_jab:
				second = m
				break
			seen_jab = true
	r.check("late press: second string starts with jab (not cross)", second, "jab")

func test_early_press_is_buffered(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var moves := []
	for i in 60:
		var key := ""
		if i == 0 or i == 2:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and (moves.size() == 0 or moves[-1] != m):
			moves.append(m)
	r.check("early press: cross still happens", moves.has("cross"), true)

func test_combo_counts_only_in_hitstun(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	for i in 120:
		var key := ""
		if i == 0 or i == 60:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
	r.check("combo: separate jabs 60 apart -> combo == 1", sim.fighters[0].combo, 1)

func test_damage_scaling(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	sim.fighters[0].combo = 4
	sim.fighters[1].state = "hitstun"
	sim.fighters[1].stun = 18
	H.tap(sim, 0, "punch")
	H.idle(sim, 10)
	r.check("combo 5 jab does 3 damage (scaled)", sim.fighters[1].hp, 97)
	r.check("combo reached 5", sim.fighters[0].combo, 5)

func test_juggle_cap(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var hp_after_uppercut := 0
	var juggle_hits := 0
	var last_hp := 100
	for i in 120:
		var key := ""
		if i == 0:
			key = "punch"
		# After uppercut launches, keep jabbing while red is airborne.
		if sim.fighters[1].state == "launched" and i > 5:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		for ev in sim.events:
			if ev.type == "hit" and ev.move == "uppercut":
				hp_after_uppercut = sim.fighters[1].hp
		if sim.fighters[1].hp < last_hp:
			juggle_hits += 1
			last_hp = sim.fighters[1].hp
	r.check("juggle: uppercut connects", hp_after_uppercut < 100, true)
	r.check("juggle: at most 3 juggle hits register", juggle_hits <= 4, true)  # uppercut + <=3 juggles

func test_down_is_invulnerable(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	# Knock red down with sweep.
	for i in 60:
		var key := ""
		if i == 0:
			key = "punch"
		elif i == 3:
			key = "kick"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
		if sim.fighters[1].state == "down":
			break
	var hp_down: int = sim.fighters[1].hp
	# While red is down, a blue jab in range must do no damage.
	for i in 20:
		if sim.fighters[1].state != "down":
			break
		sim.step([H.inp(["punch"]), H.inp([])])
	r.check("down: jab does no damage while down", sim.fighters[1].hp, hp_down)

func test_air_kick_hits_jumping_foe(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	# Both jump; blue air-kicks red while airborne.
	for i in 40:
		var k0 := ""
		var k1 := ""
		if i == 0:
			k0 = "jump"
			k1 = "jump"
		elif i == 5:
			k0 = "kick"
		sim.step([H.inp([k0]) if k0 != "" else H.inp([]), H.inp([k1]) if k1 != "" else H.inp([])])
	r.check("air kick: red hp 94", sim.fighters[1].hp, 94)

func test_ppp_connects_in_corner(r) -> void:
	var sim = H.sim_at(800.0, 860.0)
	for i in 60:
		var key := ""
		if i == 0 or i == 3 or i == 6:
			key = "punch"
		sim.step([H.inp([key]) if key != "" else H.inp([]), H.inp([])])
	r.check("corner: ppp does 4+5+8=83 hp", sim.fighters[1].hp, 83)
