extends "res://scripts/view/base.gd"
## The stickmen, what they hold, and the scenery pieces drawn with them.

## What hangs in the sky: a plain disc, or the stage's own scene.
func _sky(st: Dictionary) -> void:
	var at := Vector2(720, 110)
	match st.scene:
		"space":
			# Stars at fixed, evenly scattered spots, each twinkling at its own pace.
			for n in 80:
				var star := Vector2(fposmod(n * 0.7548777, 1.0) * 940.0 - 20.0, fposmod(n * 0.5698403, 1.0) * 330.0 - 20.0)
				var twinkle: float = 0.6 + 0.4 * sin(sim.tick * 0.05 + n * 1.7)
				draw_circle(star, 0.8 + (n % 3) * 0.5, Color(1, 1, 1, twinkle))
			_earth(at, 46.0, st.orb)
		"snow":
			# A pale sun behind haze.
			for n in 3:
				draw_circle(at, 88.0 - n * 14.0, Color(st.orb, 0.08))
			draw_circle(at, 46, st.orb)
		_:
			draw_circle(at, 46, st.orb)

## The Earth seen from the Moon: sea, land, cloud and a night side.
func _earth(at: Vector2, r: float, sea: Color) -> void:
	draw_circle(at, r + 5.0, Color(0.5, 0.75, 1.0, 0.2))
	draw_circle(at, r, sea)
	for land in [[-14, -16, 15], [-22, 6, 10], [8, -4, 12], [16, 16, 11], [-4, 24, 8], [20, -22, 7]]:
		draw_circle(at + Vector2(land[0], land[1]), land[2], Color("3f9b4b"))
	for cloud in [[30.0, -0.9, -0.2], [22.0, 0.3, 1.1], [36.0, 2.2, 2.9], [14.0, 3.6, 4.6]]:
		draw_arc(at, cloud[0], cloud[1], cloud[2], 12, Color(1, 1, 1, 0.8), 5.0)
	# The night side: from the right-hand edge in to a curved terminator.
	var night := PackedVector2Array()
	for n in 17:
		night.append(at + Vector2.from_angle(-PI / 2 + PI * n / 16.0) * r)
	for n in range(15, 0, -1):
		var a: float = -PI / 2 + PI * n / 16.0
		night.append(at + Vector2(cos(a) * r * 0.3, sin(a) * r))
	draw_colored_polygon(night, Color(0, 0, 0.06, 0.62))

