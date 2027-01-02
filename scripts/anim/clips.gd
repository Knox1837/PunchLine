extends RefCounted
## The timing of every clip: how the poses and the katana move between their
## keys. anim.gd extends this to pose a fighter from its sim state.

const Data := preload("res://scripts/anim/anim_data.gd")
const Moves := preload("res://scripts/sim/moves.gd")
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

## Where the katana reaches in a pose, `along` its length from the hand (1 = the point).
static func point(q: Array, deg: float, squash: float, along := 1.0) -> Vector2:
	var d := Vector2.from_angle(deg_to_rad(deg))
	return Vector2(q[4], q[5]) + Vector2(d.x, d.y * (1.0 - FLAT * squash)) * BLADE * along
