extends RefCounted
## Sound cues: each action is heard once, on the right tick.

const H := preload("res://tests/helpers.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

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

func test_blast_fires_then_hits(r) -> void:
	var names := _names(_listen(H.sim_at(300.0, 500.0), {0: [["ki"], []]}, 60))
	r.check("sfx: a blast fires then hits", names, ["blast", "power_hit"])

func test_blocked_blast_thuds(r) -> void:
	var script := {}
	for i in 60:
		script[i] = [["ki"] if i == 0 else [], ["block"]]
	r.check("sfx: a blocked blast thuds", _names(_listen(H.sim_at(300.0, 500.0), script, 60)), ["blast", "block"])

func test_spirit_bomb_explodes_once(r) -> void:
	var sim = H.sim_at(300.0, 600.0)
	sim.fighters[0].ki = 100.0
	var script := {}
	for i in 70:
		script[i] = [["left", "ki"], []]
	var names := _names(_listen(sim, script, 200))
	r.check("sfx: spirit bomb is thrown and explodes once", [names.count("throw_bomb"), names.count("explosion")], [1, 1])
