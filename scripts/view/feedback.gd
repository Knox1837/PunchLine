extends "res://scripts/view/hud.gd"
## How the screen reacts to what the sim reports: poses, shake, sparks and callouts.

func _animate() -> void:
	for ev in sim.events:
		if ev.type == "land":
			anims[ev.i].on_land(ev.hard)
		elif ev.type == "burst":
			anims[ev.i].on_burst()
		elif ev.type == "recover" or (ev.type == "jump" and ev.get("air", false)):
			anims[ev.i].on_air_jump()
		elif ev.type == "hit":
			if ev.get("parried", false):
				# A parried clone is gone; its owner never swung.
				if not ev.get("clone", false):
					anims[ev.i].on_parried()
				anims[1 - ev.i].on_parry()
			else:
				anims[1 - ev.i].on_hit(ev.move)
	for ev in sim.events:
		if ev.type == "item_pickup":
			var words: String = PICKUPS[ev.kind][0]
			if ev.kind == "orb" and not sim.fighters[ev.i].kit.ki:
				words = "+40 SHADOW"
			_callout(words, Vector2(ev.x, Sim.FLOOR - 120.0), PICKUPS[ev.kind][1])
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 5.0)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - 20.0), "v": v, "life": 18, "cool": ev.kind != "senzu"})
	for i in 2:
		anims[i].update(sim.fighters[i], sim)
	# Each shadow clone has a pose of its own.
	for i in shades.keys():
		if sim.clone_of(i) == null:
			shades.erase(i)
	for c in sim.clones:
		if not shades.has(c.owner):
			shades[c.owner] = Anim.new()
		shades[c.owner].update(c.body, sim)
	_leave_ghosts()
	for ev in sim.events:
		if ev.type == "hit" and not ev.get("parried", false):
			_impact(ev)

## Flash where the striking limb, or blade, meets the foe.
func _impact(ev: Dictionary) -> void:
	var p = sim.fighters[ev.i]
	var foe = sim.fighters[1 - ev.i]
	var anim = anims[ev.i]
	if ev.get("clone", false):
		# The clone struck, not its owner.
		var c = sim.clone_of(ev.i)
		p = c.body if c != null and shades.has(ev.i) else null
		anim = shades.get(ev.i)
	# A trade has already ended the attacker's move, so its limb is no longer out.
	var at := Vector2(ev.x, Sim.FLOOR - ev.y)
	if p != null and p.state == "attack":
		at = anim.strike_point(p)
	# Keep the flash on the foe's body, between shins and chin.
	at.x = clampf(at.x, foe.x - 16.0, foe.x + 16.0)
	at.y = clampf(at.y, Sim.FLOOR - foe.y - 96.0, Sim.FLOOR - foe.y - 10.0)
	# Flashes grow with the length of the combo.
	var size: float = (1.6 if ev.heavy else 1.0) + 0.12 * (mini(ev.combo, 7) - 1)
	var m := {"at": at, "dir": ev.dir, "life": 9, "blocked": ev.blocked, "size": size}
	if Anim.BLADES.has(ev.move):
		# A cut leaves a streak, not a burst: the way the blade was travelling,
		# leaning on through the foe.
		var cut := Vector2(ev.dir, 0.5).normalized()
		if p != null and p.state == "attack" and p.move == ev.move:
			cut = (anim.cut_dir(p) + Vector2(ev.dir * 0.6, 0.0)).normalized()
		m["cut"] = cut
		for n in 6:
			# Sparks fly on along the cut, or back off a guard.
			var v := cut.rotated(randf_range(-0.3, 0.3)) * randf_range(5.0, 13.0)
			if ev.blocked:
				v = Vector2(-ev.dir * randf_range(2.0, 7.0), randf_range(-6.0, 2.0))
			sparks.append({"at": at, "v": v, "life": 12, "cool": ev.blocked})
	impacts.append(m)
	if ev.blocked:
		return
	pop[ev.i] = 1.0
	var title: String = Moves.MOVES[ev.move].name
	if title != "":
		_callout(title, Vector2(foe.x, Sim.FLOOR - foe.y - 150.0))
		rings.append({"at": at, "life": 14})
		zoom = 1.07
		zoom_at = at

## Name, shake and dimming for the big Ki powers.
func _power_drama() -> void:
	var wanted := 0.0
	for i in 2:
		var p = sim.fighters[i]
		if p.move != last_move[i]:
			if POWER_NAMES.has(p.move):
				var color: Color = [Color("8fe0ff"), Color("ff9aa8")][i]
				_callout(POWER_NAMES[p.move], Vector2(_in_view(p.x), Sim.FLOOR - 275.0), color)
			last_move[i] = p.move
		if p.move in ["kame_charge", "bomb_charge"]:
			wanted = maxf(wanted, 0.2 + 0.3 * p.charge)
		elif p.move == "laser":
			wanted = maxf(wanted, 0.3)
			shake = maxf(shake, 2.0)
		elif str(p.move).begins_with("eclipse"):
			wanted = 0.65
		elif p.move == "volcano":
			wanted = 0.65
			if p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				shake = maxf(shake, 14.0)
		elif p.move == "kame_fire":
			wanted = 0.5
			shake = maxf(shake, 3.0 + 4.0 * p.charge)
	if not sim.boom.is_empty() and sim.boom.ttl > 16:
		shake = 18.0
	dim = lerpf(dim, wanted, 0.15)

