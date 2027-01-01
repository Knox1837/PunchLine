extends RefCounted
## A fighter's body, posed and painted: the parts every character shares.

const Screen := preload("res://scripts/view/screen.gd")
const Volt := Screen.Volt
const Ninja := Screen.Ninja
const TINTS := Screen.TINTS
const SHADOW := Screen.SHADOW
const Sim := Screen.Sim
const Anim := Screen.Anim
const CinderFX := Screen.CinderFX
const Moves := Screen.Moves
const KickerLook := preload("res://scripts/fighters/kicker/look.gd")
const Props := preload("res://scripts/view/props.gd")
const NinjaLook := preload("res://scripts/fighters/ninja/look.gd")

const Data := preload("res://scripts/anim/anim_data.gd")


static func fighter(game: Screen, i: int) -> void:
	if Volt.gone(game.sim.fighters[i]):
		return   # up in the sky
	var p = game.sim.fighters[i]
	KickerLook.draw_wind(game, p)
	KickerLook.crescent(game, p)
	# A Ninja lands out of a Substitution or a teleport still half smoke.
	var landing: bool = p.state == "power" and p.move in ["substitute", "warp"]
	var ticks := Ninja.WARP_TICKS if p.move == "warp" else Ninja.SUB_TICKS
	body(game, p, game.anims[i], TINTS[i], clampf(0.35 + p.t / float(ticks), 0.0, 1.0) if landing else 1.0)


## A shadow clone: its owner's figure in violet, flickering as its time runs out,
## under a bar of the health it has left.
static func shade(game: Screen, c: Dictionary) -> void:
	if game.shades.has(c.owner) and (c.life > 60 or (c.life / 4) % 2 == 0):
		body(game, c.body, game.shades[c.owner], SHADOW.darkened(0.5), 0.8)
		# Its health, over its head.
		var bar := Rect2(c.body.x - 20.0, Sim.FLOOR - c.body.y - 136.0, 40.0, 4.0)
		game.draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.55))
		game.draw_rect(Rect2(bar.position, Vector2(bar.size.x * c.body.hp / c.body.max_hp, bar.size.y)), SHADOW.lightened(0.4))


