extends "res://scripts/fighters/look.gd"
## What only the Kicker wears and leaves behind: shoes, hair, mirror and the wind of his moves.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const Moves := Screen.Moves
const Figure := preload("res://scripts/view/figure.gd")

const KICK_GOLD := Color("ffd23f")
const KICK_HAIR := Color("a24a2c")
const KICK_INK := Color("0a0814")


## Ricochet's push off thin air: rings draw in while he coils, then burst.
static func draw_wind(game: Screen, p) -> void:
	# Gold when a wall made it cheaper.
	var coil := Color(1.0, 0.82, 0.3) if p.rico_wall else Color(0.75, 0.95, 1.0)
	var burst := Color(1.0, 0.88, 0.45) if p.rico_wall else Color(0.85, 0.97, 1.0)
	if p.state == "power" and p.move == "rico_back" and p.rico_cling > 0:
		var k: float = p.rico_cling / float(p.RICO_CLING)
		var at := Vector2(p.x - p.face * 22.0, Sim.FLOOR - p.y - 45.0)
		for n in 3:
			var q := fposmod(k * 2.0 + n / 3.0, 1.0)
			wind_ring(game, at, 100.0 * (1.0 - q) + 14.0, Color(coil, q), 2.0 + 4.0 * k)
	elif p.state == "attack" and p.move == "ricochet" and p.t < 24:
		var k: float = p.t / 24.0
		var at := Vector2(p.rico_from.x - p.face * 22.0, Sim.FLOOR - p.rico_from.y - 45.0)
		for n in 3:
			var r: float = 30.0 + (150.0 - n * 40.0) * sqrt(k)
			wind_ring(game, at + Vector2(p.face * n * 40.0 * k, 0.0), r, Color(burst, 1.0 - k), 12.0 * (1.0 - k) + 1.0)
		for n in 9:
			var d := Vector2.from_angle(PI * (0.6 + n * 0.1))   # streaks thrown backwards
			d.x *= p.face
			game.draw_line(at + d * (40.0 + 150.0 * k), at + d * (80.0 + 170.0 * k), Color(1, 1, 1, 1.0 - k), 3.0)


## A circle seen almost edge on, facing along the stage.
static func wind_ring(game: Screen, at: Vector2, r: float, color: Color, width: float) -> void:
	var pts := PackedVector2Array()
	for n in 33:
		var a := n * TAU / 32.0
		pts.append(at + Vector2(cos(a) * r * 0.35, sin(a) * r))
	game.draw_polyline(pts, color, width)


## The huge crescent a dropping heel paints.
static func crescent(game: Screen, p) -> void:
	if p.state != "attack" or p.move != "guillotine":
		return
	var ph: float = Anim.phase(Moves.MOVES[p.move], p.t)
	if ph < 0.75 or ph > 2.0:
		return
	var at := Vector2(p.x, Sim.FLOOR - p.y - 55.0)
	var from := -PI * 0.65 if p.face > 0 else -PI * 0.35
	var to := PI * 0.2 if p.face > 0 else -PI * 1.2
	var fade: float = 1.0 - maxf(0.0, ph - 1.0) * 0.7
	game.draw_arc(at, 92.0, from, to, 24, Color(Color("ff8a3d"), 0.5 * fade), 22.0, true)
	game.draw_arc(at, 98.0, from, to, 24, Color(Color("ffd23f"), 0.9 * fade), 8.0, true)


## A gold shoe on the end of a leg: flat on the floor, or pointed along a kick.
static func shoe(game: Screen, leg: PackedVector2Array, face: float, ground: float, color: Color, toe := Vector2.ZERO) -> void:
	var foot: Vector2 = leg[-1]
	var shin: Vector2 = foot - leg[-2]
	# A back foot on the ground still points its toes forward.
	var planted := foot.y >= ground - 2.0 and shin.x * face < 0.0
	var dir := Vector2(face, 0.0) if planted or absf(shin.x) < absf(shin.y) else shin.normalized()
	if toe != Vector2.ZERO:   # turning over: the way the toes point is given
		dir = Vector2(toe.x * face, toe.y)
	var pts := PackedVector2Array([foot - dir * 3.0, foot + dir * 11.0])
	Figure.stroke(game, pts, Color(KICK_INK, color.a), 15.0)
	Figure.stroke(game, pts, color, 9.0)


