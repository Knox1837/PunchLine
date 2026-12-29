extends RefCounted
## Sound cues: each action is heard once, on the right tick.

const H := preload("res://tests/helpers.gd")
const Sfx := preload("res://scripts/sfx.gd")

## Runs a script (tick -> [Blue keys, Red keys]) and returns [tick, cue] pairs.
func _listen(sim, script: Dictionary, ticks: int) -> Array:
	var sfx = Sfx.new()
	var heard := []
	for i in ticks:
		var k: Array = script.get(i, [[], []])
		sim.step([H.inp(k[0]), H.inp(k[1])])
		for cue in sfx.cues(sim):
			heard.append([i, cue])
	sfx.free()
	return heard

func _names(heard: Array) -> Array:
	return heard.map(func(h): return h[1])

func test_strikes_swing_then_land_once(r) -> void:
	for spec in [["punch", "punch"], ["kick", "kick"]]:
		var heard := _listen(H.sim_at(400.0, 460.0), {0: [[spec[0]], []]}, 40)
		r.check("sfx: %s is a swing then one hit" % spec[0], _names(heard), ["swish", spec[1]])

func test_whiff_only_swings(r) -> void:
	r.check("sfx: a miss has no hit", _names(_listen(H.sim_at(200.0, 700.0), {0: [["punch"], []]}, 40)), ["swish"])

func test_blocked_hit_thuds(r) -> void:
	var script := {}
	for i in 40:
		script[i] = [["punch"] if i == 10 else [], ["block"]]
	r.check("sfx: a blocked hit thuds", _names(_listen(H.sim_at(400.0, 460.0), script, 40)), ["swish", "block"])
