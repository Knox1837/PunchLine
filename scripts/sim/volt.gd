extends RefCounted
## Volt's rules: the Static meter, the Mark and its powers. All timings in ticks.

const GAIN := 12.0          # Static for each unblocked punch or kick
const DRAIN_AFTER := 180    # ticks without landing a hit before it leaks
const DRAIN := 5.0 / 60.0   # per tick

const MARK_TICKS := 180     # a Mark lasts 3 s and does not stack
const SPARK_COST := 15.0
const SPARK_DMG := 4
const SPARK_SPEED := 16.0
const SPARK_RELEASE := 6
const SPARK_TICKS := 18

static func is_volt(f) -> bool:
	return f.kit.get("static", false)

static func update(f) -> void:
	f.mark = maxi(0, f.mark - 1)
	f.idle_ticks += 1
	if is_volt(f) and f.idle_ticks > DRAIN_AFTER:
		f.ki = maxf(0.0, f.ki - DRAIN)

static func landed(f) -> void:
	f.idle_ticks = 0
	f.ki = minf(100.0, f.ki + GAIN)

## A fresh Ki press. Like the Ki blast, it needs Volt free on the ground.
static func press(f, _inp: Dictionary, sim) -> void:
	if f.y > 0.0 or f.state != "normal":
		return
	if f.ki >= f.cost(SPARK_COST) and not _spark_out(sim, sim.idx_of(f)):
		f.ki -= f.cost(SPARK_COST)
		_begin(f, "spark")

static func tick(f, sim) -> void:
	if f.move == "spark":
		if f.t == SPARK_RELEASE:
			sim.projectiles.append({
				"x": f.x + f.face * 30.0, "y": f.y + 70.0, "vx": f.face * SPARK_SPEED,
				"owner": sim.idx_of(f), "dmg": SPARK_DMG, "spark": true,
			})
		if f.t >= SPARK_TICKS:
			_end(f)

## Only one Spark Shot may be on screen for each player.
static func _spark_out(sim, i: int) -> bool:
	return sim.projectiles.any(func(p): return p.owner == i and p.get("spark", false))

static func _begin(f, m: String) -> void:
	f.start_move(m)
	f.state = "power"
	f.ki_hold = 0

static func _end(f) -> void:
	f.state = "normal"
	f.move = ""
	f.t = 0
