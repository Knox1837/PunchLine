extends RefCounted
## How the screen reacts to what the sim reports: poses, shake, sparks and callouts.

const Screen := preload("res://scripts/view/screen.gd")
const PICKUPS := Screen.PICKUPS
const Sim := Screen.Sim
const Anim := Screen.Anim
const Moves := Screen.Moves
const POWER_NAMES := Screen.POWER_NAMES
const Powers := Screen.Powers
const Clash := Screen.Clash
const SHADOW := Screen.SHADOW
const Figure := preload("res://scripts/view/figure.gd")
const Props := preload("res://scripts/view/props.gd")
const Sakura := preload("res://scripts/fighters/ninja/sakura.gd")

static func animate(game: Screen) -> void:
	for ev in game.sim.events:
		if ev.type == "land":
			game.anims[ev.i].on_land(ev.hard)
		elif ev.type == "burst":
			game.anims[ev.i].on_burst()
		elif ev.type == "recover" or (ev.type == "jump" and ev.get("air", false)):
			game.anims[ev.i].on_air_jump()
		elif ev.type == "hit":
			if ev.get("parried", false):
				# A parried clone is gone; its owner never swung.
				if not ev.get("clone", false):
					game.anims[ev.i].on_parried()
				game.anims[1 - ev.i].on_parry()
			else:
				game.anims[1 - ev.i].on_hit(ev.move)
		elif ev.type == "rain_hit":
			# Each cut jerks the other way: head, then body.
			game.anims[ev.i].on_hit("kick" if game.anims[ev.i].hurt == "hurt_head" else "punch")
	for ev in game.sim.events:
		if ev.type == "item_pickup":
			var words: String = PICKUPS[ev.kind][0]
			if ev.kind == "orb" and not game.sim.fighters[ev.i].kit.ki:
				words = "+40 SHADOW"
			game._callout(words, Vector2(ev.x, Sim.FLOOR - 120.0), PICKUPS[ev.kind][1])
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 5.0)
				game.sparks.append({"at": Vector2(ev.x, Sim.FLOOR - 20.0), "v": v, "life": 18, "cool": ev.kind != "senzu"})
	for i in 2:
		game.anims[i].update(game.sim.fighters[i], game.sim)
	# Each shadow clone has a pose of its own.
	for i in game.shades.keys():
		if game.sim.clone_of(i) == null:
			game.shades.erase(i)
	for c in game.sim.clones:
		if not game.shades.has(c.owner):
			game.shades[c.owner] = Anim.new()
		game.shades[c.owner].update(c.body, game.sim)
	Figure.leave_ghosts(game)
	for ev in game.sim.events:
		if ev.type == "hit" and not ev.get("parried", false):
			impact(game, ev)


## Flash where the striking limb, or blade, meets the foe.
static func impact(game: Screen, ev: Dictionary) -> void:
	var p = game.sim.fighters[ev.i]
	var foe = game.sim.fighters[1 - ev.i]
	var anim = game.anims[ev.i]
	if ev.get("clone", false):
		# The clone struck, not its owner.
		var c = game.sim.clone_of(ev.i)
		p = c.body if c != null and game.shades.has(ev.i) else null
		anim = game.shades.get(ev.i)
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
			game.sparks.append({"at": at, "v": v, "life": 12, "cool": ev.blocked})
	game.impacts.append(m)
	if ev.blocked:
		return
	game.pop[ev.i] = 1.0
	var title: String = Moves.MOVES[ev.move].name
	if title != "":
		game._callout(title, Vector2(foe.x, Sim.FLOOR - foe.y - 150.0))
		game.rings.append({"at": at, "life": 14})
		game.zoom = 1.07
		game.zoom_at = at