func _clash_drama() -> void:
	flash *= 0.86
	for ev in sim.events:
		if ev.type == "clash_meet":
			_callout("BEAM CLASH!", Vector2(cam_x, 170), Color.WHITE)
			flash = 0.7
		elif ev.type == "clash_end":
			flash = 0.9
	if sim.clash.is_empty():
		return
	if sim.clash.t == Clash.CUT_OUT:
		flash = 0.7
	if sim.clash.t >= Clash.MEET:
		# Push in on the struggle, harder as it breaks.
		shake = maxf(shake, 9.0 if sim.clash.t > Clash.PUSH else 6.0)
		zoom = lerpf(zoom, 1.12, 0.3)
		zoom_at = Vector2(Clash.point(sim), Sim.FLOOR - 68)

func _effects() -> void:
	_camera()
	shake *= 0.85
	for p in sim.fighters:
		if p.state == "attack" and p.move == "ricochet" and p.t == 1:
			shake = maxf(shake, 14.0)
	for ev in sim.events:
		if ev.type == "volcano_fire":
			flash = 0.9
		elif ev.type == "mark_impact":
			flash = 0.8
		elif ev.type == "mark_strike":
			flash = 1.0
	_power_drama()
	_clash_drama()
	for i in 2:
		var p = sim.fighters[i]
		var lost: int = last_hp[i] - p.hp
		if lost > 0:
			shake = minf(18.0, 3.0 + lost * 0.8)
			for n in 8 + lost:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
				sparks.append({"at": Vector2(p.x, Sim.FLOOR - p.y - 75), "v": v, "life": 18})
		last_hp[i] = p.hp
		# Ice sprays from the feet of anyone sliding rather than walking.
		if p.grip < 1.0 and p.y <= 0.0 and absf(p.vx) > 2.0 and (p.skid or p.state != "normal") and sim.tick % 2 == 0:
			var way := signf(p.vx)
			var v := Vector2(way * randf_range(1.0, 4.0), randf_range(-3.0, -0.5))
			sparks.append({"at": Vector2(p.x + way * 14.0, Sim.FLOOR - 2.0), "v": v, "life": 10, "cool": true})
	for ev in sim.events:
		if ev.type == "hit" and ev.move == "air_rasengan" and not ev.blocked:
			# Coming down from above, it shakes the floor.
			shake = 22.0
			var floor_at := Vector2(sim.fighters[1 - ev.i].x, Sim.FLOOR - 6.0)
			rings.append({"at": floor_at, "life": 14})
			for n in 14:
				var v := Vector2((n - 6.5) * 1.6, -randf_range(0.5, 2.5))
				puffs.append({"at": floor_at, "v": v, "life": 26, "r": 14.0})
		if ev.type == "tech":
			var mid := Vector2((sim.fighters[0].x + sim.fighters[1].x) * 0.5, Sim.FLOOR - 80.0)
			rings.append({"at": mid, "life": 14})
			shake = maxf(shake, 6.0)
			_callout("THROW BROKEN!", mid + Vector2(0, -80), Color.WHITE)
		if ev.type == "stale":
			var p = sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
			_callout("REPEAT!", at + Vector2(0, -100), Color("ff5ac8"))
			rings.append({"at": at, "life": 14})
		if ev.type == "recover":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			_callout("RECOVER!", at + Vector2(0, -70), Color.WHITE)
			rings.append({"at": at, "life": 14})
		if ev.type == "overdrive":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			_callout("OVERDRIVE!", at + Vector2(0, -90), Color("ff8c1a"))
			rings.append({"at": at, "life": 14})
			shake = maxf(shake, 8.0)
		if ev.type == "burst":
			var p = sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70)
			_callout("BREAK!", at + Vector2(0, -80), Color.WHITE)
			rings.append({"at": at, "life": 14})
			for n in 24:
				var v := Vector2.from_angle(n * TAU / 24.0) * randf_range(9.0, 14.0)
				sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			shake = maxf(shake, 10.0)
		if ev.type == "hazard_warn":
			_callout("LAVA!", Vector2(ev.x, Sim.FLOOR - 50.0), Color("ff6a00"))
		if ev.type == "hazard_erupt":
			shake = maxf(shake, 8.0)
			for n in 28:
				var v := Vector2(randf_range(-5.0, 5.0), randf_range(-18.0, -6.0))
				sparks.append({"at": Vector2(ev.x + randf_range(-40.0, 40.0), Sim.FLOOR), "v": v, "life": 18})
		if ev.type in ["snow_hit", "snow_splat"]:
			# The ball bursts into powder.
			for n in 12:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 6.0)
				if ev.type == "snow_splat":
					v.y = -absf(v.y)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.get("y", 0.0)), "v": v, "life": 14, "cool": true})
		if ev.type == "weapon_hit":
			# The blade strikes home, or glances off a guard.
			var at := Vector2(ev.x - ev.dir * 12.0, Sim.FLOOR - ev.y)
			impacts.append({"at": at, "dir": ev.dir, "life": 9, "blocked": ev.blocked, "size": 1.0})
			if ev.blocked:
				for n in 8:
					var v := Vector2(-ev.dir * randf_range(2.0, 7.0), randf_range(-6.0, 2.0))
					sparks.append({"at": at, "v": v, "life": 12, "cool": true})
		if ev.type == "weapon_drop":
			_callout("DISARMED!", Vector2(ev.x, Sim.FLOOR - ev.y - 70.0), Color.WHITE)
		if ev.type == "substitute":
			# Smoke at both ends, a log left where the Ninja was, and a streak
			# and an arrow to where it went: the eye has to find it again.
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - 60.0)
			_smoke(at)
			_smoke(to)
			logs.append({"at": at, "vy": -4.0, "turn": randf() * TAU, "life": 50})
			streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			found[ev.i] = 50
			_callout("SUBSTITUTION!", Vector2(_in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "warp":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - ev.to_y - 60.0)
			_smoke(at)
			_smoke(to)
			streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			_callout("TELEPORT!", Vector2(_in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "clone_spawn":
			_smoke(Vector2(ev.x, Sim.FLOOR - 60.0))
			_callout("SHADOW CLONE!", Vector2(_in_view(ev.x), Sim.FLOOR - 190.0), SHADOW.lightened(0.4))
		if ev.type == "flash_hit" and not ev.blocked:
			_smoke(Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
			_callout("FLASH CUT!", Vector2(_in_view(ev.x), Sim.FLOOR - 190.0), [Color("8fe0ff"), Color("ff9aa8")][ev.i])
		if ev.type == "clone_end":
			_smoke(Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
		if ev.type == "clone_hit":
			for n in 6:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 7.0)
				sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y - 60.0), "v": v, "life": 12, "cool": true})
		if ev.type == "jump" and ev.get("air", false):
			# A puff where the feet pushed off the air.
			for n in 5:
				var v := Vector2((n - 2) * 1.2, 1.5)
				puffs.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y) + v * 4.0, "v": v, "life": 16, "r": 8.0})
		if ev.type == "hazard_hit":
			_callout("BURNED!", Vector2(ev.x, Sim.FLOOR - ev.y - 150.0), Color("ff6a00"))
		if ev.type == "hit" and ev.get("parried", false):
			var at := Vector2(ev.x, Sim.FLOOR - ev.y)
			_callout("PERFECT PARRY!" if ev.perfect else "PARRY!", at + Vector2(0, -60), Color(0.7, 1.0, 1.0))
			rings.append({"at": at, "life": 14})
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)
				sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			shake = maxf(shake, 4.0)
	for q in sparks:
		q.at += q.v
		q.v *= 0.88
		q.life -= 1
	sparks = sparks.filter(func(q): return q.life > 0)
	for q in puffs:
		q.at += q.v
		q.v *= 0.9
		q.life -= 1
	puffs = puffs.filter(func(q): return q.life > 0)
	for g in logs:
		# The log tumbles to the floor and lies there a moment.
		g.vy += 0.7
		g.at.y = minf(Sim.FLOOR - 7.0, g.at.y + g.vy)
		g.turn = g.turn + 0.25 if g.at.y < Sim.FLOOR - 7.0 else lerp_angle(g.turn, 0.0, 0.3)
		g.life -= 1
	logs = logs.filter(func(g): return g.life > 0)
	for q in streaks:
		q.life -= 1
	streaks = streaks.filter(func(q): return q.life > 0)
	for i in 2:
		found[i] = maxi(0, found[i] - 1)
	for r in rings:
		r.life -= 1
	rings = rings.filter(func(r): return r.life > 0)
	for m in impacts:
		m.life -= 1
	impacts = impacts.filter(func(m): return m.life > 0)
	for g in ghosts:
		g.life -= 1
	ghosts = ghosts.filter(func(g): return g.life > 0)
	for c in callouts:
		c.life -= 1
	callouts = callouts.filter(func(c): return c.life > 0)
	zoom = lerpf(zoom, 1.0, 0.12)
	for i in 2:
		pop[i] *= 0.82
	for ev in sim.events:
		if ev.type == "ko":
			slowmo = 90
			zoom = 1.18
			var loser = sim.fighters[maxi(ev.i, 0)]
			zoom_at = Vector2(loser.x, Sim.FLOOR - loser.y - 60)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		sim.boom.ttl -= 1