func _ellipse(at: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for n in 24:
		pts.append(at + Vector2(cos(n * TAU / 24.0) * rx, sin(n * TAU / 24.0) * ry))
	draw_colored_polygon(pts, color)

func _snowball(at: Vector2, v := Vector2.ZERO) -> void:
	for n in 3:
		draw_circle(at - v * (n + 1) * 0.8, 6.0 - n * 1.5, Color(1, 1, 1, 0.3 - n * 0.08))
	draw_circle(at, 9.0, Color("9fc6e6"))
	draw_circle(at + Vector2(-1.5, -1.5), 7.0, Color.WHITE)

## The Rasengan: a spinning ball of chakra, r across its core.
func _rasengan(at: Vector2, r: float) -> void:
	draw_circle(at, r * 1.6, Color(0.3, 0.65, 1.0, 0.25))
	draw_circle(at, r, Color("4cb4ff"))
	draw_circle(at, r * 0.5, Color(1, 1, 1, 0.9))
	for n in 3:
		var turn: float = sim.tick * 0.55 + n * TAU / 3.0
		draw_arc(at, r * (0.7 + 0.3 * n), turn, turn + 2.2, 12, Color(0.85, 0.96, 1.0, 0.9), 1.5)

## A kunai with its point along d: ring, wrapped grip, leaf blade.
func _kunai(at: Vector2, d: Vector2, s := 1.0) -> void:
	var n := d.orthogonal() * s
	d *= s
	draw_line(at - d * 12.0, at, Color("3a3340"), 4.0 * s)
	draw_arc(at - d * 15.0, 3.5 * s, 0.0, TAU, 12, STEEL, 1.5 * s)
	draw_colored_polygon(PackedVector2Array([at + n * 4.5, at + d * 16.0, at - n * 4.5, at - d * 2.0]), STEEL)
	draw_line(at - d, at + d * 15.0, Color.WHITE, 1.0)

## A katana from the hand that holds it to its point: wrapped grip, guard, blade.
func _katana(hand: Vector2, point: Vector2, alpha := 1.0) -> void:
	var d := (point - hand).normalized()
	var n := d.orthogonal()
	draw_line(hand - d * 12.0, hand + d * 5.0, Color(Color("3a3340"), alpha), 5.0)
	draw_line(hand + d * 5.0 - n * 5.0, hand + d * 5.0 + n * 5.0, Color(Color("d9b24a"), alpha), 3.0)
	draw_line(hand + d * 6.0, point, Color(Color("0a0814"), alpha), 6.0)
	draw_line(hand + d * 6.0, point, Color(STEEL, alpha), 3.5)
	draw_line(hand + d * 8.0, point - d * 3.0, Color(1, 1, 1, alpha), 1.0)

## The scabbard, from its mouth back along d.
func _scabbard(mouth: Vector2, d: Vector2, alpha := 1.0) -> void:
	var end := mouth + d * Anim.SCABBARD
	draw_line(mouth, end, Color(Color("0a0814"), alpha), 10.0)
	draw_line(mouth + d, end - d, Color(Color("3a3340"), alpha), 6.0)
	draw_line(mouth + d, mouth + d * 5.0, Color(Color("d9b24a"), alpha), 6.0)

## The Ninja's mask and headband, its tails streaming behind.
func _headband(head: Vector2, lean: Callable, alpha: float) -> void:
	var cloth := Color(Color("1b1430"), alpha)
	var mask := PackedVector2Array()
	for n in 7:
		var v := Vector2.from_angle(0.1 + n * 0.3) * 11.0
		mask.append(head + lean.call(v.x, v.y))
	draw_polyline(mask, cloth, 8.0)
	var knot: Vector2 = head + lean.call(-13, -8)
	draw_line(knot, head + lean.call(13, -9), cloth, 5.0)
	for n in 2:
		var sway: float = sin(sim.tick * 0.2 + n * 1.3) * 4.0
		draw_line(knot, knot + lean.call(-17 - n * 3, -3 + n * 8 + sway), cloth, 3.0)

## Smoke where a Ninja or its clone appears or vanishes.
func _smoke(at: Vector2) -> void:
	for n in 10:
		var v := Vector2.from_angle(randf() * TAU) * randf_range(0.5, 3.0) + Vector2(0, -0.8)
		puffs.append({"at": at + v * 5.0, "v": v, "life": 26, "r": randf_range(10.0, 20.0)})

func _glow(at: Vector2, r: float, color: Color) -> void:
	r *= 1.0 + 0.12 * sin(sim.tick * 0.7)
	for n in 4:
		draw_circle(at, r * (2.0 - n * 0.35), Color(color, 0.12 + n * 0.1))
	draw_circle(at, r * 0.55, Color.WHITE)

func _bend(a: Vector2, b: Vector2, side: float) -> PackedVector2Array:
	var d := b - a
	var mid := a + d * 0.5 + d.orthogonal().normalized() * side * maxf(0.0, 26.0 - d.length() * 0.3)
	return PackedVector2Array([a, mid, b])

func _trail(pts: Array, color: Color) -> void:
	for n in range(1, pts.size()):
		if pts[n].id != pts[n - 1].id:
			continue
		var k: float = float(n) / pts.size() * pts[n].life / Anim.TRAIL_LIFE
		if pts[n].has("inner"):
			# A blade sweeps a crescent: bright where its point passed, fading toward the hilt.
			var edge := Color(color.lerp(Color.WHITE, 0.5), 0.8 * k)
			var none := Color(color, 0.0)
			draw_primitive(PackedVector2Array([pts[n - 1].inner, pts[n - 1].at, pts[n].at, pts[n].inner]), PackedColorArray([none, edge, edge, none]), PackedVector2Array())
			draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.9 * k), 3.0 * k + 1.0)
			continue
		draw_line(pts[n - 1].at, pts[n].at, Color(color, 0.45 * k), 20.0 * k + 2.0)
		draw_line(pts[n - 1].at, pts[n].at, Color(1, 1, 1, 0.7 * k), 7.0 * k + 1.0)

