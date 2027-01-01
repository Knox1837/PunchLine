extends RefCounted
## Air combo rules. The state lives on the victim (see fighter.gd).

const LIMIT := 240      # unfrozen ticks before the next melee hit is a forced slam
const DECAY := 0.75     # share of damage kept with each further air hit
const FLOOR := 0.15     # and the least share it falls to
const GAIN_HITS := 4    # only this many air hits build meter
const HANG_TICKS := 14
const HANG_GRAVITY := 0.25
const SPIKE := Vector2(3.0, -12.0)
const SLAMS := ["air_slam", "air_cleave"]

static func damage(base: float, n: int) -> int:
	return maxi(1, roundi(base * maxf(FLOOR, pow(DECAY, n))))

static func begin(foe) -> void:
	foe.air_combo = true

static func end(foe) -> void:
	foe.air_combo = false
	foe.air_n = 0
	foe.air_ticks = 0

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
