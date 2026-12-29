extends SceneTree
## Measures how the CPU copes with each stage: bot vs bot and bot (player 0) vs a standing dummy.
## Run: godot --headless --path . --script res://tools/bot_eval.gd

const Sim := preload("res://scripts/sim.gd")
const AI := preload("res://scripts/ai.gd")
const Stage := preload("res://scripts/sim/stage.gd")

const MATCHES := 40
const CAP := 3600  # ticks (one minute) before a match counts as a stall

func _init() -> void:
	for id in Stage.ORDER:
		var a := _run(id, true)
		var d := _run(id, false)
		print("%-7s bot-vs-bot: ko %3d%% mean %4d ticks, dmg/1000t %5.1f | vs dummy: ko %3d%% mean %4d ticks, %3d hits per 100 attacks started | per bot-vs-bot match: %.2f geyser burns, %.1f snowballs thrown, %.1f landed" % [
			id, a.ko * 100 / MATCHES, a.ticks / MATCHES, a.dmg * 1000.0 / maxf(1, a.ticks), d.ko * 100 / MATCHES, d.ticks / MATCHES, d.hits * 100 / maxi(1, d.swings), (a.burns[0] + a.burns[1]) / float(MATCHES), a.thrown / float(MATCHES), a.snowed / float(MATCHES)])
	quit()

func _run(id: String, both_bots: bool) -> Dictionary:
	seed(12345)
	var out := {"ko": 0, "ticks": 0, "dmg": 0.0, "swings": 0, "hits": 0, "burns": [0, 0], "thrown": 0, "snowed": 0}
	for m in MATCHES:
		var sim = Sim.new(id)
		var bots := [AI.new(), AI.new()]
		var n := 0
		while sim.winner == "" and n < CAP:
			var in0: Dictionary = bots[0].read(sim.fighters[0], sim.fighters[1], sim)
			var in1: Dictionary = bots[1].read(sim.fighters[1], sim.fighters[0], sim) if both_bots else Sim.no_input()
			var was: String = sim.fighters[0].state
			sim.step([in0, in1])
			n += 1
			if was != "attack" and sim.fighters[0].state == "attack":
				out.swings += 1
			for ev in sim.events:
				if ev.type == "hit" and ev.i == 0:
					out.hits += 1
				elif ev.type == "hazard_hit":
					out.burns[ev.i] += 1
				elif ev.type == "snow_throw":
					out.thrown += 1
				elif ev.type == "snow_hit" and not ev.blocked:
					out.snowed += 1
		out.ticks += n
		out.ko += 1 if sim.winner != "" else 0
		out.dmg += (200 - sim.fighters[0].hp - sim.fighters[1].hp)
	return out