func _draw_impact(m: Dictionary) -> void:
	var k: float = m.life / 9.0
	if m.blocked:
		var facing := PI if m.dir > 0 else 0.0
		draw_arc(m.at, 30.0 - 12.0 * k, facing - 1.0, facing + 1.0, 16, Color(0.7, 0.9, 1.0, k), 5.0 * k + 1.0)
		return
	if m.has("cut"):
		# A blade's hit: a streak along the cut that carries on through and thins out.
		var d: Vector2 = m.cut * 52.0 * m.size
		var n: Vector2 = m.cut.orthogonal()
		var mid: Vector2 = m.at + d * (1.0 - k) * 0.5
		mid.y = minf(mid.y, Sim.FLOOR - absf(d.y))   # it stops at the floor
		for pass_no in 2:
			var w: float = (12.0 if pass_no == 0 else 5.0) * k * m.size
			var c := Color(1.0, 0.85, 0.4, 0.7 * k) if pass_no == 0 else Color(1, 1, 1, k)
			draw_primitive(PackedVector2Array([mid - d, mid + n * w, mid + d, mid - n * w]), PackedColorArray([c, c, c, c]), PackedVector2Array())
		return
	for n in 8:
		var spoke: Vector2 = Vector2.from_angle(n * TAU / 8.0 + 0.2) * m.size
		var length := 34.0 if n % 2 == 0 else 20.0
		draw_line(m.at + spoke * length * (1.0 - k), m.at + spoke * length, Color(1.0, 0.85, 0.4, k), 6.0 * k + 1.0)
	draw_circle(m.at, 15.0 * k * m.size, Color(1, 1, 1, k))

## Ricochet's push off thin air: rings draw in while he coils, then burst.
func _draw_wind(p) -> void:
	if p.state == "power" and p.move == "rico_back" and p.rico_cling > 0:
		var k: float = p.rico_cling / float(p.RICO_CLING)
		var at := Vector2(p.x - p.face * 22.0, Sim.FLOOR - p.y - 45.0)
		for n in 3:
			var q := fposmod(k * 2.0 + n / 3.0, 1.0)
			_wind_ring(at, 100.0 * (1.0 - q) + 14.0, Color(0.75, 0.95, 1.0, q), 2.0 + 4.0 * k)
	elif p.state == "attack" and p.move == "ricochet" and p.t < 24:
		var k: float = p.t / 24.0
		var at := Vector2(p.rico_from.x - p.face * 22.0, Sim.FLOOR - p.rico_from.y - 45.0)
		for n in 3:
			var r: float = 30.0 + (150.0 - n * 40.0) * sqrt(k)
			_wind_ring(at + Vector2(p.face * n * 40.0 * k, 0.0), r, Color(0.85, 0.97, 1.0, 1.0 - k), 12.0 * (1.0 - k) + 1.0)
		for n in 9:
			var d := Vector2.from_angle(PI * (0.6 + n * 0.1))   # streaks thrown backwards
			d.x *= p.face
			draw_line(at + d * (40.0 + 150.0 * k), at + d * (80.0 + 170.0 * k), Color(1, 1, 1, 1.0 - k), 3.0)

