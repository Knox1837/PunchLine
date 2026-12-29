extends RefCounted
## Turns one fighter's sim state into a pose. Drawing side only: never writes to the sim.
## Call update() once per unfrozen tick; during hit-stop the pose simply holds.

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")

const LYING := -PI / 2.0
const TRAIL_LIFE := 8
const TRAIL_STEPS := 4   # trail samples per tick, so fast swings stay curved
const LIMB := {"h1": 4, "h2": 6, "f1": 8, "f2": 10}

# Poses, facing right, feet at (0, 0): [neck, hip, hand1, hand2, foot1, foot2]
const POSES := {
	"idle": [2, -92, 0, -48, 24, -82, 12, -74, 20, 0, -18, 0],
	"block": [-4, -88, -4, -46, 18, -98, 20, -80, 22, 0, -20, 0],
	"parry": [8, -90, 2, -47, 44, -104, 2, -72, 30, 0, -22, 0],
	"burst": [0, -98, 0, -52, 48, -122, -46, -122, 30, 0, -30, 0],
	"dash": [26, -78, 8, -42, -24, -62, -34, -72, 32, -2, -38, -10],
	"backdash": [-18, -86, -6, -44, 24, -88, 12, -76, 28, -6, -28, -12],
	"squat": [6, -72, -4, -32, -12, -52, -18, -48, 18, 0, -18, 0],
	"rise": [4, -96, 0, -52, 18, -112, -14, -108, 12, -18, -12, -4],
	"fall": [0, -92, 0, -50, 30, -98, -28, -100, 16, -10, -14, -20],
	"cast": [10, -86, 0, -44, 52, -72, 50, -62, 30, 0, -28, 0],
	"charge": [-6, -82, -6, -42, -34, -52, -28, -46, 26, 0, -30, 0],
	"raise": [0, -94, 0, -50, 14, -152, -14, -152, 20, 0, -20, 0],
	"charge_deep": [-12, -70, -8, -32, -44, -44, -36, -36, 36, 0, -38, 0],
	"raise_high": [-8, -100, -2, -54, 22, -160, -30, -158, 24, 0, -26, 0],
	"flex": [-6, -96, 0, -50, 34, -76, -36, -76, 32, 0, -32, 0],
	"glare": [10, -90, 0, -47, -14, -58, -22, -56, 24, 0, -24, 0],
	"hurt_head": [-24, -84, -4, -46, -2, -62, -36, -66, 16, 0, -28, 0],
	"hurt_gut": [16, -78, -12, -46, 26, -50, 18, -44, 14, 0, -26, 0],
	"stagger": [-20, -86, -4, -46, -50, -104, -34, -118, 18, 0, -30, 0],
	"tumble": [-6, -88, 0, -46, 26, -96, 16, -110, 22, -14, 4, -4],
	# Laid flat by a quarter turn about the hip: x is then height, y is length.
	"down": [0, -56, 0, -12, 6, -10, 0, -96, 6, 34, -2, 40],
	"crouch": [12, -66, -4, -28, 24, -34, 4, -30, 20, 0, -18, 0],
}