static func hair(game: Screen, head: Vector2, face: float, tilt: float, alpha: float, color := KICK_HAIR) -> void:
	var pts := PackedVector2Array()
	for v in [Vector2(13, -7), Vector2(17, -17), Vector2(5, -21), Vector2(-8, -20), Vector2(-23, -13), Vector2(-16, -10), Vector2(-21, 1), Vector2(-13, -2), Vector2(-9, -9), Vector2(3, -10)]:
		var r: Vector2 = v.rotated(tilt)
		pts.append(head + Vector2(r.x * face, r.y))
	game.draw_colored_polygon(pts, Color(color, alpha))
	pts.append(pts[0])
	game.draw_polyline(pts, Color(KICK_INK, alpha), 2.5, true)


## The Kicker's round hand mirror, held at `hand`. `angle` spins it about the
## middle of the glass, where he looks back out of it in `tint`, and `size`
## shrinks it about the same point when it is far away.
static func mirror(game: Screen, hand: Vector2, face: float, angle: float, tint: Color, size := 1.0) -> void:
	var middle := Vector2(3.0, -19.0)
	var at := func(x: float, y: float) -> Vector2:
		var v := (Vector2(x, y) - middle).rotated(angle) * size + middle
		return hand + Vector2(v.x * face, v.y)
	var grip := PackedVector2Array([at.call(0, 6), at.call(2.5, -4)])
	Figure.stroke(game, grip, KICK_INK, 9.0 * size)
	Figure.stroke(game, grip, KICK_GOLD, 5.0 * size)
	for knob in [[at.call(0, 7), 3.5], [at.call(2.5, -4), 3.5], [at.call(3, -35), 3.0]]:
		game.draw_circle(knob[0], (knob[1] + 1.8) * size, KICK_INK)
		game.draw_circle(knob[0], knob[1] * size, KICK_GOLD)
	var c: Vector2 = at.call(3, -19)
	Figure.oval(game, c, 13.5 * size, 16.5 * size, KICK_INK)
	Figure.oval(game, c, 12.0 * size, 15.0 * size, KICK_GOLD)
	Figure.oval(game, c, 9.5 * size, 12.5 * size, KICK_GOLD.darkened(0.35))
	Figure.oval(game, c, 8.5 * size, 11.5 * size, Color("a9cfe6"))
	var h := c + Vector2(-0.5 * face, 2.0) * size
	game.draw_circle(h, 4.8 * size, tint.lightened(0.15))
	var tuft := [Vector2(-5, -2), Vector2(-2, -7), Vector2(5, -6), Vector2(3, -3)]
	game.draw_colored_polygon(PackedVector2Array(tuft.map(func(v): return h + Vector2(v.x * face, v.y) * size)), KICK_HAIR)
	game.draw_line(h + Vector2(-3 * face, 0) * size, h + Vector2(-0.5 * face, 0) * size, Color.WHITE, 1.5 * size)
	game.draw_line(c + Vector2(-5.5, -1.7) * size, c + Vector2(-0.9, -8.3) * size, Color(1, 1, 1, 0.9), 1.5 * size, true)

# --- The drawing hooks ---

const LEGGED := {"block": "leg_block", "parry": "leg_parry"}   # it guards with a leg

## Its foot ribbons.
static func under(game, _p, anim, _body: Dictionary, _color: Color, _alpha: float) -> void:
	for f in 2:
		for n in range(1, anim.ribbons.size()):
			var k: float = 1.0 - float(n) / anim.ribbons.size()
			game.draw_line(anim.ribbons[n - 1][f], anim.ribbons[n][f], Color(Color("ffd23f" if f == 0 else "ff8a3d"), 0.8 * k), 3.0 + 9.0 * k, true)

## Round joints, and gold shoes on the legs.
static func limb(game, p, anim, pts: PackedVector2Array, n: int, pass_no: int, c: Color, color: Color, alpha: float, far: bool) -> void:
	Figure.stroke(game, pts, c, 14.0 if pass_no == 0 else 8.0)
	if pass_no == 1 and (n == 1 or n == 4):
		var gold: Color = color if anim.silhouette else Color(KICK_GOLD.darkened(0.25 if far else 0.0), alpha)
		shoe(game, pts, p.face, Sim.FLOOR - p.y, gold, anim.bones.get("toe", Vector2.ZERO))