## The huge crescent a dropping heel paints.
func _crescent(p) -> void:
	if p.state != "attack" or p.move != "guillotine":
		return
	var ph: float = Anim.phase(Moves.MOVES[p.move], p.t)
	if ph < 0.75 or ph > 2.0:
		return
	var at := Vector2(p.x, Sim.FLOOR - p.y - 55.0)
	var from := -PI * 0.65 if p.face > 0 else -PI * 0.35
	var to := PI * 0.2 if p.face > 0 else -PI * 1.2
	var fade: float = 1.0 - maxf(0.0, ph - 1.0) * 0.7
	draw_arc(at, 92.0, from, to, 24, Color(Color("ff8a3d"), 0.5 * fade), 22.0, true)
	draw_arc(at, 98.0, from, to, 24, Color(Color("ffd23f"), 0.9 * fade), 8.0, true)

## The light of a burning fighter, for the additive layer.
func _fire_glow() -> void:
	for i in 2:
		var p = sim.fighters[i]
		if p.kit.get("heat", false):
			CinderFX.glow(glow, p, _skeleton(p, anims[i]), CinderFX.palette(TINTS[i]), Sim.FLOOR, sim.tick)

## A circle seen almost edge on, facing along the stage.
func _wind_ring(at: Vector2, r: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for n in 33:
		var a := n * TAU / 32.0
		pts.append(at + Vector2(cos(a) * r * 0.35, sin(a) * r))
	draw_polyline(pts, color, width)

func _fighter(i: int) -> void:
	if Volt.gone(sim.fighters[i]):
		return   # up in the sky
	var p = sim.fighters[i]
	_draw_wind(p)
	_crescent(p)
	# A Ninja lands out of a Substitution or a teleport still half smoke.
	var landing: bool = p.state == "power" and p.move in ["substitute", "warp"]
	var ticks := Ninja.WARP_TICKS if p.move == "warp" else Ninja.SUB_TICKS
	_body(p, anims[i], TINTS[i], clampf(0.35 + p.t / float(ticks), 0.0, 1.0) if landing else 1.0)

## A shadow clone: its owner's figure in violet, flickering as its time runs out,
## under a bar of the health it has left.
func _shade(c: Dictionary) -> void:
	if shades.has(c.owner) and (c.life > 60 or (c.life / 4) % 2 == 0):
		_body(c.body, shades[c.owner], SHADOW.darkened(0.5), 0.8)
		# Its health, over its head.
		var bar := Rect2(c.body.x - 20.0, Sim.FLOOR - c.body.y - 136.0, 40.0, 4.0)
		draw_rect(bar.grow(1.5), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(bar.position, Vector2(bar.size.x * c.body.hp / c.body.max_hp, bar.size.y)), SHADOW.lightened(0.4))

const Data := preload("res://scripts/anim/anim_data.gd")
const KICK_GOLD := Color("ffd23f")
const KICK_HAIR := Color("a24a2c")
const KICK_INK := Color("0a0814")

## Segment by segment with round joints, so a sharp bend does not spike.
func _stroke(pts: PackedVector2Array, color: Color, width: float) -> void:
	if color.a < 1.0:   # faded, it must be one shape or the overlaps bead it
		for shape in Geometry2D.offset_polyline(pts, width * 0.5, Geometry2D.JOIN_ROUND, Geometry2D.END_ROUND):
			if not Geometry2D.is_polygon_clockwise(shape):
				draw_colored_polygon(shape, color)
		return
	for n in range(1, pts.size()):
		draw_line(pts[n - 1], pts[n], color, width, true)
	for pt in pts:
		draw_circle(pt, width * 0.5, color)

func _oval(c: Vector2, rx: float, ry: float, color: Color) -> void:
	var pts := PackedVector2Array()
	for n in 24:
		pts.append(c + Vector2(cos(n * TAU / 24.0) * rx, sin(n * TAU / 24.0) * ry))
	draw_colored_polygon(pts, color)

## A gold shoe on the end of a leg: flat on the floor, or pointed along a kick.
func _shoe(leg: PackedVector2Array, face: float, ground: float, color: Color, toe := Vector2.ZERO) -> void:
	var foot: Vector2 = leg[-1]
	var shin: Vector2 = foot - leg[-2]
	# A back foot on the ground still points its toes forward.
	var planted := foot.y >= ground - 2.0 and shin.x * face < 0.0
	var dir := Vector2(face, 0.0) if planted or absf(shin.x) < absf(shin.y) else shin.normalized()
	if toe != Vector2.ZERO:   # turning over: the way the toes point is given
		dir = Vector2(toe.x * face, toe.y)
	var pts := PackedVector2Array([foot - dir * 3.0, foot + dir * 11.0])
	_stroke(pts, Color(KICK_INK, color.a), 15.0)
	_stroke(pts, color, 9.0)

func _hair(head: Vector2, face: float, tilt: float, alpha: float, color := KICK_HAIR) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(13, -7), Vector2(17, -17), Vector2(5, -21), Vector2(-8, -20), Vector2(-23, -13), Vector2(-16, -10), Vector2(-21, 1), Vector2(-13, -2), Vector2(-9, -9), Vector2(3, -10)]:
		var r: Vector2 = v.rotated(tilt)
		pts.append(head + Vector2(r.x * face, r.y))
	draw_colored_polygon(pts, Color(color, alpha))
	pts.append(pts[0])
	draw_polyline(pts, Color(KICK_INK, alpha), 2.5, true)

