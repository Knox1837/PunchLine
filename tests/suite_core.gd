extends RefCounted
## Task 1: sim core — fighter state machine, hit-stop, events, pushbox.

const H := preload("res://tests/helpers.gd")

func test_jab_does_4(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	H.tap(sim, 0, "punch")
	H.idle(sim, 40)
	r.check("jab does 4 damage", sim.fighters[1].hp, 96)

func test_kick_does_6(r) -> void:
	var sim = H.sim_at(400.0, 470.0)
	H.tap(sim, 0, "kick")
	H.idle(sim, 40)
	r.check("kick does 6 damage", sim.fighters[1].hp, 94)

func test_block_chips_1(r) -> void:
	var sim = H.sim_at(400.0, 470.0)
	var none := H.inp([])
	var red := H.inp(["block"])
	var hit_tick := -1
	var st_after := ""
	for i in 40:
		sim.step([H.inp(["kick"]) if i == 0 else none, red])
		if hit_tick < 0:
			for ev in sim.events:
				if ev.type == "hit":
					hit_tick = i
		if hit_tick >= 0 and i == hit_tick + 3:
			st_after = sim.fighters[1].state
	r.check("blocked kick chips 1", sim.fighters[1].hp, 99)
	r.check("block leaves the defender in blockstun", st_after, "blockstun")

func test_parry_negates_hit_and_stuns_attacker(r) -> void:
	var sim = H.sim_at(400.0, 470.0)
	var none := H.inp([])
	var block := H.inp(["block"])
	for i in 40:
		# Defender taps block so the press lands just before the kick connects.
		var red: Dictionary = block if i >= 5 else none
		sim.step([H.inp(["kick"]) if i == 0 else none, red])
		if sim.fighters[0].state == "hitstun":
			break
	r.check("parry takes no damage", sim.fighters[1].hp, 100)
	r.check("parried attacker is stunned", sim.fighters[0].state, "hitstun")
	r.check("parry rewards ki", sim.fighters[1].ki, 35.0)

func test_held_block_does_not_parry_late(r) -> void:
	var sim = H.sim_at(400.0, 470.0)
	var none := H.inp([])
	var block := H.inp(["block"])
	for i in 40:
		sim.step([H.inp(["kick"]) if i == 0 else none, block if i >= 0 else none])
	r.check("early block press is a normal block", sim.fighters[1].hp, 99)

func test_held_punch_hits_once(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	H.run(sim, ["punch"], [], 60)
	r.check("held punch hits once", sim.fighters[1].hp, 96)

func test_winner_declared(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	sim.fighters[1].hp = 0
	sim.step([H.inp([]), H.inp([])])
	r.check("declares a winner", sim.winner, "Blue wins")

func test_simultaneous_ko_is_draw(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	sim.fighters[0].hp = 0
	sim.fighters[1].hp = 0
	sim.step([H.inp([]), H.inp([])])
	r.check("both at 0 hp is a draw", sim.winner, "Draw")

func test_jump_lands(r) -> void:
	var sim = H.sim_at(400.0, 600.0)
	H.tap(sim, 0, "jump")
	H.idle(sim, 4)
	r.check("jump: airborne after the squat", sim.fighters[0].state, "air")
	H.idle(sim, 60)
	r.check("jump: back on the ground", sim.fighters[0].state, "normal")
	r.check("jump: height back to 0", sim.fighters[0].y, 0.0)

func test_hitstop_freezes(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	H.tap(sim, 0, "punch")
	var hit_tick := -1
	for i in 20:
		if hit_tick >= 0:
			break
		sim.step([H.inp([]), H.inp([])])
		for ev in sim.events:
			if ev.type == "hit":
				hit_tick = i
	r.check("hit lands", hit_tick >= 0, true)
	r.check("hit-stop is set to the move's stop", sim.freeze, 4)
	var x0: float = sim.fighters[1].x
	var held_still := true
	for i in 4:
		sim.step([H.inp([]), H.inp([])])
		if sim.fighters[1].x != x0:
			held_still = false
	r.check("hit-stop holds the victim still for 4 steps", held_still, true)
	sim.step([H.inp([]), H.inp([])])
	r.check("after hit-stop the victim moves again", sim.fighters[1].x != x0, true)

func test_press_during_freeze_registers_once(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	sim.freeze = 5
	var seen := []
	var prev := ""
	for i in 30:
		sim.step([H.inp(["punch"]) if i < 20 else H.inp([]), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and m != prev:
			seen.append(m)
		prev = m
	r.check("a press held through hit-stop starts one jab", seen, ["jab"])
	r.check("the jab held through hit-stop lands", sim.fighters[1].hp, 96)

func test_grounded_fighters_never_overlap(r) -> void:
	var sim = H.sim_at(400.0, 500.0)
	var ok := true
	for i in 120:
		sim.step([H.inp(["right"]), H.inp([])])
		if absf(sim.fighters[1].x - sim.fighters[0].x) < 31.99:
			ok = false
	r.check("walking into the foe never overlaps", ok, true)

func test_faces_opponent(r) -> void:
	var sim = H.sim_at(600.0, 300.0)
	sim.step([H.inp([]), H.inp([])])
	r.check("fighter turns to face the opponent", sim.fighters[0].face, -1)
