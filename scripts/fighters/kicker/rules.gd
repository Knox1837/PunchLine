extends "res://scripts/fighters/rules.gd"
## The Kicker's rules: Temper, the Leap, Ricochet and what its Ki button does.

const KICK_GAIN := 9.0         # Temper for a kick that hits
const KICK_BLOCK_GAIN := 3.0   # and for one that is blocked

## The Leap: a crouch anyone can hit him out of, then one fixed arc with no
## steering. Its height is the same under any gravity, so the Moon cannot throw
## him off the screen.
static func _tick_leap(f, kick: bool) -> void:
	f.t += 1
	if f.t < f.LEAP_CROUCH:
		return
	var up := sqrt(2.0 * f.gravity * f.LEAP_HEIGHT)
	if f.t == f.LEAP_CROUCH:
		f.vy = up
		f.vx = f.face * f.LEAP_DIST / (2.0 * up / f.gravity)
	f.vy -= f.gravity
	f.y = maxf(0.0, f.y + f.vy)
	if kick and f.vy < up * 0.45:
		f.start_move("heel_drop")
		f.vy = minf(f.vy, -2.0)
	elif f.y <= 0.0:
		f.state = "normal"
		f.move = ""
		f.t = 0
		f.vy = 0.0
		f.halt()

## Ricochet: hop back, coil in mid air, then kick off the air behind him.
## He can be hit out of any of it.
static func _tick_rico(f) -> void:
	f.t += 1
	if f.y < f.RICO_HEIGHT:
		f.vx = -f.face * f.RICO_HOP
		f.y = minf(f.RICO_HEIGHT, f.y + 6.0)
		return
	f.vx = 0.0
	f.rico_cling += 1
	if f.rico_cling >= f.RICO_CLING:
		f.rico_cling = 0
		f.rico_from = Vector2(f.x, f.y)
		f.start_move("ricochet")
		f.vy = 0.0

## A wall close behind him, as seen facing the foe.
static func _wall_behind(f, foe) -> bool:
	var gap: float = f.x - (f.LEFT + f.MARGIN) if foe.x >= f.x else f.WIDTH - f.MARGIN - f.x
	return gap <= f.RICO_WALL_RANGE

## Cheaper with a wall to set up against.
static func rico_cost(f, foe) -> float:
	return f.RICO_WALL_COST if _wall_behind(f, foe) else f.RICO_COST

static func _start_rico(f, foe, from_air: bool) -> void:
	f.rico_wall = _wall_behind(f, foe)
	f.ki -= rico_cost(f, foe)
	f.face = 1 if foe.x >= f.x else -1
	f.rico_cling = 0
	f.rico_air = from_air
	f.state = "power"
	f.move = "rico_back"
	f.t = 0
	f.vy = 0.0
	f.blocking = false

## A clean Ricochet opens a short window to jump after them. It outlasts the
## move, since he is usually back on the floor before a thumb can get to jump.
static func on_hit_landed(att, foe, mv: Dictionary) -> void:
	if mv.get("name", "") == "RICOCHET!" and foe.hp > 0:
		att.rico_window = att.RICO_CHASE_TICKS

static func on_tick(f) -> void:
	# Being hit closes it.
	if f.state in ["hitstun", "blockstun", "launched", "down", "getup"]:
		f.rico_window = 0
	f.rico_window = maxi(0, f.rico_window - 1)

## Jump in the window: pop the foe back up and follow them, for some Temper.
## Without it they are knocked down as usual, and nothing is spent.
static func on_chase(f, foe, sim) -> bool:
	if f.rico_window <= 0 or foe.state != "launched" or foe.knocked_away or f.ki < f.RICO_CHASE_COST:
		return false
	f.ki -= f.RICO_CHASE_COST
	f.rico_window = 0
	f.face = 1 if foe.x >= f.x else -1
	f.state = "air"
	f.move = ""
	f.t = 0
	f.vy = minf(f.JUMP_VY, sqrt(2.0 * f.gravity * maxf(0.0, f.AIR_TOP - f.y)))
	f.air_used = false
	f.chasing = true
	foe.vx = f.face * 1.5
	foe.vy = f.RICO_POP
	foe.y = maxf(foe.y, 1.0)
	foe.bounced = false
	sim.emit({"type": "jump", "i": sim.idx_of(f)})
	return true

## Ki picks a move by state and direction. Each starts here and ends the tick.
static func on_ki(f, inp: Dictionary, foe, _sim) -> bool:
	var toward: bool = inp.get("right" if f.face > 0 else "left", false)
	var back: bool = inp.get("left" if f.face > 0 else "right", false)
	if f.state == "air":
		if back and f.ki >= rico_cost(f, foe):
			_start_rico(f, foe, true)
			return true
		if f.ki >= 25.0:
			f.ki -= 25.0
			f.face = 1 if foe.x >= f.x else -1
			f.start_move("guillotine")
			f.vy = maxf(f.vy, 7.0)   # room to turn over
			return true
	elif inp.get("block", false):
		# The finisher, or nothing: never a cheaper move by accident.
		if f.ki >= 100.0:
			f.ki = 0.0
			f.face = 1 if foe.x >= f.x else -1
			f.start_move("eclipse")
			return true
	elif back and f.ki >= rico_cost(f, foe):
		_start_rico(f, foe, false)
		return true
	elif toward and f.ki >= 35.0:
		f.ki -= 35.0
		f.start_move("barrage")
		return true
	elif not toward and f.ki >= 30.0:
		f.ki -= 30.0
		f.start_move("cyclone")
		return true
	return false

static func on_guard_jump(f) -> bool:
	if f.leap_cd != 0:
		return false
	f.state = "power"
	f.move = "leap"
	f.t = 0
	f.guard_t = 0
	f.blocking = false
	f.leap_cd = f.LEAP_COOLDOWN
	f.halt()
	return true

static func on_power(f, inp: Dictionary, foe, sim, kick: bool) -> void:
	if f.move == "rico_back":
		_tick_rico(f)
	elif f.move == "leap":
		_tick_leap(f, kick)
	elif f.move == "leap_land":
		f.t += 1
		f.drag(0.6)
		if f.t >= f.land_ticks:
			f.state = "normal"
			f.move = ""
			f.t = 0
	else:
		Powers.tick(f, inp, foe, sim)

## Its ordinary kicks build Temper fast. Signature moves do not, or the ones that
## hit several times would pay for themselves.
static func _builds_temper(att, mv: Dictionary) -> bool:
	return String(mv.get("limb", "")).begins_with("f") and not mv.get("signature", false)

static func on_build_meter(att, mv: Dictionary, sim) -> void:
	if _builds_temper(att, mv):
		att.ki = minf(100.0, att.ki + KICK_GAIN)
	else:
		att.ki = minf(100.0, att.ki + float(mv.get("temper", att.kit.get("gain", 6.0))))

static func on_blocked_strike(att, mv: Dictionary) -> void:
	if _builds_temper(att, mv):
		att.ki = minf(100.0, att.ki + KICK_BLOCK_GAIN)