static func body(game: Screen, p, anim, color: Color, alpha: float, shadow := true) -> void:
	var body := skeleton(game, p, anim)
	var limbs: Array = body.limbs
	var neck: Vector2 = body.neck
	var ink := Color(Color("0a0814"), alpha)
	color.a = alpha
	if shadow:
		game.draw_circle(Vector2(p.x, Sim.FLOOR + 8), 22, Color(0, 0, 0, 0.3 * alpha))
	var lean := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(anim.rot)
		return Vector2(v.x * p.face, v.y)
	# The katana rides on the back while the hands are busy with a power.
	var sheathed: bool = p.kit.sword and p.state == "power" and not Anim.POWER_BLADES.has(p.move)
	if sheathed and not anim.silhouette:
		Props.katana(game, neck + lean.call(-13, -20), neck + lean.call(11, 42), alpha)
	# The Kicker's foot ribbons, behind the figure.
	if p.kit.get("kicker", false):
		for f in 2:
			for n in range(1, anim.ribbons.size()):
				var k: float = 1.0 - float(n) / anim.ribbons.size()
				game.draw_line(anim.ribbons[n - 1][f], anim.ribbons[n][f], Color(Color("ffd23f" if f == 0 else "ff8a3d"), 0.8 * k), 3.0 + 9.0 * k, true)
	var fiery: bool = p.kit.get("heat", false) and not anim.silhouette
	var fire: Dictionary = CinderFX.palette(color)
	if fiery:
		CinderFX.behind(game, p, body, anim.wake, fire, Sim.FLOOR, game.sim.tick, alpha)
		ink = Color(fire.outer, alpha)
		color = Color(fire.coal, alpha)
	var kicker: bool = p.kit.get("kicker", false)
	# Dark outline first, then the colour.
	# Upside down the head hangs under the neck; in the Cyclone it turns too.
	# Not while he is still tipping over, or getting back up.
	var inverted: bool = neck.y > limbs[2][1].y
	var down: bool = inverted and p.state == "attack" and (str(p.move).begins_with("cyclone") or str(p.move).begins_with("barrage"))
	var turning: bool = down and str(p.move).begins_with("cyclone")
	var order := [0, 1, 2, 3, 4]
	var far := [0, 1]
	if turning and sin(anim.twist) < 0.0:
		order = [3, 4, 2, 0, 1]   # turned away: the other side is the near one
		far = [3, 4]
	if down:
		body.head = body.neck + Vector2(cos(anim.twist) * 5.0 * p.face if turning else -4.0 * p.face, 14.0)
	for pass_no in 2:
		for n in order:
			var c := ink if pass_no == 0 else (color.darkened(0.35) if n in far else color)
			if kicker:
				stroke(game, limbs[n], c, 14.0 if pass_no == 0 else 8.0)
				if pass_no == 1 and (n == 1 or n == 4):
					var gold: Color = color if anim.silhouette else Color(KickerLook.KICK_GOLD.darkened(0.25 if n in far else 0.0), alpha)
					KickerLook.shoe(game, limbs[n], p.face, Sim.FLOOR - p.y, gold, anim.bones.get("toe", Vector2.ZERO))
			else:
				game.draw_polyline(limbs[n], c, 14.0 if pass_no == 0 else 8.0, true)
		var head: Vector2 = body.head
		game.draw_circle(head, 18 if pass_no == 0 else 15, ink if pass_no == 0 else color)
	if fiery:
		CinderFX.cracks(game, p, body, fire, game.sim.tick, alpha)
		CinderFX.head(game, body.head, fire, alpha)
	# The face and headband turn with the head.
	var gaze := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(body.tilt + anim.nod)
		return Vector2(v.x * p.face, v.y)
	if kicker:
		var way: float = p.face
		if turning and cos(anim.twist + 0.9) < 0.0:
			way = -way
		KickerLook.hair(game, body.head, way, PI if down else body.tilt, alpha, color if anim.silhouette else KickerLook.KICK_HAIR)
		if anim.bones.has("comb"):
			# The forearm sweeps back over the top of the hair.
			var arm := PackedVector2Array([limbs[0][1], limbs[0][2]])
			stroke(game, arm, ink, 14.0)
			stroke(game, arm, color, 8.0)
		if anim.bones.has("strand"):   # one hair out of place
			var strand := PackedVector2Array()
			for v in [Vector2(5, -19), Vector2(8, -27), Vector2(14, -30), Vector2(19, -26)]:
				var r: Vector2 = v.rotated(body.tilt)
				strand.append(body.head + Vector2(r.x * way, r.y))
			stroke(game, strand, ink, 4.5)
			stroke(game, strand, KickerLook.KICK_HAIR, 2.5)
		if anim.bones.has("mirror"):
			KickerLook.mirror(game, limbs[3][2], p.face, 0.0, color)
	if p.kit.sword:
		NinjaLook.headband(game, body.head, gaze, alpha)
	if turning:
		# Flat palms, so the arms never read as legs.
		for hand in [limbs[0][2], limbs[3][2]]:
			game.draw_line(hand - Vector2(6, 0), hand + Vector2(6, 0), ink, 11.0)
			game.draw_line(hand - Vector2(5, 0), hand + Vector2(5, 0), color, 6.0)
		# The face goes round the head, and is out of sight from behind.
		if sin(anim.twist + 0.9) > -0.2:
			var look: float = cos(anim.twist + 0.9) * p.face
			game.draw_line(body.head + Vector2(look * 5.0, 4.0), body.head + Vector2(look * 13.0, 2.0), Color(1, 1, 1, alpha), 4)
	elif down:
		game.draw_line(body.head + gaze.call(4, 4), body.head + gaze.call(13, 2), Color(1, 1, 1, alpha), 4)
	else:
		game.draw_line(body.head + gaze.call(3, -4), body.head + gaze.call(14, -3), Color(fire.coal, alpha) if fiery else Color(1, 1, 1, alpha), 4)
	var mouth: Vector2 = limbs[2][1] + lean.call(Anim.MOUTH.x, Anim.MOUTH.y)
	var back := Vector2.from_angle(deg_to_rad(Anim.SHEATHED))
	if p.kit.sword and anim.silhouette:
		pass
	elif p.kit.sword and anim.stowed:
		Props.katana(game, mouth, mouth + lean.call(back.x, back.y) * Anim.BLADE, alpha)
	elif p.kit.sword and not sheathed:
		var point: Vector2 = anim.tip(p) + body.rattle
		point.y = minf(point.y, Sim.FLOOR)
		Props.katana(game, limbs[3][2], point, alpha)
	if anim.scabbard > 0.0:
		# The scabbard, at the hip, over as much of the blade as is still in it.
		Props.scabbard(game, mouth, lean.call(back.x, back.y), alpha * anim.scabbard)
	if anim.striking(p) and not Anim.BLADES.has(p.move):
		Props.glow(game, anim.joint(p, anim.striking_joint(p)), 7, color)