## Name, shake and dimming for the big Ki powers.
static func power_drama(game: Screen) -> void:
	var wanted := 0.0
	for i in 2:
		var p = game.sim.fighters[i]
		if p.move != game.last_move[i]:
			if POWER_NAMES.has(p.move):
				var color: Color = [Color("8fe0ff"), Color("ff9aa8")][i]
				game._callout(POWER_NAMES[p.move], Vector2(game._in_view(p.x), Sim.FLOOR - 275.0), color)
			game.last_move[i] = p.move
		if p.move in ["kame_charge", "bomb_charge"]:
			wanted = maxf(wanted, 0.2 + 0.3 * p.charge)
		elif p.move == "laser":
			wanted = maxf(wanted, 0.3)
			game.shake = maxf(game.shake, 2.0)
		elif str(p.move).begins_with("eclipse"):
			wanted = 0.65
		elif p.move == "volcano":
			wanted = 0.65
			if p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				game.shake = maxf(game.shake, 14.0)
		elif p.move == "kame_fire":
			wanted = 0.5
			game.shake = maxf(game.shake, 3.0 + 4.0 * p.charge)
	if not game.sim.boom.is_empty() and game.sim.boom.ttl > 16:
		game.shake = 18.0
	game.dim = lerpf(game.dim, wanted, 0.15)


static func clash_drama(game: Screen) -> void:
	game.flash *= 0.86
	for ev in game.sim.events:
		if ev.type == "clash_meet":
			game._callout("BEAM CLASH!", Vector2(game.cam_x, 170), Color.WHITE)
			game.flash = 0.7
		elif ev.type == "clash_end":
			game.flash = 0.9
	if game.sim.clash.is_empty():
		return
	if game.sim.clash.t == Clash.CUT_OUT:
		game.flash = 0.7
	if game.sim.clash.t >= Clash.MEET:
		# Push in on the struggle, harder as it breaks.
		game.shake = maxf(game.shake, 9.0 if game.sim.clash.t > Clash.PUSH else 6.0)
		game.zoom = lerpf(game.zoom, 1.12, 0.3)
		game.zoom_at = Vector2(Clash.point(game.sim), Sim.FLOOR - 68)