## The Kicker's round hand mirror, held at `hand`. `angle` spins it about the
## middle of the glass, where he looks back out of it in `tint`, and `size`
## shrinks it about the same point when it is far away.
func _mirror(hand: Vector2, face: float, angle: float, tint: Color, size := 1.0) -> void:
	var middle := Vector2(3.0, -19.0)
	var at := func(x: float, y: float) -> Vector2:
		var v := (Vector2(x, y) - middle).rotated(angle) * size + middle
		return hand + Vector2(v.x * face, v.y)
	var grip := PackedVector2Array([at.call(0, 6), at.call(2.5, -4)])
	_stroke(grip, KICK_INK, 9.0 * size)
	_stroke(grip, KICK_GOLD, 5.0 * size)
	for knob in [[at.call(0, 7), 3.5], [at.call(2.5, -4), 3.5], [at.call(3, -35), 3.0]]:
		draw_circle(knob[0], (knob[1] + 1.8) * size, KICK_INK)
		draw_circle(knob[0], knob[1] * size, KICK_GOLD)
	var c: Vector2 = at.call(3, -19)
	_oval(c, 13.5 * size, 16.5 * size, KICK_INK)
	_oval(c, 12.0 * size, 15.0 * size, KICK_GOLD)
	_oval(c, 9.5 * size, 12.5 * size, KICK_GOLD.darkened(0.35))
	_oval(c, 8.5 * size, 11.5 * size, Color("a9cfe6"))
	var h := c + Vector2(-0.5 * face, 2.0) * size
	draw_circle(h, 4.8 * size, tint.lightened(0.15))
	var tuft := [Vector2(-5, -2), Vector2(-2, -7), Vector2(5, -6), Vector2(3, -3)]
	draw_colored_polygon(PackedVector2Array(tuft.map(func(v): return h + Vector2(v.x * face, v.y) * size)), KICK_HAIR)
	draw_line(h + Vector2(-3 * face, 0) * size, h + Vector2(-0.5 * face, 0) * size, Color.WHITE, 1.5 * size)
	draw_line(c + Vector2(-5.5, -1.7) * size, c + Vector2(-0.9, -8.3) * size, Color(1, 1, 1, 0.9), 1.5 * size, true)

