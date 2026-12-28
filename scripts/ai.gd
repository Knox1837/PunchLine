extends RefCounted
## Simple opponent: approach, attack in range, sometimes block.

const Sim := preload("res://scripts/sim.gd")
var plan: Dictionary = Sim.no_input()
var wait := 0

func read(me: Dictionary, foe: Dictionary) -> Dictionary:
	if wait > 0:
		wait -= 1
		return plan
	wait = randi_range(8, 17)  # reaction delay
	plan = Sim.no_input()
	var dx: float = foe.x - me.x
	if absf(dx) > 70.0:
		plan["right" if dx > 0.0 else "left"] = true
	elif foe.attack != "" and randf() < 0.5:
		plan.block = true
	elif randf() < 0.7:
		plan["punch" if randf() < 0.6 else "kick"] = true
	return plan