static func head(game, p, anim, body: Dictionary, ink: Color, color: Color, alpha: float, turning: bool, down: bool) -> void:
	var limbs: Array = body.limbs
	var way: float = p.face
	if turning and cos(anim.twist + 0.9) < 0.0:
		way = -way
	hair(game, body.head, way, PI if down else body.tilt, alpha, color if anim.silhouette else KICK_HAIR)
	if anim.bones.has("comb"):
		# The forearm sweeps back over the top of the hair.
		var arm := PackedVector2Array([limbs[0][1], limbs[0][2]])
		Figure.stroke(game, arm, ink, 14.0)
		Figure.stroke(game, arm, color, 8.0)
	if anim.bones.has("strand"):   # one hair out of place
		var strand := PackedVector2Array()
		for v in [Vector2(5, -19), Vector2(8, -27), Vector2(14, -30), Vector2(19, -26)]:
			var r: Vector2 = v.rotated(body.tilt)
			strand.append(body.head + Vector2(r.x * way, r.y))
		Figure.stroke(game, strand, ink, 4.5)
		Figure.stroke(game, strand, KICK_HAIR, 2.5)
	if anim.bones.has("mirror"):
		mirror(game, limbs[3][2], p.face, 0.0, color)

## Upside down, the head hangs on past the neck.
static func fix_head(p, head_at: Vector2, tilt: float, neck: Vector2, hip: Vector2) -> Array:
	if p.state == "attack" and neck.y > hip.y:
		return [neck + (neck - hip).normalized() * 16.0, Vector2((neck.x - hip.x) * p.face, neck.y - hip.y).angle() + PI / 2.0]
	return [head_at, tilt]

static func closeup_head(game, _tint: Color) -> void:
	hair(game, Vector2.ZERO, -1.0, 0.0, 1.0)

static func ready_line(game, p, x: float, _tint: Color, ready: bool) -> void:
	if ready and p.ki >= 100.0:
		game._text("ECLIPSE READY:  BLOCK + KI", x, 74, 13, Color("c79bff"), 370)

# --- The posing hooks ---

## Into the figure four while he stands idle, and quickly out of it to act.
static func record(anim, p, sim) -> void:
	var idle: bool = anim.forced == "" and p.state == "normal" and absf(p.vx) < 0.1 and p.y <= 0.0 \
		and not p.blocking and not Anim.HOLDS.has(p.move) and anim.parry_ttl == 0 and anim.burst_ttl == 0 \
		and (p.hp > 0 or sim.winner == "")
	if anim.last_hp < 0:   # a fresh round starts in it
		anim.cross = 1.0 if idle else 0.0
	else:
		anim.cross = move_toward(anim.cross, 1.0 if idle else 0.0, 0.12 if idle else 0.34)