func _body(p, anim, color: Color, alpha: float, shadow := true) -> void:
	var body := _skeleton(p, anim)
	var limbs: Array = body.limbs
	var neck: Vector2 = body.neck
	var ink := Color(Color("0a0814"), alpha)
	color.a = alpha
	if shadow:
		draw_circle(Vector2(p.x, Sim.FLOOR + 8), 22, Color(0, 0, 0, 0.3 * alpha))
	var lean := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(anim.rot)
		return Vector2(v.x * p.face, v.y)
	# The katana rides on the back while the hands are busy with a power.
	var sheathed: bool = p.kit.sword and p.state == "power" and not Anim.POWER_BLADES.has(p.move)
	if sheathed and not anim.silhouette:
		_katana(neck + lean.call(-13, -20), neck + lean.call(11, 42), alpha)
	# The Kicker's foot ribbons, behind the figure.
	if p.kit.get("kicker", false):
		for f in 2:
			for n in range(1, anim.ribbons.size()):
				var k: float = 1.0 - float(n) / anim.ribbons.size()
				draw_line(anim.ribbons[n - 1][f], anim.ribbons[n][f], Color(Color("ffd23f" if f == 0 else "ff8a3d"), 0.8 * k), 3.0 + 9.0 * k, true)
	var fiery: bool = p.kit.get("heat", false) and not anim.silhouette
	var fire: Dictionary = CinderFX.palette(color)
	if fiery:
		CinderFX.behind(self, p, body, anim.wake, fire, Sim.FLOOR, sim.tick, alpha)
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
				_stroke(limbs[n], c, 14.0 if pass_no == 0 else 8.0)
				if pass_no == 1 and (n == 1 or n == 4):
					var gold: Color = color if anim.silhouette else Color(KICK_GOLD.darkened(0.25 if n in far else 0.0), alpha)
					_shoe(limbs[n], p.face, Sim.FLOOR - p.y, gold, anim.bones.get("toe", Vector2.ZERO))
			else:
				draw_polyline(limbs[n], c, 14.0 if pass_no == 0 else 8.0, true)
		var head: Vector2 = body.head
		draw_circle(head, 18 if pass_no == 0 else 15, ink if pass_no == 0 else color)
	if fiery:
		CinderFX.cracks(self, p, body, fire, sim.tick, alpha)
		CinderFX.head(self, body.head, fire, alpha)
	# The face and headband turn with the head.
	var gaze := func(x: float, y: float) -> Vector2:
		var v := Vector2(x, y).rotated(body.tilt + anim.nod)
		return Vector2(v.x * p.face, v.y)
	if kicker:
		var way: float = p.face
		if turning and cos(anim.twist + 0.9) < 0.0:
			way = -way
		_hair(body.head, way, PI if down else body.tilt, alpha, color if anim.silhouette else KICK_HAIR)
		if anim.bones.has("comb"):
			# The forearm sweeps back over the top of the hair.
			var arm := PackedVector2Array([limbs[0][1], limbs[0][2]])
			_stroke(arm, ink, 14.0)
			_stroke(arm, color, 8.0)
		if anim.bones.has("strand"):   # one hair out of place
			var strand := PackedVector2Array()
			for v in [Vector2(5, -19), Vector2(8, -27), Vector2(14, -30), Vector2(19, -26)]:
				var r: Vector2 = v.rotated(body.tilt)
				strand.append(body.head + Vector2(r.x * way, r.y))
			_stroke(strand, ink, 4.5)
			_stroke(strand, KICK_HAIR, 2.5)
		if anim.bones.has("mirror"):
			_mirror(limbs[3][2], p.face, 0.0, color)
	if p.kit.sword:
		_headband(body.head, gaze, alpha)
	if turning:
		# Flat palms, so the arms never read as legs.
		for hand in [limbs[0][2], limbs[3][2]]:
			draw_line(hand - Vector2(6, 0), hand + Vector2(6, 0), ink, 11.0)
			draw_line(hand - Vector2(5, 0), hand + Vector2(5, 0), color, 6.0)
		# The face goes round the head, and is out of sight from behind.
		if sin(anim.twist + 0.9) > -0.2:
			var look: float = cos(anim.twist + 0.9) * p.face
			draw_line(body.head + Vector2(look * 5.0, 4.0), body.head + Vector2(look * 13.0, 2.0), Color(1, 1, 1, alpha), 4)
	elif down:
		draw_line(body.head + gaze.call(4, 4), body.head + gaze.call(13, 2), Color(1, 1, 1, alpha), 4)
	else:
		draw_line(body.head + gaze.call(3, -4), body.head + gaze.call(14, -3), Color(fire.coal, alpha) if fiery else Color(1, 1, 1, alpha), 4)
	var mouth: Vector2 = limbs[2][1] + lean.call(Anim.MOUTH.x, Anim.MOUTH.y)
	var back := Vector2.from_angle(deg_to_rad(Anim.SHEATHED))
	if p.kit.sword and anim.silhouette:
		pass
	elif p.kit.sword and anim.stowed:
		_katana(mouth, mouth + lean.call(back.x, back.y) * Anim.BLADE, alpha)
	elif p.kit.sword and not sheathed:
		var point: Vector2 = anim.tip(p) + body.rattle
		point.y = minf(point.y, Sim.FLOOR)
		_katana(limbs[3][2], point, alpha)
	if anim.scabbard > 0.0:
		# The scabbard, at the hip, over as much of the blade as is still in it.
		_scabbard(mouth, lean.call(back.x, back.y), alpha * anim.scabbard)
	if anim.striking(p) and not Anim.BLADES.has(p.move):
		_glow(anim.joint(p, anim.striking_joint(p)), 7, color)

