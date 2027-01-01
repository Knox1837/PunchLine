extends RefCounted
## Air combo rules. The state lives on the victim (see fighter.gd).

const LIMIT := 240      # unfrozen ticks before the next melee hit is a forced slam
const DECAY := 0.75     # share of damage kept with each further air hit
const FLOOR := 0.15     # and the least share it falls to
const GAIN_HITS := 4    # only this many air hits build meter
const HANG_TICKS := 14
const HANG_GRAVITY := 0.25
const SPIKE := Vector2(3.0, -12.0)
const MEMORY := 3       # a move is stale if it is among this many last to hit
const STALE_STOP := 20  # ticks everything holds still on a stale hit
const STALE_WINDOW := 6 # and ticks after that in which a tap still counts
const SLAMS := ["air_slam", "air_cleave", "air_heel", "comet"]

static func damage(base: float, n: int) -> int:
	return maxi(1, roundi(base * maxf(FLOOR, pow(DECAY, n))))

static func begin(foe) -> void:
	foe.air_combo = true

static func end(foe) -> void:
	foe.air_combo = false
	foe.air_n = 0
	foe.air_ticks = 0
	foe.air_recent.clear()
	foe.air_use = -1
	foe.stale_ttl = 0
	foe.stale_lock = false
	foe.stale_shut = false

## A hit that does not launch leaves a juggled foe juggled.
static func keep_up(foe, launched: bool) -> void:
	foe.state = "launched"
	foe.stun = 0
	if not launched:
		foe.vy = maxf(foe.vy, 6.5)
		foe.y = maxf(foe.y, 1.0)

## The variety rule: one move, however often it hits, against the last few.
static func register(sim, foe, move: String, use: int) -> void:
	if not foe.air_combo or use == foe.air_use:
		return
	foe.air_use = use
	var stale: bool = move in foe.air_recent
	foe.air_recent.append(move)
	if foe.air_recent.size() > MEMORY:
		foe.air_recent.pop_front()
	if not stale:
		return
	sim.emit({"type": "stale", "i": sim.idx_of(foe), "locked": foe.stale_lock})
	sim.freeze = maxi(sim.freeze, STALE_STOP)
	# A locked victim gets the window all the same, shut: tapping at the flash
	# then costs nothing further.
	foe.stale_shut = foe.stale_lock
	foe.stale_lock = false
	foe.stale_ttl = STALE_WINDOW

## An air move has landed on an airborne foe: the pair hang together, and the
## striker may attack again.
static func follow(att, foe) -> void:
	att.air_used = false
	att.chasing = true
	att.hang = HANG_TICKS
	foe.hang = HANG_TICKS
	att.vy = foe.vy

## Counts the air combo down. It is over once the victim is free or floored.
static func tick(f) -> void:
	if not f.air_combo:
		return
	if f.state in ["normal", "air", "down", "getup"]:
		end(f)
	else:
		f.air_ticks += 1