# Timed clips: [phase, pose]. Phase 0 = start, 1 = the contact tick,
# 2 = end of the hold, 3 = end of recovery. A String names an entry in POSES.
const ATTACKS := {
	"jab": [
		[0.45, [-3, -90, -1, -47, 12, -80, 14, -76, 22, 0, -20, 0]],
		[1.0, [14, -90, 4, -48, 66, -90, 0, -72, 28, 0, -24, 0]],
		[2.0, [12, -90, 4, -48, 60, -89, 2, -72, 28, 0, -24, 0]],
		[3.0, "idle"],
	],
	"cross": [
		[0.45, [-5, -89, -2, -46, 30, -86, -22, -80, 22, 0, -20, 0]],
		[1.0, [20, -88, 8, -46, 6, -76, 72, -86, 30, 0, -28, 0]],
		[2.0, [18, -87, 8, -45, 6, -74, 66, -84, 30, 0, -28, 0]],
		[3.0, "idle"],
	],
	"uppercut": [
		[0.5, [4, -74, -4, -34, 22, -76, -14, -34, 22, 0, -20, 0]],
		[0.8, [12, -84, 4, -44, 6, -68, 36, -68, 24, 0, -18, -2]],
		[1.0, [8, -102, 4, -56, -8, -60, 30, -142, 22, 0, -16, -6]],
		[2.0, [2, -106, 4, -60, -14, -62, 14, -156, 20, -2, -12, -10]],
		[3.0, "idle"],
	],
	"kick": [
		[0.6, [-6, -92, 0, -50, 16, -80, -16, -76, 26, -46, -8, 0]],
		[1.0, [-12, -90, 0, -50, 14, -74, -28, -70, 74, -58, -6, 0]],
		[2.0, [-10, -90, 0, -50, 14, -74, -26, -70, 68, -56, -6, 0]],
		[2.4, [-4, -92, 0, -50, 18, -78, -10, -74, 28, -40, -8, 0]],
		[3.0, "idle"],
	],
	"roundhouse": [
		[0.5, [6, -88, -2, -48, 28, -80, -20, -74, -34, -14, -4, 0]],
		[0.8, [-12, -90, -2, -50, -4, -92, -8, -66, 40, -46, -8, 0]],
		[1.0, [-24, -88, -2, -50, -40, -80, 6, -60, 82, -92, -8, 0]],
		[2.0, [-22, -88, -1, -50, -46, -70, 14, -64, 62, -108, -8, 0]],
		[2.4, [-6, -90, 0, -49, -10, -76, 14, -72, 34, -40, -12, 0]],
		[3.0, "idle"],
	],
	"sweep": [
		[0.5, [4, -64, -6, -30, 18, -44, -22, -32, -32, -4, -16, 0]],
		[0.8, [-4, -58, -6, -26, -16, -28, 6, -44, 38, -2, -20, 0]],
		[1.0, [-6, -58, -6, -26, -34, -20, 14, -50, 84, -6, -20, 0]],
		[2.0, [-4, -60, -6, -27, -36, -26, 16, -50, 74, -16, -20, 0]],
		[3.0, "idle"],
	],
	"spin": [
		[0.5, [-2, -92, 0, -51, 10, -84, -10, -84, 6, 0, -20, -26]],
		[0.8, [-10, -92, 0, -52, -18, -92, 16, -76, 0, 0, 34, -56]],
		[1.0, [-18, -92, 0, -52, -38, -96, 30, -70, -2, 0, 78, -80]],
		[2.0, [-16, -92, 0, -52, -42, -88, 30, -68, -2, 0, 66, -90]],
		[2.4, [-4, -92, 0, -50, 4, -84, 18, -74, 8, 0, 24, -42]],
		[3.0, "idle"],
	],
	"axe": [
		[0.35, [-4, -92, 0, -50, 16, -80, -18, -76, 14, -44, -10, 0]],
		[0.75, [-16, -94, 0, -54, -32, -86, 10, -80, 38, -146, -10, 0]],
		[1.0, [2, -88, 2, -50, -26, -72, 18, -70, 80, -76, -10, 0]],
		[1.5, [10, -80, 4, -44, -20, -58, 24, -60, 62, -2, -16, 0]],
		[2.2, [10, -80, 4, -44, -18, -58, 24, -60, 60, 0, -16, 0]],
		[3.0, "idle"],
	],
	"throw": [
		[0.5, [4, -90, 0, -48, 20, -80, 14, -74, 24, 0, -20, 0]],
		[1.0, [18, -84, 4, -46, 56, -80, 48, -70, 32, 0, -24, 0]],
		[1.6, [-4, -96, 0, -50, 30, -138, 16, -130, 26, 0, -24, 0]],
		[2.0, [-24, -86, -2, -48, -30, -130, -42, -116, 26, 0, -30, 0]],
		[3.0, "idle"],
	],
	"elbow": [
		[0.5, [-6, -90, -2, -48, 2, -84, -20, -78, 24, 0, -20, 0]],
		[1.0, [24, -86, 10, -46, 48, -92, -4, -72, 40, 0, -24, 0]],
		[2.0, [22, -86, 10, -46, 46, -92, -4, -72, 40, 0, -24, 0]],
		[3.0, "idle"],
	],
	"knee": [
		[0.5, [6, -90, 0, -50, 30, -92, 20, -86, -8, -28, -16, 0]],
		[1.0, [-6, -98, 12, -58, 24, -94, -20, -74, 34, -36, -4, 0]],
		[2.0, [-6, -98, 12, -58, 22, -92, -20, -74, 33, -36, -4, 0]],
		[3.0, "idle"],
	],
	"hammer": [
		[0.35, [-2, -86, -2, -46, 8, -60, 0, -60, 22, 0, -20, 0]],
		[0.75, [-14, -98, -2, -54, -12, -144, -26, -140, 24, -6, -18, 0]],
		[1.0, [26, -80, 4, -46, 76, -70, 70, -80, 34, 0, -28, 0]],
		[1.6, [28, -58, 2, -36, 66, -18, 58, -24, 32, 0, -30, 0]],
		[2.2, [26, -60, 2, -36, 62, -20, 54, -26, 32, 0, -30, 0]],
		[3.0, "idle"],
	],
	"flip": [
		[0.5, [6, -70, -4, -36, -18, -44, -26, -40, 18, 0, -18, 0]],
		[1.0, [-18, -100, 0, -60, -30, -86, -36, -68, 56, -100, 18, -78]],
		[1.5, [-14, -116, 0, -76, -28, -100, -32, -84, 34, -138, 6, -120]],
		[2.4, [-2, -96, 0, -54, 20, -86, -14, -82, 22, -18, -16, -12]],
		[3.0, "idle"],
	],
	"rush": [
		[0.5, [18, -78, 4, -42, 8, -76, -26, -66, 28, 0, -30, -6]],
		[1.0, [32, -82, 8, -48, 78, -82, -14, -70, 40, 0, -34, -4]],
		[2.0, [30, -82, 8, -48, 74, -82, -12, -70, 40, 0, -34, -4]],
		[3.0, "idle"],
	],
	"slide": [
		[0.6, [8, -64, -2, -34, 26, -44, -20, -40, 14, -6, -18, 0]],
		[1.0, [-34, -38, -6, -14, -46, -4, 6, -46, 82, -8, 34, -2]],
		[2.0, [-32, -38, -6, -14, -44, -4, 8, -46, 80, -8, 34, -2]],
		[3.0, "idle"],
	],
	"air_punch": [
		[0.5, [-4, -90, -2, -50, 4, -84, 26, -88, 14, -26, -14, -22]],
		[1.0, [14, -90, -2, -50, 64, -84, -14, -76, 14, -22, -26, -18]],
		[2.0, [14, -90, -2, -50, 60, -84, -14, -76, 14, -22, -26, -18]],
		[3.0, "fall"],
	],
	"air_slam": [
		[0.35, [0, -90, -2, -50, 6, -70, -2, -72, 14, -22, -16, -20]],
		[0.75, [-16, -96, -2, -52, -14, -142, -28, -136, 6, -18, -26, -24]],
		[1.0, [24, -84, 0, -52, 72, -50, 66, -62, 2, -12, -30, -30]],
		[2.0, [26, -80, 0, -52, 64, -32, 58, -44, -2, -14, -32, -34]],
		[3.0, "fall"],
	],
	"air_kick": [
		[0.5, [0, -90, 0, -50, 16, -82, -12, -78, 16, -36, -10, -22]],
		[1.0, [-10, -90, 0, -48, -30, -96, 18, -72, 70, -24, -10, -26]],
		[2.0, [-10, -90, 0, -48, -32, -94, 18, -72, 68, -22, -10, -28]],
		[3.0, "fall"],
	],
}