## Screen positions of a fighter's limbs and head for its current pose.
func _skeleton(p, anim) -> Dictionary:
	# The struck fighter rattles during hit-stop.
	var rattle := Vector2.ZERO
	if sim.freeze > 0 and p.state in ["hitstun", "blockstun", "launched"]:
		rattle.x = minf(sim.freeze, 5.0) * (1.0 if sim.tick % 2 == 0 else -1.0)
	if not anim.bones.is_empty():
		var posed := _on_screen(p, anim.bones)
		var nape: Vector2 = posed[2][0]
		var lift := Vector2(4, -16).rotated(anim.bow)
		return {"limbs": posed, "neck": nape, "head": nape + Vector2(lift.x * p.face, lift.y), "tilt": anim.bow, "rattle": rattle}
	var at := func(j: int) -> Vector2: return anim.joint(p, j) + rattle
	var neck: Vector2 = at.call(0)
	var hip: Vector2 = at.call(2)
	var knee: float = 0.0 if str(p.move).begins_with("cyclone") and p.state == "attack" else 1.0
	var elbow: float = knee   # straight arms hold him up in the Cyclone
	var limbs := [_bend(neck, at.call(6), -p.face * elbow), _bend(hip, at.call(10), p.face * knee),
		PackedVector2Array([neck, hip]), _bend(neck, at.call(4), -p.face * elbow), _bend(hip, at.call(8), p.face * knee)]
	var tilt: float = anim.rot + anim.bow
	if anim.cross > 0.0:
		var stance := _on_screen(p, Data.joints(Data.FIGURE_FOUR))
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
func _on_screen(p, bones: Dictionary) -> Array:
	var on := func(key: String) -> Vector2:
		var v: Vector2 = bones[key]
		return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)
	var out: Array = []
	for keys in [["neck", "fe", "fh"], ["hip", "fk", "ff"], ["neck", "hip"], ["neck", "ne", "nh"], ["hip", "nk", "nf"]]:
		out.append(PackedVector2Array(keys.map(on)))
	return out

## Fading silhouettes behind dashes, air chases and finishers.
func _leave_ghosts() -> void:
	for i in 2:
		var p = sim.fighters[i]
		var finisher: bool = anims[i].striking(p) and Moves.MOVES[p.move].name != ""
		if (p.state == "dash" or p.chasing or p.flare > 0 or finisher) and sim.tick % 3 == 0:
			var body := _skeleton(p, anims[i])
			ghosts.append({"limbs": body.limbs, "head": body.head, "i": i, "life": 12})

