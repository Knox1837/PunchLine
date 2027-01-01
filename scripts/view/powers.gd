extends "res://scripts/view/cinematics.gd"
## Beams, projectiles and other powers in the world, and their glow.

func _world_fx() -> void:
	for it in sim.items:
		_item(it)
	_geyser()
	for p in sim.fighters:
		var hands := _hands(p)
		if p.move == "kame_charge":
			FX.charge(self, hands - Vector2(p.face * 84, -18), 8 + 18 * p.charge, sim.tick)
		elif p.move == "kame_fire":
			FX.beam(self, hands, p.face, _beam_length(p), _beam_width(p), sim.tick, _beam_color(p))
	if _beams_locked():
		FX.clash(self, _clash_at(), _clash_size(), sim.tick)
	for b in sim.projectiles:
		var c: Color = [Color("38b6ff"), Color("ff4d6d")][b.owner]
		if b.get("dragon", false):
			VoltFX.dragon(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick, absf(b.x - b.x0))
			continue
		if b.get("spear", false):
			VoltFX.spear(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick)
			continue
		if b.get("spark", false):
			VoltFX.spark(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), sim.tick)
			continue
		FX.blast(self, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, sim.tick)
	_draw_lightning()
	for i in 2:
		_volt_shapes(i)
	_cages(true)
	for i in 2:
		var p = sim.fighters[i]
		# The ball being packed, in the throwing hand.
		if p.move == "snowball" and p.t >= 7 and p.t < Snow.SCOOP:
			_snowball(anims[i].joint(p, 4))
	for b in sim.snowballs:
		_snowball(Vector2(b.x, Sim.FLOOR - b.y), Vector2(b.vx, -b.vy))
	for i in 2:
		var p = sim.fighters[i]
		# The weapon in hand, point up until it is thrown.
		if p.weapon != "" or (p.state == "power" and p.move == "kunai_throw" and p.t < Weapons.RELEASE):
			_kunai(anims[i].joint(p, 4), Vector2(p.face * 0.5, -0.866))
		# The Rasengan in the free hand: growing as it forms, flickering as it fades.
		var forming: bool = p.state == "power" and p.move == "rasengan_form"
		var thrusting: bool = p.state == "attack" and p.move in ["rasengan", "air_rasengan"] \
				and p.t <= int(Moves.MOVES[p.move].startup) + int(Moves.MOVES[p.move].hold)
		if forming:
			_rasengan(anims[i].joint(p, 6), 3.0 + 9.0 * p.t / float(Ninja.RASEN_FORM))
		elif thrusting:
			_rasengan(anims[i].joint(p, 6), 17.0)
		elif p.rasengan > 60 or (p.rasengan > 0 and (p.rasengan / 4) % 2 == 0):
			_rasengan(anims[i].joint(p, 6), 12.0)
	for b in sim.thrown:
		var at := Vector2(b.x, Sim.FLOOR - b.y)
		var d := Vector2(signf(b.vx), 0.0)
		draw_line(at - d * 46.0, at - d * 16.0, Color(1, 1, 1, 0.35), 2.0)
		_kunai(at, d, 1.2)
	for p in sim.fighters:
		if p.move == "volcano" and sim.cine.is_empty():
			if p.t < Powers.VOLCANO_WARN:
				FX.volcano_warning(self, _volcano_edge(p), p.face, Sim.FLOOR, float(p.t) / Powers.VOLCANO_WARN, sim.tick)
			elif p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				FX.volcano(self, _eyes(p), _volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, sim.tick)
				# Whoever is caught in it still shows through.
				_fighter(1 - sim.idx_of(p))
	for p in sim.fighters:
		if _lasering(p):
			FX.optic(self, _eyes(p), _beam_end(p), sim.tick)
	if not sim.bomb.is_empty():
		FX.bomb(self, Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 48, sim.tick)
	for p in sim.fighters:
		if p.move == "bomb_charge":
			FX.bomb(self, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, sim.tick)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		FX.explosion(self, Vector2(sim.boom.x, Sim.FLOOR), 1.0 - sim.boom.ttl / 20.0, sim.tick)

## Textured light for the powers, drawn on the additive layer.
func _draw_glow() -> void:
	if Clash.in_cutscene(sim):
		_close_up_glow()
		return
	if not sim.cine.is_empty():
		if sim.cine.get("kind", "") == "":   # only the Volcano Beam's has a glow
			_volcano_glow()
		return
	glow.draw_set_transform(view_offset, 0.0, Vector2.ONE * view_scale)
	_volt_glow()
	_fire_glow()
	if _beams_locked():
		FX.clash_glow(glow, _clash_at(), _clash_size(), sim.tick)
	for i in 2:
		var p = sim.fighters[i]
		var feet := Vector2(p.x, Sim.FLOOR - p.y)
		if p.overdrive > 0:
			FX.aura_glow(glow, feet, Color("ff5a00"), 0.55, sim.tick)
		if p.move == "powerup":
			FX.aura_glow(glow, feet, Color("ffc52f"), 0.7, sim.tick)
		elif p.move in ["kame_charge", "bomb_charge"]:
			FX.aura_glow(glow, feet, Color("3f9dff"), p.charge, sim.tick)
		if p.move == "kame_charge":
			FX.charge_glow(glow, _hands(p) - Vector2(p.face * 84, -18), 8 + 18 * p.charge, sim.tick)
		elif p.move == "kame_fire":
			FX.beam_glow(glow, _hands(p), p.face, _beam_length(p), _beam_width(p), sim.tick, _beam_color(p))
		elif p.move == "bomb_charge":
			FX.bomb_glow(glow, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, sim.tick)
	for b in sim.projectiles:
		var c: Color = [Color("2f8dff"), Color("ff2f55")][b.owner]
		if b.get("spark", false):
			c = Color("7df9ff")
		FX.blast_glow(glow, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, sim.tick)
	for p in sim.fighters:
		if p.move == "volcano" and p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
			FX.volcano_glow(glow, _eyes(p), _volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, sim.tick)
	for p in sim.fighters:
		if _lasering(p):
			FX.optic_glow(glow, _eyes(p), _beam_end(p), sim.tick)
	if not sim.bomb.is_empty():
		FX.bomb_glow(glow, Vector2(sim.bomb.x, Sim.FLOOR - sim.bomb.y), 48, sim.tick)
	if not sim.boom.is_empty() and sim.boom.ttl > 0:
		FX.explosion_glow(glow, Vector2(sim.boom.x, Sim.FLOOR), 1.0 - sim.boom.ttl / 20.0, sim.tick)
