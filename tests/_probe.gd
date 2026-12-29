extends SceneTree
const H := preload("res://tests/helpers.gd")
func _init() -> void:
	for spec in [["punch", 14], ["punch", 17], ["punch", 19], ["punch", 20], ["kick", 24], ["kick", 29]]:
		var sim = H.sim_at(800.0, 860.0)
		var free := 0
		var hits := 0
		var first := -1
		for i in 900:
			var k := [spec[0]] if i % int(spec[1]) == 0 else []
			sim.step([H.inp(k), H.inp([])])
			for ev in sim.events:
				if ev.type == "hit":
					hits += 1
					if first < 0: first = i
			if first >= 0 and sim.winner == "" and sim.fighters[1].state == "normal": free += 1
		print("%s every %d: hits=%d victim_free_ticks=%d hp=%d" % [spec[0], spec[1], hits, free, sim.fighters[1].hp])
	quit()