func _draw_ghost(g: Dictionary) -> void:
	var tint: Color = TINTS[g.i]
	if sim.fighters[g.i].kit.get("heat", false):
		tint = CinderFX.palette(tint).mid
	var color := Color(tint, g.life / 30.0)
	for limb in g.limbs:
		draw_polyline(limb, color, 8.0)
	draw_circle(g.head, 15, color)

## A pickup: a green bean, a golden orb or a kunai, bobbing, blinking when about to vanish.
func _item(it: Dictionary) -> void:
	if it.ttl < 120 and (it.ttl / 6) % 2 == 0:
		return
	var at := Vector2(it.x, Sim.FLOOR - it.y - 14.0 - 3.0 * sin(sim.tick * 0.12))
	if it.kind == "kunai":
		# Point down, as if stuck in the ground.
		_glow(at, 14.0, Color("9db4ff"))
		_kunai(at + Vector2(-3.0, -6.0), Vector2(0.3, 0.954), 1.3)
	elif it.kind == "senzu":
		_glow(at, 16.0, Color("7dff7d"))
		draw_circle(at, 7.0, Color("4fbf3a"))
		draw_arc(at, 7.0, 0.0, TAU, 16, Color("d6ffb0"), 2.0)
	else:
		_glow(at, 20.0, Color("ffd23f"))
		draw_circle(at, 9.0, Color("ffe680"))
		draw_arc(at, 9.0, 0.0, TAU, 16, Color.WHITE, 2.0)

## The geyser's telegraph: the floor glows and pulses faster as the eruption nears.
func _geyser_warning() -> void:
	var hz: Dictionary = sim.hazard
	if hz.is_empty() or Hazards.erupting(hz):
		return
	var k: float = float(hz.t) / Hazards.WARN
	var pulse: float = 0.5 + 0.5 * sin(hz.t * (0.15 + 0.5 * k))
	var left := Vector2(hz.x - Hazards.REACH, Sim.FLOOR)
	var wide: float = Hazards.REACH * 2.0
	# A faint column shows exactly where the lava will rise.
	draw_rect(Rect2(left.x, -20.0, wide, Sim.FLOOR + 20.0), Color(1.0, 0.4, 0.05, 0.06 + 0.14 * k * pulse))
	draw_rect(Rect2(left, Vector2(wide, 14.0)), Color(1.0, 0.35, 0.05, 0.45 + 0.5 * pulse))
	draw_line(left, left + Vector2(wide, 0.0), Color(1.0, 0.85, 0.35, 0.6 + 0.4 * pulse), 5.0)
	_text("!", hz.x - 50.0, Sim.FLOOR - 200.0, 44, Color(1.0, 0.8, 0.2, 0.5 + 0.5 * pulse), 100)
	# Embers rise from the crack.
	for n in 6:
		var rise: float = fmod(hz.t * 2.0 + n * 23.0, 90.0)
		var x: float = hz.x + (n - 2.5) * Hazards.REACH * 0.36
		draw_circle(Vector2(x, Sim.FLOOR - rise), 2.5, Color(1.0, 0.6, 0.1, k * (1.0 - rise / 90.0)))

## The eruption: a column of lava that shoots up, then thins out and fades.
func _geyser() -> void:
	var hz: Dictionary = sim.hazard
	if not Hazards.erupting(hz):
		return
	var k: float = float(hz.t - Hazards.WARN) / Hazards.ACTIVE
	var height: float = 460.0 * minf(1.0, k * 5.0)
	var fade: float = minf(1.0, (1.0 - k) * 3.0)
	for layer in [[1.0, Color("c1280a")], [0.7, Color("ff6a00")], [0.4, Color("ffd23f")], [0.15, Color.WHITE]]:
		var w: float = Hazards.REACH * 2.0 * layer[0] * (1.0 + 0.06 * sin(sim.tick * 0.9 + layer[0] * 7.0))
		draw_rect(Rect2(hz.x - w * 0.5, Sim.FLOOR - height, w, height), Color(layer[1], fade * 0.85))