static func effects(game: Screen) -> void:
	game._camera()
	game.shake *= 0.85
	for p in game.sim.fighters:
		if p.state == "attack" and p.move == "ricochet" and p.t == 1:
			game.shake = maxf(game.shake, 14.0)
	for ev in game.sim.events:
		if ev.type == "volcano_fire":
			game.flash = 0.9
		elif ev.type == "mark_impact":
			game.flash = 0.8
		elif ev.type == "mark_strike":
			game.flash = 1.0
	power_drama(game)
	clash_drama(game)
	for i in 2:
		var p = game.sim.fighters[i]
		var lost: int = game.last_hp[i] - p.hp
		if lost > 0:
			game.shake = minf(18.0, 3.0 + lost * 0.8)
			for n in 8 + lost:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 11.0)
				game.sparks.append({"at": Vector2(p.x, Sim.FLOOR - p.y - 75), "v": v, "life": 18})
		game.last_hp[i] = p.hp
		# Ice sprays from the feet of anyone sliding rather than walking.
		if p.grip < 1.0 and p.y <= 0.0 and absf(p.vx) > 2.0 and (p.skid or p.state != "normal") and game.sim.tick % 2 == 0:
			var way := signf(p.vx)
			var v := Vector2(way * randf_range(1.0, 4.0), randf_range(-3.0, -0.5))
			game.sparks.append({"at": Vector2(p.x + way * 14.0, Sim.FLOOR - 2.0), "v": v, "life": 10, "cool": true})
	for ev in game.sim.events:
		if ev.type == "hit" and ev.move == "air_rasengan" and not ev.blocked:
			# Coming down from above, it shakes the floor.
			game.shake = 22.0
			var floor_at := Vector2(game.sim.fighters[1 - ev.i].x, Sim.FLOOR - 6.0)
			game.rings.append({"at": floor_at, "life": 14})
			for n in 14:
				var v := Vector2((n - 6.5) * 1.6, -randf_range(0.5, 2.5))
				game.puffs.append({"at": floor_at, "v": v, "life": 26, "r": 14.0})
		if ev.type == "tech":
			var mid := Vector2((game.sim.fighters[0].x + game.sim.fighters[1].x) * 0.5, Sim.FLOOR - 80.0)
			game.rings.append({"at": mid, "life": 14})
			game.shake = maxf(game.shake, 6.0)
			game._callout("THROW BROKEN!", mid + Vector2(0, -80), Color.WHITE)
		if ev.type == "stale":
			var p = game.sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70.0)
			game._callout("REPEAT!", at + Vector2(0, -100), Color("ff5ac8"))
			game.rings.append({"at": at, "life": 14})
		if ev.type == "recover":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			game._callout("RECOVER!", at + Vector2(0, -70), Color.WHITE)
			game.rings.append({"at": at, "life": 14})
		if ev.type == "overdrive":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 70.0)
			game._callout("OVERDRIVE!", at + Vector2(0, -90), Color("ff8c1a"))
			game.rings.append({"at": at, "life": 14})
			game.shake = maxf(game.shake, 8.0)
		if ev.type == "burst":
			var p = game.sim.fighters[ev.i]
			var at := Vector2(p.x, Sim.FLOOR - p.y - 70)
			game._callout("BREAK!", at + Vector2(0, -80), Color.WHITE)
			game.rings.append({"at": at, "life": 14})
			for n in 24:
				var v := Vector2.from_angle(n * TAU / 24.0) * randf_range(9.0, 14.0)
				game.sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			game.shake = maxf(game.shake, 10.0)
		if ev.type == "hazard_warn":
			game._callout("LAVA!", Vector2(ev.x, Sim.FLOOR - 50.0), Color("ff6a00"))
		if ev.type == "hazard_erupt":
			game.shake = maxf(game.shake, 8.0)
			for n in 28:
				var v := Vector2(randf_range(-5.0, 5.0), randf_range(-18.0, -6.0))
				game.sparks.append({"at": Vector2(ev.x + randf_range(-40.0, 40.0), Sim.FLOOR), "v": v, "life": 18})
		if ev.type in ["snow_hit", "snow_splat"]:
			# The ball bursts into powder.
			for n in 12:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(2.0, 6.0)
				if ev.type == "snow_splat":
					v.y = -absf(v.y)
				game.sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.get("y", 0.0)), "v": v, "life": 14, "cool": true})
		if ev.type == "weapon_hit":
			# The blade strikes home, or glances off a guard.
			var at := Vector2(ev.x - ev.dir * 12.0, Sim.FLOOR - ev.y)
			game.impacts.append({"at": at, "dir": ev.dir, "life": 9, "blocked": ev.blocked, "size": 1.0})
			if ev.blocked:
				for n in 8:
					var v := Vector2(-ev.dir * randf_range(2.0, 7.0), randf_range(-6.0, 2.0))
					game.sparks.append({"at": at, "v": v, "life": 12, "cool": true})
		if ev.type == "weapon_drop":
			game._callout("DISARMED!", Vector2(ev.x, Sim.FLOOR - ev.y - 70.0), Color.WHITE)
		if ev.type == "substitute":
			# Smoke at both ends, a log left where the Ninja was, and a streak
			# and an arrow to where it went: the eye has to find it again.
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - 60.0)
			Props.smoke(game, at)
			Props.smoke(game, to)
			game.logs.append({"at": at, "vy": -4.0, "turn": randf() * TAU, "life": 50})
			game.streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			game.found[ev.i] = 50
			game._callout("SUBSTITUTION!", Vector2(game._in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "warp":
			var at := Vector2(ev.x, Sim.FLOOR - ev.y - 60.0)
			var to := Vector2(ev.to, Sim.FLOOR - ev.to_y - 60.0)
			Props.smoke(game, at)
			Props.smoke(game, to)
			game.streaks.append({"from": at, "to": to, "life": 16, "i": ev.i})
			game._callout("TELEPORT!", Vector2(game._in_view(ev.to), Sim.FLOOR - 190.0), Color.WHITE)
		if ev.type == "clone_spawn":
			Props.smoke(game, Vector2(ev.x, Sim.FLOOR - 60.0))
			game._callout("SHADOW CLONE!", Vector2(game._in_view(ev.x), Sim.FLOOR - 190.0), SHADOW.lightened(0.4))
		if ev.type == "flash_hit" and not ev.blocked:
			Props.smoke(game, Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
			game._callout("FLASH CUT!", Vector2(game._in_view(ev.x), Sim.FLOOR - 190.0), [Color("8fe0ff"), Color("ff9aa8")][ev.i])
		if ev.type == "clone_end":
			Props.smoke(game, Vector2(ev.x, Sim.FLOOR - ev.y - 60.0))
		if ev.type == "clone_hit":
			for n in 6:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(3.0, 7.0)
				game.sparks.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y - 60.0), "v": v, "life": 12, "cool": true})
		if ev.type == "jump" and ev.get("air", false):
			# A puff where the feet pushed off the air.
			for n in 5:
				var v := Vector2((n - 2) * 1.2, 1.5)
				game.puffs.append({"at": Vector2(ev.x, Sim.FLOOR - ev.y) + v * 4.0, "v": v, "life": 16, "r": 8.0})
		if ev.type == "hazard_hit":
			game._callout("BURNED!", Vector2(ev.x, Sim.FLOOR - ev.y - 150.0), Color("ff6a00"))
		if ev.type == "hit" and ev.get("parried", false):
			var at := Vector2(ev.x, Sim.FLOOR - ev.y)
			game._callout("PERFECT PARRY!" if ev.perfect else "PARRY!", at + Vector2(0, -60), Color(0.7, 1.0, 1.0))
			game.rings.append({"at": at, "life": 14})
			for n in 10:
				var v := Vector2.from_angle(randf() * TAU) * randf_range(4.0, 9.0)
				game.sparks.append({"at": at, "v": v, "life": 14, "cool": true})
			game.shake = maxf(game.shake, 4.0)
	Sakura.effects(game)
	for q in game.sparks:
		q.at += q.v
		q.v *= 0.88
		q.life -= 1
	game.sparks = game.sparks.filter(func(q): return q.life > 0)
	for q in game.puffs:
		q.at += q.v
		q.v *= 0.9
		q.life -= 1
	game.puffs = game.puffs.filter(func(q): return q.life > 0)
	for g in game.logs:
		# The log tumbles to the floor and lies there a moment.
		g.vy += 0.7
		g.at.y = minf(Sim.FLOOR - 7.0, g.at.y + g.vy)
		g.turn = g.turn + 0.25 if g.at.y < Sim.FLOOR - 7.0 else lerp_angle(g.turn, 0.0, 0.3)
		g.life -= 1
	game.logs = game.logs.filter(func(g): return g.life > 0)
	for q in game.streaks:
		q.life -= 1
	game.streaks = game.streaks.filter(func(q): return q.life > 0)
	for i in 2:
		game.found[i] = maxi(0, game.found[i] - 1)
	for r in game.rings:
		r.life -= 1
	game.rings = game.rings.filter(func(r): return r.life > 0)
	for m in game.impacts:
		m.life -= 1
	game.impacts = game.impacts.filter(func(m): return m.life > 0)
	for g in game.ghosts:
		g.life -= 1
	game.ghosts = game.ghosts.filter(func(g): return g.life > 0)
	for c in game.callouts:
		c.life -= 1
	game.callouts = game.callouts.filter(func(c): return c.life > 0)
	game.zoom = lerpf(game.zoom, 1.0, 0.12)
	for i in 2:
		game.pop[i] *= 0.82
	for ev in game.sim.events:
		if ev.type == "ko":
			game.slowmo = 90
			game.zoom = 1.18
			var loser = game.sim.fighters[maxi(ev.i, 0)]
			game.zoom_at = Vector2(loser.x, Sim.FLOOR - loser.y - 60)
	if not game.sim.boom.is_empty() and game.sim.boom.ttl > 0:
		game.sim.boom.ttl -= 1
