extends RefCounted

const H := preload("res://tests/helpers.gd")

func _sim():
	var sim = H.sim_at(300.0, 700.0)
	sim.picks[0] = "kicker"
	sim.reset()
	sim.fighters[0].x = 300.0
	sim.fighters[1].x = 700.0
	return sim

const STRINGS := {
	"P P P": [["punch", "punch", "punch"], ["snap", "high_snap", "rising_heel"]],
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
