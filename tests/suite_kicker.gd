extends RefCounted

const H := preload("res://tests/helpers.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const AI := preload("res://scripts/ai/ai.gd")

func _sim():
	var sim = H.sim_at(300.0, 700.0)
	sim.picks[0] = "kicker"
	sim.reset()
	sim.fighters[0].x = 300.0
	sim.fighters[1].x = 700.0
	return sim

func test_leap(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	H.run(sim, ["block", "jump"], [], 1)
	r.check("block + jump starts the Leap", [f.state, f.move], ["power", "leap"])
	H.idle(sim, 25)
	r.check("the Leap leaves the ground", f.y > 0.0, true)
	H.idle(sim, 60)
	r.check("it lands back to normal, on cooldown", [f.state, f.leap_cd > 0], ["normal", true])

func test_leap_after_block(r) -> void:
	var sim = _sim()
	H.run(sim, ["block"], [], 5)
	H.idle(sim, 2)
	H.run(sim, ["jump"], [], 1)
	r.check("jump just after blocking also leaps", sim.fighters[0].move, "leap")

func test_missed_heel_drop(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	sim.fighters[1].x = 900.0
	H.run(sim, ["block", "jump"], [], 1)
	H.idle(sim, 30)
	H.tap(sim, 0, "kick")
	r.check("kick during the Leap is a Heel Drop", f.move, "heel_drop")
	for i in 90:
		H.idle(sim, 1)
		if f.move == "leap_land":
			break
	r.check("a missed Heel Drop leaves him stuck", f.move, "leap_land")

func test_ricochet(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	f.ki = 100.0
	H.run(sim, ["left", "ki"], [], 1)
	r.check("away + Ki starts the Ricochet", [f.move, f.ki < 61.0], ["rico_back", true])
	for i in 120:
		H.idle(sim, 1)
	r.check("from mid stage it flies in and hits", sim.fighters[1].hp < 100, true)

func test_ricochet_from_against_the_wall(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	var foe = sim.fighters[1]
	H.run(sim, ["left"], [], 400)
	foe.x = f.x + 300.0
	f.ki = 100.0
	H.run(sim, ["left", "ki"], [], 1)
	H.idle(sim, 120)
	r.check("with his back touching the wall it still flies and hits", foe.hp < 100, true)

func test_blocked_ricochet(r) -> void:
	var sim = _sim()
	var foe = sim.fighters[1]
	sim.fighters[0].ki = 100.0
	sim.fighters[0].x = -100.0
	foe.x = 50.0
	H.run(sim, ["left", "ki"], ["block"], 1)
	H.run(sim, [], ["block"], 120)
	r.check("blocked, it still hurts and shoves", [foe.hp < 100, foe.x > 90.0], [true, true])
	r.check("and both have recovered", [sim.fighters[0].state, foe.state], ["normal", "normal"])

func test_blocked_ricochet_leaves_him_stuck(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	sim.fighters[1].x = 550.0
	f.ki = 100.0
	H.run(sim, ["left", "ki"], ["block"], 1)
	var stuck := false
	for i in 120:
		H.run(sim, [], ["block"], 1)
		stuck = stuck or f.move == "leap_land"
	r.check("a blocked Ricochet leaves him stuck", stuck, true)

func test_high_air_ricochet_cannot_skip_the_landing(r) -> void:
	for gravity in [0.7, 0.3]:   # 0.3 is the Moon
		var sim = _sim()
		var f = sim.fighters[0]
		sim.fighters[1].x = 900.0
		f.gravity = gravity
		f.ki = 100.0
		H.run(sim, ["jump"], [], 1)
		H.idle(sim, 14)
		f.y = f.AIR_TOP
		H.run(sim, ["left", "ki"], [], 1)
		var stuck := false
		for i in 200:
			H.idle(sim, 1)
			stuck = stuck or f.move == "leap_land"
		r.check("missed from high up at gravity %.1f, he is still stuck" % gravity, stuck, true)

func test_blocking_takes_less_than_getting_hit(r) -> void:
	for gap in [150.0, 250.0, 350.0]:
		var sim = _sim()
		var foe = sim.fighters[1]
		sim.fighters[0].ki = 100.0
		sim.fighters[0].x = -100.0
		foe.x = -100.0 + gap
		H.run(sim, ["left", "ki"], ["block"], 1)
		H.run(sim, [], ["block"], 120)
		r.check("a blocked Ricochet chips once, %d away" % gap, 100 - foe.hp, 6)

func test_ricochet_knocks_down(r) -> void:
	var sim = _sim()
	var foe = sim.fighters[1]
	sim.fighters[0].ki = 100.0
	sim.fighters[0].x = -100.0
	foe.x = 50.0
	H.run(sim, ["left", "ki"], [], 1)
	var downed := false
	for i in 120:
		H.idle(sim, 1)
		downed = downed or foe.state == "down"
	r.check("a clean hit knocks them down", downed, true)

func test_air_ricochet(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	var foe = sim.fighters[1]
	foe.x = 500.0
	f.ki = 100.0
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 14)
	H.run(sim, ["left", "ki"], [], 1)
	r.check("away + Ki in the air is a Ricochet", [f.move, f.rico_air, f.ki], ["rico_back", true, 60.0])
	var high: float = f.y
	H.idle(sim, 16)
	r.check("it dives", f.y < high, true)
	H.idle(sim, 100)
	r.check("it hits and he is back on his feet", [foe.hp < 100, f.state, f.y], [true, "normal", 0.0])

func test_plain_air_ki_is_still_the_guillotine(r) -> void:
	var sim = _sim()
	var f = sim.fighters[0]
	f.ki = 100.0
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 14)
	H.run(sim, ["ki"], [], 1)
	r.check("plain Ki in the air", f.move, "guillotine")

func test_wall_ricochet_is_cheaper(r) -> void:
	for side in [1, -1]:
		var sim = _sim()
		var f = sim.fighters[0]
		var foe = sim.fighters[1]
		f.x = f.LEFT + f.MARGIN + 50.0 if side > 0 else f.WIDTH - f.MARGIN - 50.0
		foe.x = f.x + side * 250.0
		H.idle(sim, 1)   # let him turn to face the foe
		f.ki = 30.0
		H.run(sim, ["left" if side > 0 else "right", "ki"], [], 1)
		r.check("30 Ki is enough by the wall, side %d" % side, [f.move, f.ki, f.rico_wall], ["rico_back", 0.0, true])
	var sim = _sim()
	sim.fighters[0].ki = 35.0
	H.run(sim, ["left", "ki"], [], 1)
	r.check("35 Ki is not enough mid stage", sim.fighters[0].move, "cyclone")

## A Ricochet from mid stage, run until it lands.
func _landed_rico(ki: float):
	var sim = _sim()
	sim.fighters[1].x = 550.0
	sim.fighters[0].ki = ki
	H.run(sim, ["left", "ki"], [], 1)
	for i in 60:
		H.idle(sim, 1)
		if sim.fighters[0].connected:
			break
	H.idle(sim, 14)   # past the hit-stop
	return sim

func test_ricochet_chase(r) -> void:
	var sim = _landed_rico(100.0)
	var f = sim.fighters[0]
	var foe = sim.fighters[1]
	var hp: int = foe.hp
	H.run(sim, ["jump"], [], 1)
	r.check("jump after a clean hit follows them up", [f.state, f.chasing, f.ki], ["air", true, 51.0])   # 100 - 40 + 6 for the hit - 15
	H.idle(sim, 8)
	H.run(sim, ["kick"], [], 1)
	H.idle(sim, 20)
	r.check("and an air kick connects", foe.hp < hp, true)

func test_ricochet_chase_needs_ki(r) -> void:
	var sim = _landed_rico(45.0)
	H.run(sim, ["jump"], [], 1)
	r.check("without 15 more Ki it is a plain jump or nothing", sim.fighters[0].chasing, false)

const STRINGS := {
	"P P P": [["punch", "punch", "punch"], ["snap", "high_snap", "rising_heel"]],
	"P P K": [["punch", "punch", "kick"], ["snap", "high_snap", "spin_hook"]],
	"P K": [["punch", "kick"], ["snap", "grinder"]],
	"K K K": [["kick", "kick", "kick"], ["side_kick", "turning_kick", "axe_kick"]],
	"K K P": [["kick", "kick", "punch"], ["side_kick", "turning_kick", "scorpion"]],
	"K P P": [["kick", "punch", "punch"], ["side_kick", "high_snap", "rising_heel"]],
	"K P K": [["kick", "punch", "kick"], ["side_kick", "high_snap", "spin_hook"]],
}

## Presses the buttons in turn, each once the move before it has landed.
func _string(presses: Array, first_held: Array = []) -> Array:
	var sim = _sim()
	var f = sim.fighters[0]
	sim.fighters[1].x = 370.0
	var seen: Array = []
	var next := 0
	for i in 150:
		if next < presses.size() and (next == 0 or (f.hit_done and seen.size() == next)):
			H.run(sim, [presses[next]] + (first_held if next == 0 else []), [], 1)
			next += 1
		else:
			H.idle(sim, 1)
		if f.state == "attack" and (seen.is_empty() or seen.back() != f.move):
			seen.append(f.move)
	return seen

func test_strings(r) -> void:
	for input in STRINGS:
		r.check(input + " chains", _string(STRINGS[input][0]), STRINGS[input][1])
	r.check("toward+P K P chains", _string(["punch", "kick", "punch"], ["right"]), ["skip_knee", "wheel_kick", "scorpion"])
	r.check("toward+K K chains", _string(["kick", "kick"], ["right"]), ["wheel_kick", "axe_kick"])
	r.check("away+K is the Handspring", _string(["kick"], ["left"]), ["handspring"])

func test_no_hand_strikes(r) -> void:
	var f = _sim().fighters[0]
	for slot in ["jab", "cross", "uppercut", "roundhouse", "sweep", "kick", "spin", "axe", "elbow", "knee",
			"hammer", "flip", "rush", "slide", "air_punch", "air_kick", "air_slam"]:
		var move: String = f.kit.swap.get(slot, slot)
		r.check(slot + " is a kick with a pose", [Moves.MOVES[move].limb.begins_with("f"), Anim.ATTACKS.has(move)], [true, true])

func test_dash_and_air_strings(r) -> void:
	for opener in [["punch", ["punch", "punch"], ["scissor", "rising_heel"]], ["jump", ["punch", "kick", "left+punch"], ["bicycle", "pinwheel", "air_heel"]]]:
		var sim = _sim()
		var f = sim.fighters[0]
		sim.fighters[1].x = 370.0
		var presses: Array = opener[1]
		if opener[0] == "jump":
			# Both jump: an air string only carries on while it lands.
			H.run(sim, ["jump"], ["jump"], 1)
			H.idle(sim, 7)
		else:
			sim.fighters[1].x = 450.0
			H.tap(sim, 0, "right")
			H.tap(sim, 0, "right")
		var seen: Array = []
		var next := 0
		for i in 150:
			if next < presses.size() and (next == 0 or (f.hit_done and seen.size() == next)):
				H.run(sim, Array(presses[next].split("+")), [], 1)
				next += 1
			else:
				H.idle(sim, 1)
			if f.state == "attack" and (seen.is_empty() or seen.back() != f.move):
				seen.append(f.move)
		r.check("%s chains" % " into ".join(opener[2]), seen, opener[2])

## Every kick button move is his own, and does not look like the shared one.
func test_kicks_look_different(r) -> void:
	var f = _sim().fighters[0]
	for slot in ["kick", "spin", "axe", "knee", "flip", "slide", "air_kick", "sweep", "roundhouse"]:
		var move: String = f.kit.swap.get(slot, slot)
		var his: Array = Anim.attack_pose(move, Moves.MOVES[move].startup, Anim.POSES.idle)
		var theirs: Array = Anim.attack_pose(slot, Moves.MOVES[slot].startup, Anim.POSES.idle)
		var apart := 0.0
		for j in range(0, 12, 2):
			apart = maxf(apart, Vector2(his[j], his[j + 1]).distance_to(Vector2(theirs[j], theirs[j + 1])))
		r.check(slot + " looks like his own kick", [move != slot, apart > 30.0], [true, true])

## A full meter and the foe a step away.
func _close(gap := 70.0):
	var sim = _sim()
	sim.fighters[1].x = 300.0 + gap
	sim.fighters[0].ki = 100.0
	return sim

func test_guillotine(r) -> void:
	var sim = _close()
	var f = sim.fighters[0]
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 8)
	H.run(sim, ["ki"], [], 1)
	r.check("Ki in the air is the Guillotine", [f.move, f.ki], ["guillotine", 75.0])
	H.idle(sim, 150)
	r.check("it slams for 14 and the hit refills Ki", [sim.fighters[1].hp, f.ki, f.state], [86, 81.0, "normal"])

func test_missed_guillotine(r) -> void:
	var sim = _close(500.0)
	var f = sim.fighters[0]
	H.run(sim, ["jump"], [], 1)
	H.idle(sim, 8)
	H.run(sim, ["ki"], [], 1)
	for i in 90:
		H.idle(sim, 1)
		if f.move == "leap_land":
			break
	H.idle(sim, 30)
	r.check("a missed Guillotine leaves him stuck for long", [f.move, sim.fighters[1].hp], ["leap_land", 100])

func test_eclipse(r) -> void:
	var sim = _close()
	var f = sim.fighters[0]
	H.run(sim, ["block"], [], 8)
	H.run(sim, ["block", "ki"], [], 1)
	r.check("Ki while blocking starts the Eclipse on a full meter", [f.move, f.ki], ["eclipse", 0.0])
	H.idle(sim, 500)
	r.check("it does 30, and its first kick refills a little", [sim.fighters[1].hp, f.ki], [70, 6.0])
	r.check("and both are back on their feet", [f.state, f.y, sim.fighters[1].state, sim.cine], ["normal", 0.0, "normal", {}])

func test_eclipse_cannot_be_blocked(r) -> void:
	# Guard held from the start, then raised late enough to be a parry.
	for raise in [0, 20]:
		var sim = _close()
		H.run(sim, ["block", "ki"], [], 1)
		H.idle(sim, raise)
		H.run(sim, [], ["block"], 500)
		r.check("a guard raised after %d ticks does not stop the Eclipse" % raise, sim.fighters[1].hp, 70)

func test_cpu_jumps_the_eclipse(r) -> void:
	var escaped := 0
	for n in 20:
		seed(n)
		var sim = _close()
		var cpu = AI.new()
		H.run(sim, ["block", "ki"], [], 1)
		for i in 60:
			sim.step([H.inp([]), cpu.read(sim.fighters[1], sim.fighters[0], sim)])
		escaped += 1 if sim.fighters[1].hp == 100 else 0
	r.check("the CPU jumps the Eclipse more often than not", escaped > 10, true)

func test_jumped_eclipse(r) -> void:
	var sim = _close()
	H.run(sim, ["block", "ki"], [], 1)
	H.idle(sim, 14)
	H.run(sim, [], ["jump"], 1)
	H.idle(sim, 150)
	r.check("its first kick can be jumped", sim.fighters[1].hp, 100)

func test_eclipse_needs_a_full_meter(r) -> void:
	var sim = _close()
	var f = sim.fighters[0]
	f.ki = 99.0
	H.run(sim, ["block", "ki"], [], 1)
	r.check("short of it, block + Ki does nothing", [f.state, f.ki], ["normal", 99.0])

func test_eclipse_ends_in_the_punch(r) -> void:
	var sim = _close()
	var f = sim.fighters[0]
	var foe = sim.fighters[1]
	H.run(sim, ["block", "ki"], [], 1)
	var before := 100
	var last := 0
	for i in 400:
		H.idle(sim, 1)
		if foe.hp < before:
			last = before - foe.hp
			before = foe.hp
		if f.move == "eclipse_punch":
			break
	r.check("the punch is the heaviest blow, and comes last", last, 14)
	r.check("he holds it while they fly", [f.move, foe.state, foe.vx > 0.0], ["eclipse_punch", "launched", true])

func test_kicks_build_temper(r) -> void:
	for case in [[[], 34.0, "a kick that hits builds 9"], [["block"], 28.0, "a blocked one builds 3"]]:
		var sim = _sim()
		sim.fighters[1].x = 370.0
		H.run(sim, ["kick"], case[0], 1)
		H.run(sim, [], case[0], 30)
		r.check(case[2], sim.fighters[0].ki, case[1])

func test_rapid_kicks_earn_back_less(r) -> void:
	for case in [[["right", "ki"], 80.0, "the Barrage costs 35 and earns back 15"],
			[["ki"], 82.0, "the Cyclone costs 30 and earns back 12"]]:
		var sim = _close()
		H.run(sim, case[0], [], 1)
		H.idle(sim, 150)
		r.check(case[2], sim.fighters[0].ki, case[1])