## Screen positions of a fighter's limbs and head for its current pose.
static func skeleton(game: Screen, p, anim) -> Dictionary:
	# The struck fighter rattles during hit-stop.
	var rattle := Vector2.ZERO
	if game.sim.freeze > 0 and p.state in ["hitstun", "blockstun", "launched"]:
		rattle.x = minf(game.sim.freeze, 5.0) * (1.0 if game.sim.tick % 2 == 0 else -1.0)
	if not anim.bones.is_empty():
		var posed := on_screen(game, p, anim.bones)
		var nape: Vector2 = posed[2][0]
		var lift := Vector2(4, -16).rotated(anim.bow)
		return {"limbs": posed, "neck": nape, "head": nape + Vector2(lift.x * p.face, lift.y), "tilt": anim.bow, "rattle": rattle}
	var at := func(j: int) -> Vector2: return anim.joint(p, j) + rattle
	var neck: Vector2 = at.call(0)
	var hip: Vector2 = at.call(2)
	var knee: float = 0.0 if str(p.move).begins_with("cyclone") and p.state == "attack" else 1.0
	var elbow: float = knee   # straight arms hold him up in the Cyclone
	var limbs := [bend(game, neck, at.call(6), -p.face * elbow), bend(game, hip, at.call(10), p.face * knee),
		PackedVector2Array([neck, hip]), bend(game, neck, at.call(4), -p.face * elbow), bend(game, hip, at.call(8), p.face * knee)]
	var tilt: float = anim.rot + anim.bow
	if anim.cross > 0.0:
		var stance := on_screen(game, p, Data.joints(Data.FIGURE_FOUR))
		# The upper body still breathes and sinks on landing.
		var breath := Vector2(0, anim.pose[1] - Data.POSES.idle[1])
		for n in limbs.size():
			for m in limbs[n].size():
				var high: bool = n == 0 or n == 3 or (n == 2 and m == 0)
				limbs[n][m] = limbs[n][m].lerp(stance[n][m] + rattle + (breath if high else Vector2.ZERO), anim.cross)
		neck = limbs[2][0]
		tilt += Data.CHIN_UP * anim.cross
	for limb in limbs:
		for n in limb.size():
			limb[n].y = minf(limb[n].y, Sim.FLOOR)
	var up := Vector2(4, -16).rotated(tilt)
	var head := neck + Vector2(up.x * p.face, up.y)
	if p.kit.get("kicker", false) and p.state == "attack" and neck.y > hip.y:
		head = neck + (neck - hip).normalized() * 16.0
		tilt = Vector2((neck.x - hip.x) * p.face, neck.y - hip.y).angle() + PI / 2.0
	return {"limbs": limbs, "neck": neck, "head": head, "tilt": tilt, "rattle": rattle}


## Hand-posed joints on screen, as limbs in the same order as _skeleton's.
static func on_screen(game: Screen, p, bones: Dictionary) -> Array:
	var on := func(key: String) -> Vector2:
		var v: Vector2 = bones[key]
		return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)
	var out: Array = []
	for keys in [["neck", "fe", "fh"], ["hip", "fk", "ff"], ["neck", "hip"], ["neck", "ne", "nh"], ["hip", "nk", "nf"]]:
		out.append(PackedVector2Array(keys.map(on)))
	return out

## Segment by segment with round joints, so a sharp bend does not spike.
static func stroke(game: Screen, pts: PackedVector2Array, color: Color, width: float) -> void:
	if color.a < 1.0:   # faded, it must be one shape or the overlaps bead it
		for shape in Geometry2D.offset_polyline(pts, width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if not Geometry2D.is_polygon_clockwise(shape):
				game.draw_colored_polygon(shape, color)
		return
	for n in range(1, pts.size()):
		game.draw_line(pts[n - 1], pts[n], color, width, true)
	for pt in pts:
		game.draw_circle(pt, width * 0.5, color)


static func oval(game: Screen, c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for n in 24:
		pts.append(c + Vector2(cos(n * TAU / 24.0) * rx, sin(n * TAU / 24.0) * ry))
	game.draw_colored_polygon(pts, color)


static func bend(game: Screen, a: Vector2, b: Vector2, side: float) -> PackedVector2Array:
	var d := b - a
	var mid := a + d * 0.5 + d.orthogonal().normalized() * side * maxf(0.0, 26.0 - d.length() * 0.3)
	return PackedVector2Array([a, mid, b])


## Fading silhouettes behind dashes, air chases and finishers.
static func leave_ghosts(game: Screen) -> void:
	for i in 2:
		var p = game.sim.fighters[i]
		var finisher: bool = game.anims[i].striking(p) and Moves.MOVES[p.move].name != ""
		if (p.state == "dash" or p.chasing or p.flare > 0 or finisher) and game.sim.tick % 3 == 0:
			var body := skeleton(game, p, game.anims[i])
			game.ghosts.append({"limbs": body.limbs, "head": body.head, "i": i, "life": 12})


static func draw_ghost(game: Screen, g: Dictionary) -> void:
	var tint: Color = TINTS[g.i]
	if game.sim.fighters[g.i].kit.get("heat", false):
		tint = CinderFX.palette(tint).mid
	var color := Color(tint, g.life / 30.0)
	for limb in g.limbs:
		game.draw_polyline(limb, color, 8.0)
	game.draw_circle(g.head, 15, color)
