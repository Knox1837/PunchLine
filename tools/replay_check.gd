extends SceneTree
## Plays seeded CPU fights and prints a fingerprint of each. A change that is only
## meant to move code about must print the same lines before and after.
## Run: godot --headless --path . --script res://tools/replay_check.gd

const TICKS := 3600

func _init() -> void:
	var Sim = load(_find("sim.gd"))
	var AI = load(_find("ai.gd"))
	var ids := ["brawler", "ninja", "volt", "kicker", "cinder"]
	var stages := ["arena", "moon", "ice", "lava"]
	var n := 0
	for a in ids:
		for b in ids:
			seed(1000 + n)
			var sim = Sim.new(stages[n % stages.size()], [a, b])
			var bots := [AI.new(), AI.new()]
			var sum := 0
			var rounds := 0
			var hits := 0
			for i in TICKS:
				sim.step([bots[0].read(sim.fighters[0], sim.fighters[1], sim), bots[1].read(sim.fighters[1], sim.fighters[0], sim)])
				hits += sim.events.filter(func(e): return e.type == "hit").size()
				sum = hash([sum, _state(sim)])
				if sim.winner != "":
					rounds += 1
					sim.reset()
			print("REPLAY %s-%s %d rounds %d hits %d" % [a, b, sum, rounds, hits])
			n += 1
	quit()

func _find(name: String, dir := "res://scripts") -> String:
	if FileAccess.file_exists(dir + "/" + name):
		return dir + "/" + name
	for sub in DirAccess.get_directories_at(dir):
		var found := _find(name, dir + "/" + sub)
		if found != "":
			return found
	return ""

func _state(sim) -> String:
	var out := []
	for f in sim.fighters:
		out.append(_vars(f))
	for c in sim.clones:
		out.append([c.owner, c.life if "life" in c else 0, _vars(c.body)])
	out.append([sim.projectiles, sim.bomb, sim.boom, sim.clash, sim.cine, sim.snowballs, sim.thrown, sim.items, sim.hazard, sim.freeze])
	return var_to_str(out)

func _vars(f) -> Array:
	var names := []
	for p in f.get_property_list():
		if p.usage & PROPERTY_USAGE_SCRIPT_VARIABLE and not p.name in ["kit", "rules"]:
			names.append(p.name)
	names.sort()
	return names.map(func(k): return f.get(k))
