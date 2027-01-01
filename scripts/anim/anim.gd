extends "res://scripts/anim/clips.gd"
## Turns one fighter's sim state into a pose. Drawing side only: never writes to the sim.
## Call update() once per unfrozen tick; during hit-stop the pose simply holds.

const Sim := preload("res://scripts/sim/sim.gd")
const Registry := preload("res://scripts/fighters/registry.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
var pose: Array = POSES.idle.duplicate()
var wake: Array = []      # where a burning fighter has just been, newest first (see cinder_fx.gd)
var rot := 0.0           # whole-body turn about the hip; LYING = flat on the back
var nod := 0.0           # turn of the head on top of that, so it can watch something
var trail: Array = []    # {"at", "life", "id"}: stage points the striking limb passed
var from: Array = []     # pose the current clip blends out of
var clip := ""
var clip_t := 0
var swing := 0
var hurt := "hurt_head"
var parry_ttl := 0
var burst_ttl := 0
var spin_ttl := 0        # ticks left of a somersault
var dip := 0.0
var last_hp := -1
var blade := GUARD       # the katana's angle now, for a fighter that carries one
var flat := 0.0          # and how level its swing is (see BLADES)
var blade_from := Vector2(GUARD, 0.0)   # both, when the current clip began
var grip := 0.0          # 1 with both hands on the hilt
var scabbard := 0.0      # how solid the scabbard at the hip is: it is there for a Flash Cut

## Where a Flash Cut is on its timeline: the cutscene plays between the wind-up and the dash.
var forced := ""   # a pose the entrance holds, whatever the fighter is doing
var stowed := false   # the katana is back in its scabbard
var silhouette := false   # drawn as one flat shape: no gold, hair, fire or steel
var bow := 0.0        # how far the head follows a bow, on top of rot
var bones := {}       # every joint, posed by hand: drawn instead of the pose
var cross := 0.0      # how far the Kicker has settled into his figure four

## The Kicker's: how far round the Cyclone has turned the upper body, and
## where its feet have just been.
var ribbons: Array = []
var twist := 0.0   # how far round the Cyclone has turned the upper body

func _flash_at(p, sim) -> float:
	var c: Dictionary = sim.cine
	if not c.is_empty() and c.get("kind", "") == "flash" and sim.fighters[c.owner] == p:
		return float(Ninja.FLASH_WIND + c.t)
	# The cutscene starts on the last tick of the wind-up: on that tick without one, it is over.
	if p.t >= Ninja.FLASH_WIND:
		return float(Ninja.FLASH_CUT + p.t)
	return float(p.t)

## The cut leaves a ribbon behind the blade.
func _flash_trail(p, at: float) -> void:
	if at > 50.0 and at <= 57.0:
		trail.append({"at": tip(p), "inner": tip(p, pose, blade, flat, 0.3), "life": TRAIL_LIFE, "id": swing})

## Screen position of a joint (index of its x in the pose).
func joint(p, j: int, q: Array = pose) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (Vector2(q[j], q[j + 1]) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)

static func _look(p) -> GDScript:
	return Registry.look_for(p.kit_id)

func striking_joint(p) -> int:
	return LIMB["f1" if _look(p).own_clip(p) else Moves.MOVES[p.move].limb]

## Screen position of the katana's point (or a spot `along` it), for a pose and a blade.
func tip(p, q: Array = pose, deg: float = blade, squash: float = flat, along := 1.0) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (point(q, deg, squash, along) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, minf(Sim.FLOOR, Sim.FLOOR - p.y + v.y))

## Which way the blade's point is travelling on screen, mid-cut.
func cut_dir(p) -> Vector2:
	var b := blade_at(p.move, p.t - 1.0, blade_from)
	return (tip(p) - tip(p, attack_pose(p.move, p.t - 1.0, from, true), b.x, b.y)).normalized()

## Where the current attack lands from: the blade's point, or the limb.
func strike_point(p) -> Vector2:
	return tip(p) if BLADES.has(p.move) else joint(p, striking_joint(p))

## True while the limb is swinging or extended.
func striking(p) -> bool:
	if p.state != "attack" or not ATTACKS.has(p.move):
		return false
	var ph := phase(Moves.MOVES[p.move], p.t)
	return ph >= 0.6 and ph <= 2.0

func on_hit(move: String) -> void:
	hurt = "hurt_gut" if move in ["kick", "spin", "air_kick", "air_spin", "knee", "slide", "side_kick", "turning_kick", "pinwheel", "wheel_kick", "skip_knee", "grinder_slide", "axe_kick", "knee_drive"] else "hurt_head"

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

## A jump made in the air turns a somersault.
func on_air_jump() -> void:
	spin_ttl = SPIN

func update(p, sim) -> void:
	_look(p).record(self, p, sim)
	var struck: bool = last_hp >= 0 and p.hp < last_hp
	last_hp = p.hp
	for q in trail:
		q.life -= 1
	trail = trail.filter(func(q): return q.life > 0)
	dip *= 0.8
	parry_ttl = maxi(0, parry_ttl - 1)
	burst_ttl = maxi(0, burst_ttl - 1)
	spin_ttl = maxi(0, spin_ttl - 1) if p.state == "air" else 0
	scabbard = move_toward(scabbard, 1.0 if p.state == "power" and POWER_BLADES.has(p.move) else 0.0, 0.2)

	var attacking: bool = p.state == "attack" and ATTACKS.has(p.move)
	if attacking or (p.state == "power" and POWERS.has(p.move)):
		if clip != p.move or p.t < clip_t:
			from = pose.duplicate()
			blade_from = Vector2(wrapf(blade, -180.0, 180.0), flat)
			swing += 1
		clip = p.move
		clip_t = p.t
		var at: float = _flash_at(p, sim) if p.move == "flash_cut" else float(p.t)
		rot = lerp_angle(rot, 0.0, 0.5)
		if BLADES.has(p.move):
			var b := blade_at(p.move, p.t, blade_from)
			blade = b.x
			flat = b.y
		elif POWER_BLADES.has(p.move):
			var b := power_blade(p.move, at, blade_from)
			blade = b.x
			flat = b.y
		else:
			_rest_blade(p)
		if attacking:
			pose = attack_pose(p.move, p.t, from, p.kit.sword, _look(p).own_clip(p))
			_look(p).shape(self, p)
			if p.move in ["flip", "air_flip"]:
				var turn := smoothstep(0.6, 2.5, phase(Moves.MOVES[p.move], p.t))
				rot = wrapf(-TAU * turn, -PI, PI)
			_add_trail(p)
		else:
			# A held eye beam stays on its glare for as long as it lasts.
			pose = sample(POWERS[p.move], mini(p.t, 13) if p.move in ["laser", "volcano"] else at, from, p.kit.sword)
			if p.move == "flash_cut":
				_flash_trail(p, at)
			if p.move == "kame_fire":
				_tremble(sim.tick, 1.5)
		if p.move == "volt_cyclone":
			# Squash the pose across and through itself: the body turns on the spot.
			var turn := cos(p.t * TAU / 8.0)
			for n in range(0, 12, 2):
				pose[n] *= turn
		_grip(p)
		return
	clip = ""

	var goal := _goal(p, sim)
	# Snap into a hit so the contact frame held by hit-stop already shows it.
	var rate := 0.85 if struck or parry_ttl == 11 else 0.4
	pose = blend(pose, goal.pose, rate)
	rot = lerpf(rot, goal.rot, goal.get("turn", 0.3))
	_rest_blade(p)
	_grip(p)
	if HOLDS.has(p.move):
		_tremble(sim.tick, 0.5 + 1.5 * p.charge)
	_look(p).shape(self, p)

## Where the katana is held when it is not cutting.
func _blade_rest(p) -> float:
	if p.blocking or p.state == "blockstun":
		return -95.0    # upright, across the body
	if p.state in ["hitstun", "launched", "down"]:
		return -20.0
	if p.state == "attack":
		return -125.0   # kicking: drawn back out of the way
	if p.state == "dash":
		return 160.0 if p.dash_dir == p.face else -60.0   # trailing behind a run
	if p.y > 0.0:
		return -70.0
	return GUARD

func _rest_blade(p) -> void:
	var rest := _blade_rest(p)
	blade = lerpf(rest + wrapf(blade - rest, -180.0, 180.0), rest, 0.3)
	flat = lerpf(flat, 0.0, 0.3)

## Both hands on the hilt for a cut or a guard; anything else frees the second. It holds
## the scabbard while a Flash Cut's blade lies along it, going out or coming home.
func _grip(p) -> void:
	if not p.kit.sword:
		return
	var drawn: bool = POWER_BLADES.has(p.move) and absf(wrapf(blade - SHEATHED, -180.0, 180.0)) > 1.0
	var both: bool = BLADES.has(p.move) if p.state == "attack" else (drawn or (p.state in ["normal", "blockstun"] and p.y <= 0.0))
	if p.rasengan > 0 and p.state != "attack":
		both = false
		# The free hand holds the Rasengan out behind.
		if p.state != "power":
			pose[6] = lerpf(pose[6], -28.0, 0.5)
			pose[7] = lerpf(pose[7], -64.0, 0.5)
	grip = lerpf(grip, 1.0 if both else 0.0, 0.5)
	var hilt := point(pose, blade, flat, -HILT / BLADE)
	pose[6] = lerpf(pose[6], hilt.x, grip)
	pose[7] = lerpf(pose[7], hilt.y, grip)

func _goal(p, sim) -> Dictionary:
	if forced != "":
		return {"pose": POSES[forced], "rot": 0.0}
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
		return {"pose": POSES.crouch if k < 0.6 else _look(p).stance(p, "idle"), "rot": 0.0}
	if p.state == "hitstun":
		# Full recoil first, easing back to guard over the last ticks of stun.
		return {"pose": blend(_look(p).stance(p, "idle"), POSES[hurt], clampf(p.stun / 10.0, 0.0, 1.0)), "rot": 0.0}
	if p.state == "blockstun":
		var q: Array = _look(p).stance(p, "block").duplicate()
		var push: float = p.stun / 10.0
		q[0] -= 8.0 * push
		q[2] -= 5.0 * push
		q[4] -= 6.0 * push
		q[6] -= 6.0 * push
		return {"pose": q, "rot": 0.0}
	if burst_ttl > 0:
		return {"pose": POSES.burst, "rot": 0.0}
	if parry_ttl > 0:
		return {"pose": _look(p).stance(p, "parry"), "rot": 0.0}
	if p.blocking:
		return {"pose": _look(p).stance(p, "block"), "rot": 0.0}
	if HOLDS.has(p.move):
		var build: float = p.charge if p.move != "powerup" else 0.5 + 0.5 * sin(sim.tick * 0.25)
		return {"pose": blend(POSES[HOLDS[p.move][0]], POSES[HOLDS[p.move][1]], build), "rot": 0.0}
	if p.state == "squat":
		return {"pose": POSES.squat, "rot": 0.0}
	if p.state == "dash":
		return {"pose": POSES.dash if p.dash_dir == p.face else POSES.backdash, "rot": 0.0}
	if p.y > 0.0 and spin_ttl > 0:
		# Tucked, turning once head over heels.
		return {"pose": POSES.tuck, "rot": wrapf(TAU * (1.0 - spin_ttl / float(SPIN)), -PI, PI), "turn": 1.0}
	if p.y > 0.0:
		return {"pose": blend(POSES.fall, POSES.rise, clampf(p.vy / 8.0 + 0.5, 0.0, 1.0)), "rot": 0.0}
	return {"pose": _stance(p, sim), "rot": 0.0}

func _stance(p, sim) -> Array:
	var q: Array = _look(p).stance(p, "idle").duplicate()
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
	var cut: bool = BLADES.has(p.move)
	for n in TRAIL_STEPS:
		var t: float = p.t - 1.0 + (n + 1.0) / TRAIL_STEPS
		var ph := phase(mv, t)
		if t <= 0.0 or ph < (0.5 if cut else 0.55) or ph > (1.9 if cut else 1.6):
			continue
		var q := attack_pose(p.move, t, from, p.kit.sword, _look(p).own_clip(p))
		if cut:
			# A blade sweeps a crescent: its point, and a spot nearer the hilt.
			var b := blade_at(p.move, t, blade_from)
			trail.append({"at": tip(p, q, b.x, b.y), "inner": tip(p, q, b.x, b.y, 0.3), "life": TRAIL_LIFE, "id": swing})
		else:
			trail.append({"at": joint(p, j, q), "life": TRAIL_LIFE, "id": swing})
