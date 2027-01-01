extends RefCounted
## Turns one fighter's sim state into a pose. Drawing side only: never writes to the sim.
## Call update() once per unfrozen tick; during hit-stop the pose simply holds.

const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Data := preload("res://scripts/anim/anim_data.gd")
const POSES := Data.POSES
const ATTACKS := Data.ATTACKS
const POWERS := Data.POWERS

const LYING := -PI / 2.0
const TRAIL_LIFE := 8
const TRAIL_STEPS := 4   # trail samples per tick, so fast swings stay curved
const LIMB := {"h1": 4, "h2": 6, "f1": 8, "f2": 10}
const BLADE := 58.0      # length of the katana, from the hand that holds it
const GUARD := -38.0     # its angle at rest, in degrees: 0 points at the foe, -90 straight up
const FLAT := 0.75       # how far a level cut is squashed: the blade swings toward the viewer
const HILT := 10.0       # how far behind the first hand the second one grips
const SHEATHED := 175.0  # the blade's angle in the scabbard a Flash Cut is drawn from
const MOUTH := Vector2(8.0, -7.0)   # where that scabbard opens, from the hip
const SCABBARD := 56.0   # and how long it is
const ARMED := {"idle": "ready", "block": "ward"}   # what a sword does to a stance
const LEGGED := {"block": "leg_block", "parry": "leg_parry"}   # and what the Kicker does instead
const SPIN := 20         # ticks a somersault takes

# The katana through each cut: [phase, degrees, flat], as for ATTACKS. The blade
# turns the short way into its first key and as the numbers say after that.
# flat (0 if left out) lays the swing level: it then passes in front of the
# body instead of over or under it.
const BLADES := {
	"slash": [[0.5, -115.0], [1.0, 25.0], [2.0, 50.0], [3.0, GUARD]],
	"cut": [[0.45, 170.0, 1.0], [1.0, -5.0, 1.0], [2.0, -50.0, 1.0], [3.0, GUARD]],
	"rising": [[0.5, 140.0], [0.8, 45.0], [1.0, -32.0], [2.0, -105.0], [3.0, GUARD]],
	"draw_cut": [[0.5, 165.0], [1.0, -20.0], [2.0, -70.0], [3.0, GUARD]],
	"cleave": [[0.35, -70.0], [0.75, -110.0], [1.0, 15.0], [1.6, 35.0], [2.2, 35.0], [3.0, GUARD]],
	"dash_cut": [[0.5, 175.0, 1.0], [1.0, -5.0, 1.0], [2.0, -70.0, 1.0], [3.0, GUARD]],
	"air_slash": [[0.5, -120.0], [1.0, 25.0], [2.0, 55.0], [3.0, -70.0]],
	"air_lunge": [[0.5, 170.0, 1.0], [1.0, -2.0, 1.0], [2.0, -2.0, 1.0], [3.0, -70.0]],
	"air_cleave": [[0.35, -75.0], [0.75, -115.0], [1.0, 30.0], [2.0, 70.0], [3.0, -70.0]],
}

# The katana through a power, keyed in the same ticks: [tick, degrees, flat]. In the scabbard
# at the hip until the dash, whipped level through the cut and held there, flicked clean, then
# swung back over the shoulder to lie along the scabbard as it slides home. A guard that stops
# the cut throws it up and back instead, and it comes down to rest still drawn.
const POWER_BLADES := {
	"flash_cut": [[5.0, SHEATHED, 0.0], [50.0, SHEATHED, 0.0], [53.0, -5.0, 1.0], [55.0, -30.0, 1.0],
		[66.0, -36.0, 1.0], [72.0, 45.0, 0.0], [82.0, -185.0, 0.0], [110.0, -185.0, 0.0]],
	"flash_blocked": [[3.0, -46.0, 0.3], [10.0, -52.0, 0.3], [17.0, -118.0, 0.0], [28.0, -96.0, 0.0],
		[42.0, GUARD, 0.0]],
}

# Held powers move between two poses as they build.
const HOLDS := {
	"powerup": ["charge", "flex"],
	"kame_charge": ["charge", "charge_deep"],
	"bomb_charge": ["raise", "raise_high"],
}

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

## armed: the fighter carries a sword, which changes the stances a clip ends in.
static func sample(keys: Array, at: float, start: Array, armed := false) -> Array:
	var prev := start
	var prev_at := 0.0
	for n in keys.size():
		var next: Array = keys[n][1] if keys[n][1] is Array else POSES[ARMED.get(keys[n][1], keys[n][1]) if armed else keys[n][1]]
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