# Ki powers: same shape, but keyed in ticks (see powers.gd).
const POWERS := {
	"blast": [
		[3.0, [-8, -86, -4, -44, -36, -66, -30, -56, 26, 0, -28, 0]],
		[6.0, [-14, -88, -6, -44, -44, -74, -38, -62, 26, 0, -30, 0]],
		[8.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[12.0, [6, -88, -2, -45, 50, -90, 46, -78, 32, 0, -34, 0]],
		[17.0, "cast"],
		[24.0, "idle"],
	],
	"laser": [
		[4.0, [-20, -92, -4, -48, -30, -64, -36, -60, 22, 0, -26, 0]],
		[5.0, [22, -86, 2, -46, -20, -54, -28, -52, 30, 0, -30, 0]],
		[13.0, "glare"],
		[20.0, "idle"],
	],
	"kame_fire": [
		[3.0, [26, -80, 6, -42, 74, -76, 72, -64, 44, 0, -40, 0]],
		[8.0, "cast"],
		[50.0, [14, -84, 0, -42, 54, -72, 52, -62, 38, 0, -40, 0]],
		[60.0, "idle"],
	],
	"bomb_throw": [
		[4.0, [-20, -92, -4, -50, -26, -146, -48, -136, 22, 0, -28, -8]],
		[8.0, [24, -82, 6, -46, 70, -94, 62, -80, 38, 0, -30, 0]],
		[13.0, [28, -64, 2, -38, 58, -28, 46, -34, 36, 0, -30, 0]],
		[18.0, [24, -70, 2, -40, 52, -34, 40, -40, 34, 0, -30, 0]],
		[26.0, "idle"],
	],
	# Bend to the snow, wind up, let go on tick 16 (see snow.gd).
	"snowball": [
		[7.0, [18, -60, -4, -28, 34, -6, 6, -30, 22, 0, -18, 0]],
		[12.0, [-10, -90, -4, -48, -34, -110, 16, -76, 22, 0, -24, 0]],
		[16.0, [22, -84, 6, -46, 62, -98, -6, -70, 36, 0, -30, 0]],
		[22.0, [26, -74, 4, -42, 50, -50, -10, -66, 34, 0, -30, 0]],
		[34.0, "idle"],
	],
}
# Held powers move between two poses as they build.
const HOLDS := {
	"powerup": ["charge", "flex"],
	"kame_charge": ["charge", "charge_deep"],
	"bomb_charge": ["raise", "raise_high"],
}

var pose: Array = POSES.idle.duplicate()
var rot := 0.0           # whole-body turn about the hip; LYING = flat on the back
var trail: Array = []    # {"at", "life", "id"}: stage points the striking limb passed
var from: Array = []     # pose the current clip blends out of
var clip := ""
var clip_t := 0
var swing := 0
var hurt := "hurt_head"
var parry_ttl := 0
var burst_ttl := 0
var dip := 0.0
var last_hp := 100

static func phase(mv: Dictionary, t: float) -> float:
	var s := float(mv.startup)
	var h := float(mv.hold)
	if t <= s:
		return t / s
	if t <= s + h:
		return 1.0 + (t - s) / h
	return minf(3.0, 2.0 + (t - s - h) / float(mv.recovery))

static func blend(a: Array, b: Array, k: float) -> Array:
	var out := []
	for j in 12:
		out.append(lerpf(a[j], b[j], k))
	return out

static func sample(keys: Array, at: float, start: Array) -> Array:
	var prev := start
	var prev_at := 0.0
	for n in keys.size():
		var next: Array = POSES[keys[n][1]] if keys[n][1] is String else keys[n][1]
		var next_at: float = keys[n][0]
		if at < next_at:
			var k := (at - prev_at) / (next_at - prev_at)
			# Settle into the wind-up; ease through everything after contact.
			if n == 0:
				k = 1.0 - (1.0 - k) * (1.0 - k)
			elif prev_at >= 1.0:
				k = smoothstep(0.0, 1.0, k)
			return blend(prev, next, k)
		prev = next
		prev_at = next_at
	return prev.duplicate()

static func attack_pose(move: String, t: float, start: Array) -> Array:
	var ph := phase(Moves.MOVES[move], t)
	var out := sample(ATTACKS[move], ph, start)
	if move == "spin" and ph < 1.0:
		# Mirror the body through one full turn, facing the foe again at contact.
		var turn := cos(TAU * smoothstep(0.0, 1.0, ph))
		for j in range(0, 12, 2):
			out[j] *= turn
	return out

## Screen position of a joint (index of its x in the pose).
func joint(p, j: int, q: Array = pose) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (Vector2(q[j], q[j + 1]) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)

func striking_joint(p) -> int:
	return LIMB[Moves.MOVES[p.move].limb]

## True while the limb is swinging or extended.
func striking(p) -> bool:
	if p.state != "attack" or not ATTACKS.has(p.move):
		return false
	var ph := phase(Moves.MOVES[p.move], p.t)
	return ph >= 0.6 and ph <= 2.0

func on_hit(move: String) -> void:
	hurt = "hurt_gut" if move in ["kick", "spin", "air_kick", "knee", "slide"] else "hurt_head"

func on_parry() -> void:
	parry_ttl = 12

func on_parried() -> void:
	hurt = "stagger"
	pose = blend(pose, POSES.stagger, 0.7)

func on_burst() -> void:
	burst_ttl = 18
	pose = POSES.burst.duplicate()
	rot = 0.0

func on_land(hard: bool) -> void:
	dip = 16.0 if hard else 12.0

func update(p, sim) -> void:
	var struck: bool = p.hp < last_hp
	last_hp = p.hp
	for q in trail:
		q.life -= 1
	trail = trail.filter(func(q): return q.life > 0)
	dip *= 0.8
	parry_ttl = maxi(0, parry_ttl - 1)
	burst_ttl = maxi(0, burst_ttl - 1)

	var attacking: bool = p.state == "attack" and ATTACKS.has(p.move)
	if attacking or (p.state == "power" and POWERS.has(p.move)):
		if clip != p.move or p.t < clip_t:
			from = pose.duplicate()
			swing += 1
		clip = p.move
		clip_t = p.t
		rot = lerp_angle(rot, 0.0, 0.5)
		if attacking:
			pose = attack_pose(p.move, p.t, from)
			if p.move == "flip":
				var turn := smoothstep(0.6, 2.5, phase(Moves.MOVES.flip, p.t))
				rot = wrapf(-TAU * turn, -PI, PI)
			_add_trail(p)
		else:
			pose = sample(POWERS[p.move], p.t, from)
			if p.move == "kame_fire":
				_tremble(sim.tick, 1.5)
		return
	clip = ""

	var goal := _goal(p, sim)
	# Snap into a hit so the contact frame held by hit-stop already shows it.
	var rate := 0.85 if struck or parry_ttl == 11 else 0.4
	pose = blend(pose, goal.pose, rate)
	rot = lerpf(rot, goal.rot, goal.get("turn", 0.3))
	if HOLDS.has(p.move):
		_tremble(sim.tick, 0.5 + 1.5 * p.charge)

func _goal(p, sim) -> Dictionary:
	if p.state == "launched":
		var q: Array = POSES.tumble
		if p.bounced or p.vy < 0.0:
			# Straighten out and sink toward the floor for the landing.
			q = blend(POSES.down, POSES.tumble, clampf(p.y / 90.0, 0.0, 1.0))
		return {"pose": q, "rot": remap(clampf(p.vy, -6.0, 10.0), 10.0, -6.0, -0.5, LYING), "turn": 0.25}
	if p.state == "down" or (p.hp <= 0 and sim.winner != ""):
		return {"pose": POSES.down, "rot": LYING, "turn": 0.16 if p.state != "down" else 0.5}
	if p.state == "getup":
		var k: float = p.t / float(p.GETUP_TICKS)
		return {"pose": POSES.crouch if k < 0.6 else POSES.idle, "rot": 0.0}
	if p.state == "hitstun":
		# Full recoil first, easing back to guard over the last ticks of stun.
		return {"pose": blend(POSES.idle, POSES[hurt], clampf(p.stun / 10.0, 0.0, 1.0)), "rot": 0.0}
	if p.state == "blockstun":
		var q := (POSES.block as Array).duplicate()
		var push: float = p.stun / 10.0
		q[0] -= 8.0 * push
		q[2] -= 5.0 * push
		q[4] -= 6.0 * push
		q[6] -= 6.0 * push
		return {"pose": q, "rot": 0.0}
	if burst_ttl > 0:
		return {"pose": POSES.burst, "rot": 0.0}
	if parry_ttl > 0:
		return {"pose": POSES.parry, "rot": 0.0}
	if p.blocking:
		return {"pose": POSES.block, "rot": 0.0}
	if HOLDS.has(p.move):
		var build: float = p.charge if p.move != "powerup" else 0.5 + 0.5 * sin(sim.tick * 0.25)
		return {"pose": blend(POSES[HOLDS[p.move][0]], POSES[HOLDS[p.move][1]], build), "rot": 0.0}
	if p.state == "squat":
		return {"pose": POSES.squat, "rot": 0.0}
	if p.state == "dash":
		return {"pose": POSES.dash if p.dash_dir == p.face else POSES.backdash, "rot": 0.0}
	if p.y > 0.0:
		return {"pose": blend(POSES.fall, POSES.rise, clampf(p.vy / 8.0 + 0.5, 0.0, 1.0)), "rot": 0.0}
	return {"pose": _stance(p, sim), "rot": 0.0}

func _stance(p, sim) -> Array:
	var q := (POSES.idle as Array).duplicate()
	q[1] += sin(sim.tick * 0.08) * 2.0
	if p.skid:
		# Sliding with the feet planted: lean back against the travel, arms out.
		var slide: float = signf(p.vx) * p.face
		q[0] -= 10.0 * slide
		q[1] += 5.0
		q[3] += 7.0
		q[4] += 8.0 * slide
		q[5] += 14.0
		q[6] -= 30.0 * slide
		q[7] += 6.0
		q[8] += 12.0 * slide
		q[10] += 4.0 * slide
	elif p.vx != 0.0:
		var way: float = signf(p.vx) * p.face
		var step: float = sin(p.walk) * way
		q[0] += 4.0 * way
		q[4] -= step * 5.0
		q[6] += step * 5.0
		q[8] += step * 20.0
		q[10] -= step * 20.0
		# Lift whichever foot is moving in the travel direction.
		q[9] -= maxf(0.0, cos(p.walk)) * 9.0
		q[11] -= maxf(0.0, -cos(p.walk)) * 9.0
	for j in [1, 3, 5, 7]:
		q[j] += dip
	return q

func _tremble(tick: int, amount: float) -> void:
	var d := amount if tick % 2 == 0 else -amount
	for j in [0, 4, 6]:
		pose[j] += d

func _add_trail(p) -> void:
	var mv: Dictionary = Moves.MOVES[p.move]
	var j := striking_joint(p)
	for n in TRAIL_STEPS:
		var t: float = p.t - 1.0 + (n + 1.0) / TRAIL_STEPS
		var ph := phase(mv, t)
		if t > 0.0 and ph >= 0.55 and ph <= 1.6:
			trail.append({"at": joint(p, j, attack_pose(p.move, t, from)), "life": TRAIL_LIFE, "id": swing})
