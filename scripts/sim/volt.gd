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

const DROP_COST := 100.0     # the whole meter, never discounted
const DROP_DMG := 28
const DROP_CHIP := 0.22       # 6 through a block
const DROP_GONE := 10         # tick Volt leaves; a hit before then stops it
const DROP_LAND := 40         # tick it comes down, half a second later
const DROP_TICKS := 62
const DROP_WIDE := 70.0

const BURST_COST := 45.0     # Discharge, Volt's combo breaker
const BURST_COOLDOWN := 600

const OVERLOAD_TICKS := 300   # 5 s: a full meter surges, then empties
const OVERLOAD_SPEED := 1.25
const OVERLOAD_BONUS := 3      # extra damage per melee hit while overloaded

const BARRAGE_HITS := [4, 9, 14, 19, 24, 32]   # Chain Rush while overloaded
const BARRAGE_DMG := 3
const BARRAGE_LAST := 8        # the last blow, driven downwards
const BARRAGE_TICKS := 44

const CLAP_COST := 35.0
const CLAP_TICK := 10        # the tick the shockwave leaves the ground
const CLAP_TICKS := 24
const CLAP_RANGE := 160.0
const CLAP_DMG := 12

const STEP_COST := 20.0
const STEP_AT := 6          # the tick Volt moves; it can be hit out before then
const STEP_TICKS := 14
const STEP_GAP := 55.0      # how far from the foe it arrives

static func is_volt(f) -> bool:
	return f.kit.get("static", false)

static func update(f) -> void:
	f.mark = maxi(0, f.mark - 1)
	f.idle_ticks += 1
	if not is_volt(f):
		return
	if f.overload > 0:
		# Overloaded: the meter holds full, then empties when the surge ends.
		f.overload -= 1
		if f.overload == 0:
			f.ki = 0.0
		return
	if f.ki >= 100.0:
		f.overload = OVERLOAD_TICKS
		return
	if f.idle_ticks > DRAIN_AFTER:
		f.ki = maxf(0.0, f.ki - DRAIN)

static func overloaded(f) -> bool:
	return is_volt(f) and f.overload > 0

## Extra damage for each melee hit while overloaded.
static func overload_bonus(striker) -> int:
	return OVERLOAD_BONUS if overloaded(striker) else 0

static func landed(f) -> void:
	f.idle_ticks = 0
	f.ki = minf(100.0, f.ki + GAIN)

## A fresh Ki press. Like the Ki blast, it needs Volt free on the ground.
static func press(f, inp: Dictionary, sim) -> void:
	if f.y > 0.0 or f.state != "normal":
		return
	var toward: bool = inp.get("right" if f.face == 1 else "left", false)
	var away: bool = inp.get("left" if f.face == 1 else "right", false)
	if away and f.ki >= DROP_COST:
		f.ki = 0.0
		f.overload = 0
		_begin(f, "thunder_drop")
	elif inp.get("block", false) and f.ki >= f.cost(ARC_COST):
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
	elif f.move == "thunder_drop":
		_drop(f, foe, sim)
		if f.t >= DROP_TICKS:
			_end(f)
	elif f.move == "thunderclap":
		if f.t == CLAP_TICK:
			_clap(f, foe, sim)
		if f.t >= CLAP_TICKS:
			_end(f)
	elif f.move == "barrage":
		var hit: int = BARRAGE_HITS.find(f.t)
		if hit >= 0:
			_barrage_hit(f, foe, sim, hit)
		if f.t >= BARRAGE_TICKS:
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
	_begin(f, "barrage" if overloaded(f) else "chain_rush")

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

static func gone(f) -> bool:
	return f.state == "power" and f.move == "thunder_drop" and f.t >= DROP_GONE and f.t < DROP_LAND

## Aimed where the foe stood as Volt left, so moving away beats it.
static func _drop(f, foe, sim) -> void:
	if f.t == DROP_GONE:
		f.strike_x = foe.x
	if gone(f):
		f.grace = 2
	if f.t != DROP_LAND:
		return
	f.x = clampf(f.strike_x - f.face * 20.0, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	if absf(foe.x - f.strike_x) < DROP_WIDE and foe.y < 90.0 and not foe.invulnerable():
		f.face = 1 if foe.x >= f.x else -1
		sim.power_hit(f, foe, DROP_DMG, Vector2(4.0, 11.0), DROP_CHIP, 12, false)

static func _barrage_hit(f, foe, sim, n: int) -> void:
	if foe.invulnerable() or not foe.state in ["hitstun", "launched"]:
		return   # it broke out, or the string cap knocked it away
	var side := 1.0 if f.x < foe.x else -1.0
	f.x = clampf(foe.x + side * 45.0, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	f.y = foe.y
	f.face = 1 if foe.x >= f.x else -1
	var last: bool = n == BARRAGE_HITS.size() - 1
	var launch := Vector2(5.0, -9.0) if last else Vector2.ZERO
	sim.power_hit(f, foe, BARRAGE_LAST if last else BARRAGE_DMG, launch, 0.25, 8 if last else 2, false)

## Block + kick on the ground: both fists to the floor, and a shockwave that
## knocks back anyone close by.
static func can_clap(f) -> bool:
	return is_volt(f) and f.state == "normal" and f.y <= 0.0 and f.ki >= f.cost(CLAP_COST)

static func clap(f) -> void:
	f.ki -= f.cost(CLAP_COST)
	_begin(f, "thunderclap")

static func _clap(f, foe, sim) -> void:
	if absf(foe.x - f.x) < CLAP_RANGE and foe.y < 90.0 and not foe.invulnerable():
		sim.power_hit(f, foe, CLAP_DMG, Vector2(1.5, 9.0), 0.25, 10, false)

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