## keys names another clip to play on this move's timing.
static func attack_pose(move: String, t: float, start: Array, armed := false, keys := "") -> Array:
	var ph := phase(Moves.MOVES[move], t)
	var out := sample(ATTACKS[keys if keys else move], ph, start, armed)
	if move in ["spin", "air_spin", "turning_kick", "wheel_kick", "spin_hook", "grinder"] and ph < 1.0:
		# Mirror the body through one full turn, facing the foe again at contact.
		var turn := cos(TAU * smoothstep(0.0, 1.0, ph))
		for j in range(0, 12, 2):
			out[j] *= turn
	return out

## The katana (degrees, flat) t ticks into a cut that began with it at `start`.
static func blade_at(move: String, t: float, start: Vector2) -> Vector2:
	var ph := phase(Moves.MOVES[move], t)
	var prev := start
	var prev_at := 0.0
	for key in BLADES[move]:
		var next := Vector2(key[1], key[2] if key.size() > 2 else 0.0)
		if ph < key[0]:
			var k: float = (ph - prev_at) / (key[0] - prev_at)
			# Settle into the wind-up, then whip through to the contact tick.
			if prev_at == 0.0:
				prev.x = next.x + wrapf(prev.x - next.x, -180.0, 180.0)
				k = 1.0 - (1.0 - k) * (1.0 - k)
			elif key[0] == 1.0:
				k = pow(k, 1.6)
			return prev.lerp(next, k)
		prev = next
		prev_at = key[0]
	return prev

## As blade_at, for a power keyed in ticks.
static func power_blade(move: String, at: float, start: Vector2) -> Vector2:
	var prev := start
	var prev_at := 0.0
	for key in POWER_BLADES[move]:
		var next := Vector2(key[1], key[2])
		if at < key[0]:
			if prev_at == 0.0:
				prev.x = next.x + wrapf(prev.x - next.x, -180.0, 180.0)
			return prev.lerp(next, (at - prev_at) / (key[0] - prev_at))
		prev = next
		prev_at = key[0]
	return prev

## Where a Flash Cut is on its timeline: the cutscene plays between the wind-up and the dash.
var forced := ""   # a pose the entrance holds, whatever the fighter is doing
var stowed := false   # the katana is back in its scabbard
var silhouette := false   # drawn as one flat shape: no gold, hair, fire or steel
var bow := 0.0        # how far the head follows a bow, on top of rot
var bones := {}       # every joint, posed by hand: drawn instead of the pose
var cross := 0.0      # how far the Kicker has settled into his figure four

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

## Where the katana reaches in a pose, `along` its length from the hand (1 = the point).
static func point(q: Array, deg: float, squash: float, along := 1.0) -> Vector2:
	var d := Vector2.from_angle(deg_to_rad(deg))
	return Vector2(q[4], q[5]) + Vector2(d.x, d.y * (1.0 - FLAT * squash)) * BLADE * along

## Screen position of a joint (index of its x in the pose).
func joint(p, j: int, q: Array = pose) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (Vector2(q[j], q[j + 1]) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)

## The Kicker throws with a leg: the same move to the sim, its own clip here.
func _own_clip(p) -> String:
	return "leg_throw" if p.move == "throw" and p.kit.get("kicker", false) else ""

func striking_joint(p) -> int:
	return LIMB["f1" if _own_clip(p) else Moves.MOVES[p.move].limb]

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
	if p.kit.get("heat", false):
		wake.push_front([joint(p, 0), joint(p, 4), joint(p, 6), joint(p, 8), joint(p, 10)])
		if wake.size() > 7:
			wake.pop_back()
	if p.kit.get("kicker", false):
		_settle(p, sim)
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
			pose = attack_pose(p.move, p.t, from, p.kit.sword, _own_clip(p))
			if p.kit.get("kicker", false):
				_kicker(p)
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
	if p.kit.get("kicker", false):
		_kicker(p)

## Into the figure four while he stands idle, and quickly out of it to act.
func _settle(p, sim) -> void:
	var idle: bool = forced == "" and p.state == "normal" and absf(p.vx) < 0.1 and p.y <= 0.0 \
		and not p.blocking and not HOLDS.has(p.move) and parry_ttl == 0 and burst_ttl == 0 \
		and (p.hp > 0 or sim.winner == "")
	if last_hp < 0:   # a fresh round starts in it
		cross = 1.0 if idle else 0.0
	else:
		cross = move_toward(cross, 1.0 if idle else 0.0, 0.12 if idle else 0.34)

## The Kicker's own touches: folded arms at rest, and his handstand moves,
## worked out tick by tick. `ribbons` holds where his feet have just been.
var ribbons: Array = []
var twist := 0.0   # how far round the Cyclone has turned the upper body

