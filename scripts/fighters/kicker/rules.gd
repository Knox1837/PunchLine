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

## Ricochet: spring back to the wall behind, cling, then kick off it.
## He can be hit out of any of it.
static func _tick_rico(f) -> void:
	f.t += 1
	var at_wall: bool = f.x <= f.LEFT + f.MARGIN + 70.0 if f.face > 0 else f.x >= f.WIDTH - f.MARGIN - 70.0
	# Started right by the wall, he still has to hop: a kick from the floor lands at once.
	if (not at_wall or f.y < f.RICO_HEIGHT) and f.t < f.RICO_MAX:
		f.vx = 0.0 if at_wall else -f.face * f.RICO_SPEED
		f.y = minf(f.RICO_HEIGHT, f.y + 6.0)
		return
	f.vx = 0.0
	f.rico_cling += 1
	if f.rico_cling >= f.RICO_CLING:
		f.rico_cling = 0
		f.rico_from = Vector2(f.x, f.y)
		f.start_move("ricochet")
		f.vy = 0.0

## Ki picks a move by state and direction. Each starts here and ends the tick.
static func on_ki(f, inp: Dictionary, foe, _sim) -> bool:
	var toward: bool = inp.get("right" if f.face > 0 else "left", false)
	var back: bool = inp.get("left" if f.face > 0 else "right", false)
	if f.state == "air":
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
	elif back and f.ki >= 40.0 and f.near_back_wall():
		f.ki -= 40.0
		f.rico_cling = 0
		f.state = "power"
		f.move = "rico_back"
		f.t = 0
		f.blocking = false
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