## Folded arms at rest, and his handstand moves, worked out tick by tick.
static func shape(anim, p) -> void:
	if p.state == "normal" and absf(p.vx) < 0.1 and not p.blocking and anim.parry_ttl == 0:
		anim.pose[4] = 14.0
		anim.pose[5] = -74.0
		anim.pose[6] = -10.0
		anim.pose[7] = -72.0
	if p.state == "power" and p.move == "leap":
		if p.t < 14:
			anim.pose = [10, -66, -4, -34, -22, -50, -28, -46, 20, 0, -20, 0]
			anim.rot = 0.0
		else:
			# Tucked through one full forward flip.
			var k: float = clampf((p.t - 14) / 30.0, 0.0, 1.0)
			anim.pose = [6, -82, 0, -52, 20, -58, 14, -54, 24, -36, 10, -30]
			anim.rot = wrapf(TAU * k, -PI, PI)
			anim.ribbons.push_front([anim.joint(p, 8), anim.joint(p, 10)])
			if anim.ribbons.size() > 9:
				anim.ribbons.pop_back()
		return
	if p.state == "power" and p.move == "rico_back":
		# A tucked back flip, then a kick off thin air.
		var coiled: bool = p.rico_cling > 0
		anim.pose = [6, -82, 0, -52, 20, -58, 14, -54, 24, -36, 10, -30]   # stays tucked: he only touches off
		anim.rot = 0.0 if coiled else wrapf(-TAU * minf(1.0, p.t / 8.0), -PI, PI)
		return
	if p.state == "power" and p.move == "leap_land":
		anim.pose = [12, -62, -2, -30, 30, -18, -20, -40, 30, 0, -22, 0]
		anim.rot = 0.0
	if p.state == "attack" and p.move in ["heel_drop", "ricochet"]:
		if p.move == "ricochet":
			# Nose down along the dive, level again once it has landed a hit or run out.
			anim.rot = 0.3 if p.rico_air and p.flying() else 0.0
		anim.ribbons.push_front([anim.joint(p, 8), anim.joint(p, 10)])
		if anim.ribbons.size() > 9:
			anim.ribbons.pop_back()
		return
	var flips: bool = p.state == "attack" and (p.move.begins_with("cyclone") or p.move.begins_with("barrage"))
	if not flips:
		if p.state == "attack":
			_flourish(anim, p)
		else:
			anim.ribbons.clear()
		return
	anim.rot = 0.0
	var second: bool = p.move in ["cyclone_rise", "barrage_end"]
	var tick: float = p.t + ((42.0 if p.move.begins_with("cyclone") else 36.0) if second else 0.0)
	var over: float = smoothstep(0.0, 9.0, tick) * (1.0 - smoothstep(60.0 if p.move.begins_with("cyclone") else 48.0, 74.0 if p.move.begins_with("cyclone") else 68.0, tick))
	var q: Array = []
	var feet: Array = []
	if p.move.begins_with("cyclone"):
		# A steady handstand. The hips stay put and only the split legs turn,
		# one flat circle seen slightly from above.
		var lift: float = smoothstep(40.0, 52.0, tick) * 22.0
		var a: float = tick * 0.30
		var hip := Vector2(0.0, -82.0 - lift)
		# The shoulders turn with the legs, a little behind them: the neck rolls
		# round the spine and the hands, across the shoulders, take turns.
		anim.twist = a - 0.6
		var neck := Vector2(cos(anim.twist) * 5.0, -46.0 - lift + sin(anim.twist) * 2.0)
		q = [neck.x, neck.y, hip.x, hip.y]
		for n in 2:
			var h: float = anim.twist + PI / 2.0 + n * PI
			var off: float = maxf(0.0, sin(h))   # the hand that is swinging round
			# Arms at full length: planted under the shoulder, or swung
				# out straight while the other one holds him up.
			q.append_array([neck.x + cos(h) * (18.0 + off * 22.0), -lift - off * 20.0])
		for n in 2:
			var b: float = a + n * PI
			feet.append(hip + Vector2(cos(b) * 58.0, -18.0 + sin(b) * 17.0))
	else:
		# One hand down, body leaning away, the legs firing in turn.
		q = [-34.0, -36.0, -2.0, -62.0, -26.0, 0.0, -10.0, -58.0]
		var heights := [-70.0, -98.0, -48.0, -86.0, -60.0]
		for n in 2:
			var beat: float = (tick - 5.0) / 7.0 + n * 0.5
			var out: float = pow(maxf(0.0, sin(beat * TAU)), 0.5)
			if second:
				out = 1.0 if n == 0 else 0.0
			var high: float = heights[posmod(int(floor(beat)) + n * 2, 5)]
			feet.append(Vector2(18.0, -96.0 + n * 10.0).lerp(Vector2(76.0, -80.0 if second else high), out))
	for n in 2:
		var stand := Vector2(18.0 if n == 0 else -18.0, 0.0)
		var foot: Vector2 = stand.lerp(feet[n], over)
		q.append_array([foot.x, foot.y])
	# Ease in from and out to standing, so nothing jumps.
	var base: Array = Anim.POSES.idle
	for n in 8:
		q[n] = lerpf(base[n], q[n], over)
	anim.pose = q
	anim.ribbons.push_front([anim.joint(p, 8), anim.joint(p, 10)])
	if anim.ribbons.size() > 9:
		anim.ribbons.pop_back()

## His ordinary kicks: the flips that turn the whole body, and the foot ribbons.
static func _flourish(anim, p) -> void:
	var ph: float = anim.phase(Moves.MOVES[p.move], p.t)
	if p.move in ["axe_kick", "guillotine"]:
		anim.rot = wrapf(TAU * smoothstep(0.1, 1.0, ph), -PI, PI)
	elif p.move == "pinwheel":
		anim.rot = wrapf(TAU * smoothstep(1.0, 2.0, ph), -PI, PI)
	if ph > 0.4 and ph < 2.2:
		var feet := [anim.joint(p, 8), anim.joint(p, 10)]
		# Hit-stop holds the feet still: do not let that swallow the ribbon.
		if anim.ribbons.is_empty() or anim.ribbons[0] != feet:
			anim.ribbons.push_front(feet)
		if anim.ribbons.size() > 9:
			anim.ribbons.pop_back()
	elif not anim.ribbons.is_empty():
		anim.ribbons.pop_back()

## The same throw to the sim, but it throws with a leg.
static func own_clip(p) -> String:
	return "leg_throw" if p.move == "throw" else ""

static func stance(_p, id: String) -> Array:
	return Anim.POSES[LEGGED.get(id, id)]