func _kicker(p) -> void:
	if p.state == "normal" and absf(p.vx) < 0.1 and not p.blocking and parry_ttl == 0:
		pose[4] = 14.0; pose[5] = -74.0; pose[6] = -10.0; pose[7] = -72.0
	if p.state == "power" and p.move == "leap":
		if p.t < 14:
			pose = [10, -66, -4, -34, -22, -50, -28, -46, 20, 0, -20, 0]
			rot = 0.0
		else:
			# Tucked through one full forward flip.
			var k: float = clampf((p.t - 14) / 30.0, 0.0, 1.0)
			pose = [6, -82, 0, -52, 20, -58, 14, -54, 24, -36, 10, -30]
			rot = wrapf(TAU * k, -PI, PI)
			ribbons.push_front([joint(p, 8), joint(p, 10)])
			if ribbons.size() > 9:
				ribbons.pop_back()
		return
	if p.state == "power" and p.move == "rico_back":
		# A tucked back flip to the wall and straight off it.
		var wall: bool = p.rico_cling > 0
		pose = [6, -82, 0, -52, 20, -58, 14, -54, 24, -36, 10, -30]   # stays tucked: he only touches off
		rot = 0.0 if wall else wrapf(-TAU * minf(1.0, p.t / 22.0), -PI, PI)
		return
	if p.state == "power" and p.move == "leap_land":
		pose = [12, -62, -2, -30, 30, -18, -20, -40, 30, 0, -22, 0]
		rot = 0.0
	if p.state == "attack" and p.move in ["heel_drop", "ricochet"]:
		ribbons.push_front([joint(p, 8), joint(p, 10)])
		if ribbons.size() > 9:
			ribbons.pop_back()
		return
	var flips: bool = p.state == "attack" and (p.move.begins_with("cyclone") or p.move.begins_with("barrage"))
	if not flips:
		if p.state == "attack":
			_flourish(p)
		else:
			ribbons.clear()
		return
	rot = 0.0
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
		twist = a - 0.6
		var neck := Vector2(cos(twist) * 5.0, -46.0 - lift + sin(twist) * 2.0)
		q = [neck.x, neck.y, hip.x, hip.y]
		for n in 2:
			var h: float = twist + PI / 2.0 + n * PI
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
	var base: Array = POSES.idle
	for n in 8:
		q[n] = lerpf(base[n], q[n], over)
	pose = q
	ribbons.push_front([joint(p, 8), joint(p, 10)])
	if ribbons.size() > 9:
		ribbons.pop_back()

## His ordinary kicks: the flips that turn the whole body, and the foot ribbons.
func _flourish(p) -> void:
	var ph := phase(Moves.MOVES[p.move], p.t)
	if p.move in ["axe_kick", "guillotine"]:
		rot = wrapf(TAU * smoothstep(0.1, 1.0, ph), -PI, PI)
	elif p.move == "pinwheel":
		rot = wrapf(TAU * smoothstep(1.0, 2.0, ph), -PI, PI)
	if ph > 0.4 and ph < 2.2:
		var feet := [joint(p, 8), joint(p, 10)]
		# Hit-stop holds the feet still: do not let that swallow the ribbon.
		if ribbons.is_empty() or ribbons[0] != feet:
			ribbons.push_front(feet)
		if ribbons.size() > 9:
			ribbons.pop_back()
	elif not ribbons.is_empty():
		ribbons.pop_back()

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

## A stance by name: a sword changes how a fighter stands and guards.
func _named(p, id: String) -> Array:
	if p.kit.get("kicker", false):
		return POSES[LEGGED.get(id, id)]
	return POSES[ARMED.get(id, id) if p.kit.sword else id]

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
		return {"pose": POSES.crouch if k < 0.6 else _named(p, "idle"), "rot": 0.0}
	if p.state == "hitstun":
		# Full recoil first, easing back to guard over the last ticks of stun.
		return {"pose": blend(_named(p, "idle"), POSES[hurt], clampf(p.stun / 10.0, 0.0, 1.0)), "rot": 0.0}
	if p.state == "blockstun":
		var q := _named(p, "block").duplicate()
		var push: float = p.stun / 10.0
		q[0] -= 8.0 * push
		q[2] -= 5.0 * push
		q[4] -= 6.0 * push
		q[6] -= 6.0 * push
		return {"pose": q, "rot": 0.0}
	if burst_ttl > 0:
		return {"pose": POSES.burst, "rot": 0.0}
	if parry_ttl > 0:
		return {"pose": _named(p, "parry"), "rot": 0.0}
	if p.blocking:
		return {"pose": _named(p, "block"), "rot": 0.0}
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
	var q := _named(p, "idle").duplicate()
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
		var q := attack_pose(p.move, t, from, p.kit.sword, _own_clip(p))
		if cut:
			# A blade sweeps a crescent: its point, and a spot nearer the hilt.
			var b := blade_at(p.move, t, blade_from)
			trail.append({"at": tip(p, q, b.x, b.y), "inner": tip(p, q, b.x, b.y, 0.3), "life": TRAIL_LIFE, "id": swing})
		else:
			trail.append({"at": joint(p, j, q), "life": TRAIL_LIFE, "id": swing})
