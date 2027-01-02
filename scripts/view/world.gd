extends RefCounted
## Beams, projectiles and other powers in the world, and their glow.

const Screen := preload("res://scripts/view/screen.gd")
const FX := Screen.FX
const VoltFX := Screen.VoltFX
const Sim := Screen.Sim
const Snow := Screen.Snow
const Weapons := Screen.Weapons
const Moves := Screen.Moves
const Ninja := Screen.Ninja
const Powers := Screen.Powers
const Clash := Screen.Clash
const Backdrop := preload("res://scripts/view/backdrop.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const Props := preload("res://scripts/view/props.gd")
const Figure := preload("res://scripts/view/figure.gd")
const Cinematics := preload("res://scripts/view/cinematics.gd")
const CinderGlow := preload("res://scripts/fighters/cinder/glow.gd")
const Sakura := preload("res://scripts/fighters/ninja/sakura.gd")

static func world_fx(game: Screen) -> void:
	for it in game.sim.items:
		Backdrop.item(game, it)
	Backdrop.geyser(game)
	for p in game.sim.fighters:
		var hands := game._hands(p)
		if p.move == "kame_charge":
			FX.charge(game, hands - Vector2(p.face * 84, -18), 8 + 18 * p.charge, game.sim.tick)
		elif p.move == "kame_fire":
			FX.beam(game, hands, p.face, game._beam_length(p), game._beam_width(p), game.sim.tick, game._beam_color(p))
	if game._beams_locked():
		FX.clash(game, game._clash_at(), game._clash_size(), game.sim.tick)
	for b in game.sim.projectiles:
		var c: Color = [Color("38b6ff"), Color("ff4d6d")][b.owner]
		if b.get("dragon", false):
			VoltFX.dragon(game, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), game.sim.tick, absf(b.x - b.x0))
			continue
		if b.get("spear", false):
			VoltFX.spear(game, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), game.sim.tick)
			continue
		if b.get("spark", false):
			VoltFX.spark(game, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), game.sim.tick)
			continue
		FX.blast(game, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, game.sim.tick)
	Lightning.draw_lightning(game)
	for i in 2:
		Lightning.volt_shapes(game, i)
	Lightning.cages(game, true)
	for i in 2:
		var p = game.sim.fighters[i]
		# The ball being packed, in the throwing hand.
		if p.move == "snowball" and p.t >= 7 and p.t < Snow.SCOOP:
			Props.snowball(game, game.anims[i].joint(p, 4))
	for b in game.sim.snowballs:
		Props.snowball(game, Vector2(b.x, Sim.FLOOR - b.y), Vector2(b.vx, -b.vy))
	for i in 2:
		var p = game.sim.fighters[i]
		# The weapon in hand, point up until it is thrown.
		if p.weapon != "" or (p.state == "power" and p.move == "kunai_throw" and p.t < Weapons.RELEASE):
			var grip: Vector2 = game.anims[i].joint(p, 4)
			if p.weapon == "":   # from the pouch, and the shuriken with it
				Sakura.fan(game, grip, p.face)
			Props.kunai(game, grip, Vector2(p.face * 0.5, -0.866))
		# The Rasengan in the free hand: growing as it forms, flickering as it fades.
		var forming: bool = p.state == "power" and p.move == "rasengan_form"
		var thrusting: bool = p.state == "attack" and p.move in ["rasengan", "air_rasengan"] \
				and p.t <= int(Moves.MOVES[p.move].startup) + int(Moves.MOVES[p.move].hold)
		if forming:
			Props.rasengan(game, game.anims[i].joint(p, 6), 3.0 + 9.0 * p.t / float(Ninja.RASEN_FORM))
		elif thrusting:
			Props.rasengan(game, game.anims[i].joint(p, 6), 17.0)
		elif p.rasengan > 60 or (p.rasengan > 0 and (p.rasengan / 4) % 2 == 0):
			Props.rasengan(game, game.anims[i].joint(p, 6), 12.0)
	Sakura.petals(game)
	for b in game.sim.thrown:
		if b.kind == "volley":
			Sakura.volley(game, b)
			continue
		var at := Vector2(b.x, Sim.FLOOR - b.y)
		var d := Vector2(signf(b.vx), 0.0)
		game.draw_line(at - d * 46.0, at - d * 16.0, Color(1, 1, 1, 0.35), 2.0)
		Props.kunai(game, at, d, 1.2)
	Sakura.rain(game)
	for p in game.sim.fighters:
		if p.move == "volcano" and game.sim.cine.is_empty():
			if p.t < Powers.VOLCANO_WARN:
				FX.volcano_warning(game, game._volcano_edge(p), p.face, Sim.FLOOR, float(p.t) / Powers.VOLCANO_WARN, game.sim.tick)
			elif p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
				FX.volcano(game, game._eyes(p), game._volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, game.sim.tick)
				# Whoever is caught in it still shows through.
				Figure.fighter(game, 1 - game.sim.idx_of(p))
	for p in game.sim.fighters:
		if game._lasering(p):
			FX.optic(game, game._eyes(p), game._beam_end(p), game.sim.tick)
	if not game.sim.bomb.is_empty():
		FX.bomb(game, Vector2(game.sim.bomb.x, Sim.FLOOR - game.sim.bomb.y), 48, game.sim.tick)
	for p in game.sim.fighters:
		if p.move == "bomb_charge":
			FX.bomb(game, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, game.sim.tick)
	if not game.sim.boom.is_empty() and game.sim.boom.ttl > 0:
		FX.explosion(game, Vector2(game.sim.boom.x, Sim.FLOOR), 1.0 - game.sim.boom.ttl / 20.0, game.sim.tick)


