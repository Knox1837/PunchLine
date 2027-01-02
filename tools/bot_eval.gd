extends SceneTree
## Measures how the CPU copes with each stage: bot vs bot and bot (player 0) vs a standing dummy.
## Then how the characters fare against each other, bot vs bot, swapping sides every match.
## Run: godot --headless --path . --script res://tools/bot_eval.gd

const Sim := preload("res://scripts/sim/sim.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Roster := preload("res://scripts/sim/roster.gd")

const MATCHES := 40
const CAP := 3600  # ticks (one minute) before a match counts as a stall

func _init() -> void:
	for id in Stage.ORDER:
		var a := _run(id, true)
		var d := _run(id, false)
		print("%-7s bot-vs-bot: ko %3d%% mean %4d ticks, dmg/1000t %5.1f | vs dummy: ko %3d%% mean %4d ticks, %3d hits per 100 attacks started | per bot-vs-bot match: %.2f geyser burns, %.1f snowballs thrown, %.1f landed, %.1f kunai picked up, %.1f thrown, %.1f landed, %.1f knocked loose" % [
			id, a.ko * 100 / MATCHES, a.ticks / MATCHES, a.dmg * 1000.0 / maxf(1, a.ticks), d.ko * 100 / MATCHES, d.ticks / MATCHES, d.hits * 100 / maxi(1, d.swings), (a.burns[0] + a.burns[1]) / float(MATCHES), a.thrown / float(MATCHES), a.snowed / float(MATCHES), a.armed / float(MATCHES), a.blades / float(MATCHES), a.cut / float(MATCHES), a.loose / float(MATCHES)])
	for pair in [["ninja", "brawler"], ["ninja", "ninja"], ["cinder", "brawler"], ["cinder", "ninja"]]:
		for id in Stage.ORDER:
			var a := _run(id, true, pair)
			var n := float(MATCHES)
			print("%-7s %s vs %s: %s, no result %2d%%, mean %4d ticks | per match: %.1f pouch kunai thrown, %.1f landed, %.1f clones cast, %.1f clone hits, %.1f clones struck down, %.1f substitutions" % [
				id, pair[0], pair[1], ", ".join(Roster.ORDER.filter(func(k): return k in pair).map(func(k): return "%s wins %2d%%" % [k, a.wins[k] * 100 / MATCHES])),
				(MATCHES - a.ko) * 100 / MATCHES, a.ticks / MATCHES, a.blades / n, a.cut / n, a.clones / n, a.clone_hits / n, a.dispelled / n, a.subs / n])
	quit()

## picks: the two characters; they swap sides every match so neither gains from its corner.
func _run(id: String, both_bots: bool, picks: Array = [Roster.DEFAULT, Roster.DEFAULT]) -> Dictionary:
	seed(12345)
	var out := {"ko": 0, "ticks": 0, "dmg": 0.0, "swings": 0, "hits": 0, "burns": [0, 0], "thrown": 0, "snowed": 0, "armed": 0, "blades": 0, "cut": 0, "loose": 0,
		"wins": {}, "clones": 0, "clone_hits": 0, "dispelled": 0, "subs": 0}
	for k in Roster.ORDER:
		out.wins[k] = 0
	for m in MATCHES:
		var sim = Sim.new(id, picks if m % 2 == 0 else [picks[1], picks[0]])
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
				elif ev.type == "item_pickup" and ev.kind == "kunai":
					out.armed += 1
				elif ev.type == "weapon_throw":
					out.blades += 1
				elif ev.type == "weapon_hit" and not ev.blocked:
					out.cut += 1
				elif ev.type == "weapon_drop":
					out.loose += 1
				elif ev.type == "clone_spawn":
					out.clones += 1
				elif ev.type == "clone_end" and ev.struck:
					out.dispelled += 1
				elif ev.type == "substitute":
					out.subs += 1
				if ev.type == "hit" and ev.clone and not ev.blocked:
					out.clone_hits += 1
				if ev.type == "ko" and ev.i >= 0:
					out.wins[sim.fighters[1 - ev.i].kit_id] += 1
		out.ticks += n
		out.ko += 1 if sim.winner != "" else 0
		out.dmg += sim.fighters.reduce(func(sum, f): return sum + f.max_hp - f.hp, 0)
	return out
