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

const ARC_COST := 25.0
const ARC_DMG := 10
const ARC_HIT := 8          # the tick the pillar rises
const ARC_TICKS := 20       # done this soon when it connects
const ARC_MISS := 40        # and left open this long when it does not
const ARC_REACH := 90.0
const ARC_TOP := 230.0

const RUSH_COST := 40.0
const RUSH_DMG := 6         # three times over
const RUSH_HITS := [4, 12, 20]
const RUSH_TICKS := 32

const STEP_COST := 20.0
const STEP_AT := 6          # the tick Volt moves; it can be hit out before then
const STEP_TICKS := 14
const STEP_GAP := 55.0      # how far from the foe it arrives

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
static func press(f, inp: Dictionary, sim) -> void:
	if f.y > 0.0 or f.state != "normal":
		return
	var toward: bool = inp.get("right" if f.face == 1 else "left", false)
	if inp.get("block", false) and f.ki >= f.cost(ARC_COST):
		f.ki -= f.cost(ARC_COST)
		_begin(f, "rising_arc")
	elif toward and f.ki >= f.cost(STEP_COST):
		f.ki -= f.cost(STEP_COST)
		_begin(f, "flash_step")
	elif f.ki >= f.cost(SPARK_COST) and not _spark_out(sim, sim.idx_of(f)):
		f.ki -= f.cost(SPARK_COST)
		_begin(f, "spark")

static func tick(f, foe, sim) -> void:
	if f.move == "flash_step":
		if f.t == STEP_AT:
			_step(f, foe, sim)
		if f.t >= STEP_TICKS:
			_end(f)
	elif f.move == "rising_arc":
		if f.t == ARC_HIT:
			var dx: float = (foe.x - f.x) * f.face
			if dx > -20.0 and dx < ARC_REACH and foe.y < ARC_TOP and not foe.invulnerable():
				f.hit_done = true
				sim.power_hit(f, foe, ARC_DMG, Vector2(1.0, 12.0), 0.25, 8, false)
		if f.t >= (ARC_TICKS if f.hit_done else ARC_MISS):
			_end(f)
	elif f.move == "chain_rush":
		var n: int = RUSH_HITS.find(f.t)
		if n >= 0:
			_rush_hit(f, foe, sim, n)
		if f.t >= RUSH_TICKS:
			_end(f)
	elif f.move == "spark":
		if f.t == SPARK_RELEASE:
			sim.projectiles.append({
				"x": f.x + f.face * 30.0, "y": f.y + 70.0, "vx": f.face * SPARK_SPEED,
				"owner": sim.idx_of(f), "dmg": SPARK_DMG, "spark": true,
			})
		if f.t >= SPARK_TICKS:
			_end(f)

## Arrive in front of the foe, or behind a Marked one, which spends the Mark.
## With its back to a wall there is no room behind, so Volt stays in front.
static func _step(f, foe, sim) -> void:
	var dir := 1.0 if foe.x >= f.x else -1.0
	var to: float = foe.x - dir * STEP_GAP
	if foe.mark > 0:
		foe.mark = 0
		var behind: float = foe.x + dir * STEP_GAP
		if behind >= f.LEFT + f.MARGIN and behind <= f.WIDTH - f.MARGIN:
			to = behind
	var from_x: float = f.x
	f.x = clampf(to, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	f.face = 1 if foe.x >= f.x else -1
	sim.emit({"type": "dash", "i": sim.idx_of(f), "dir": 1 if f.x >= from_x else -1})

## Ki in the middle of a string, on a Marked foe that is still reeling.
static func can_rush(f, foe) -> bool:
	var free: bool = f.state == "normal" or (f.state == "attack" and f.connected)
	return is_volt(f) and free and f.y <= 0.0 and foe.mark > 0 and not foe.rushed \
			and foe.state in ["hitstun", "launched"] and not foe.knocked_away and f.ki >= f.cost(RUSH_COST)

static func rush(f, foe, _sim) -> void:
	f.ki -= f.cost(RUSH_COST)
	foe.mark = 0
	foe.rushed = true
	_begin(f, "chain_rush")

## One zigzag: cross to the other side of the foe and strike.
static func _rush_hit(f, foe, sim, n: int) -> void:
	if foe.invulnerable() or not foe.state in ["hitstun", "launched"]:
		return   # it broke out, or the string cap knocked it away
	var side := 1.0 if f.x < foe.x else -1.0
	f.x = clampf(foe.x + side * 45.0, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	f.y = foe.y
	f.face = 1 if foe.x >= f.x else -1
	var launch := Vector2(4.0, 10.0) if n == RUSH_HITS.size() - 1 else Vector2.ZERO
	sim.power_hit(f, foe, RUSH_DMG, launch, 0.25, 4, false)

## Only one Spark Shot may be on screen for each player.
static func _spark_out(sim, i: int) -> bool:
	return sim.projectiles.any(func(p): return p.owner == i and p.get("spark", false))

static func _begin(f, m: String) -> void:
	f.start_move(m)
	f.state = "power"
	f.ki_hold = 0

static func _end(f) -> void:
	f.state = "air" if f.y > 0.0 else "normal"
	f.move = ""
	f.t = 0