## Textured light for the powers, drawn on the additive layer.
static func draw_glow(game: Screen) -> void:
	if Clash.in_cutscene(game.sim):
		Cinematics.close_up_glow(game)
		return
	if not game.sim.cine.is_empty():
		if game.sim.cine.get("kind", "") == "":   # only the Volcano Beam's has a glow
			Cinematics.volcano_glow(game)
		return
	game.glow.draw_set_transform(game.view_offset, 0.0, Vector2.ONE * game.view_scale)
	Lightning.volt_glow(game)
	CinderGlow.fire_glow(game)
	if game._beams_locked():
		FX.clash_glow(game.glow, game._clash_at(), game._clash_size(), game.sim.tick)
	for i in 2:
		var p = game.sim.fighters[i]
		var feet := Vector2(p.x, Sim.FLOOR - p.y)
		if p.overdrive > 0:
			FX.aura_glow(game.glow, feet, Color("ff5a00"), 0.55, game.sim.tick)
		if p.move == "powerup":
			FX.aura_glow(game.glow, feet, Color("ffc52f"), 0.7, game.sim.tick)
		elif p.move in ["kame_charge", "bomb_charge"]:
			FX.aura_glow(game.glow, feet, Color("3f9dff"), p.charge, game.sim.tick)
		if p.move == "kame_charge":
			FX.charge_glow(game.glow, game._hands(p) - Vector2(p.face * 84, -18), 8 + 18 * p.charge, game.sim.tick)
		elif p.move == "kame_fire":
			FX.beam_glow(game.glow, game._hands(p), p.face, game._beam_length(p), game._beam_width(p), game.sim.tick, game._beam_color(p))
		elif p.move == "bomb_charge":
			FX.bomb_glow(game.glow, Vector2(p.x, Sim.FLOOR - 220), 10 + 42 * p.charge, game.sim.tick)
	for b in game.sim.projectiles:
		var c: Color = [Color("2f8dff"), Color("ff2f55")][b.owner]
		if b.get("spark", false):
			c = Color("7df9ff")
		FX.blast_glow(game.glow, Vector2(b.x, Sim.FLOOR - b.y), signf(b.vx), c, game.sim.tick)
	for p in game.sim.fighters:
		if p.move == "volcano" and p.t >= Powers.VOLCANO_WARN and p.t < Powers.VOLCANO_WARN + Powers.VOLCANO_FIRE:
			FX.volcano_glow(game.glow, game._eyes(p), game._volcano_edge(p), p.face, Sim.FLOOR, p.t - Powers.VOLCANO_WARN, game.sim.tick)
	for p in game.sim.fighters:
		if game._lasering(p):
			FX.optic_glow(game.glow, game._eyes(p), game._beam_end(p), game.sim.tick)
	if not game.sim.bomb.is_empty():
		FX.bomb_glow(game.glow, Vector2(game.sim.bomb.x, Sim.FLOOR - game.sim.bomb.y), 48, game.sim.tick)
	if not game.sim.boom.is_empty() and game.sim.boom.ttl > 0:
		FX.explosion_glow(game.glow, Vector2(game.sim.boom.x, Sim.FLOOR), 1.0 - game.sim.boom.ttl / 20.0, game.sim.tick)
