extends RefCounted
## How a fighter stands, walks, guards, dashes, flies when launched and recovers.
## Each takes the fighter it moves (see fighter.gd).

const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Air := preload("res://scripts/sim/air.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")

static func tick_normal(f, inp: Dictionary, foe, sim, p_jump: bool, p_punch: bool, p_kick: bool, _p_ki: bool) -> void:
	f.face = 1 if foe.x >= f.x else -1
	# Holding the way to an enemy clone close behind turns to face it.
	var shade = sim.shade_against(f) if f._dir(inp) * f.face < 0.0 else null
	if shade != null and (shade.x - f.x) * f.face < 0.0 and absf(shade.x - f.x) < Ninja.TURN:
		f.face = -f.face
	var tapped := 1 if f.pressed(inp, "right") else (-1 if f.pressed(inp, "left") else 0)
	if f.free_dash > 0 and tapped != 0:
		f.free_dash = 0
		dash(f, tapped, sim)
		return
	f.blocking = bool(inp.get("block", false))
	f.guard_t = f.LEAP_GRACE if f.blocking else maxi(0, f.guard_t - 1)
	if p_jump and f.guard_t > 0 and f.rules.on_guard_jump(f):
		return
	if f.blocking:
		if f.pressed(inp, "block") and f.parry_cd == 0:
			f.parry = f.PARRY_TICKS
			f.parry_cd = f.PARRY_COOLDOWN
		if f.rules.on_guard_attack(f, p_punch, p_kick, foe):
			return
		if p_punch and sim.stage.snowballs:
			Snow.scoop(f)
			return
		f.brake()
		return
	# Consume a buffered press on the first actionable tick.
	if f.buffer != "":
		var m: String = f.buffer
		f.buffer = ""
		f.buffer_ttl = 0
		f.start_move(opening(f, m, inp))
		return
	if p_punch and p_kick:
		f.start_move("throw")
		return
	if p_punch and f.rasengan > 0:
		f._thrust()
		return
	if p_punch and f.weapon != "":
		Weapons.wind_up(f)
		return
	if p_punch:
		f.start_move(opening(f, "punch", inp))
		return
	if p_kick:
		f.start_move(opening(f, "kick", inp))
		return
	if p_jump:
		f.state = "squat"
		f.t = 0
		f.halt()
		return
	if tapped != 0:
		if tapped == f.tap_dir and f.tap_ttl > 0:
			dash(f, tapped, sim)
			return
		f.tap_dir = tapped
		f.tap_ttl = f.DASH_TAP
	if f.grip >= 1.0:
		f.vx = f._dir(inp) * f.WALK * f.speed()
	else:
		var want: float = f._dir(inp) * f.WALK * f.speed()
		f.skid = f.vx != 0.0 and want * f.vx <= 0.0
		f.vx = move_toward(f.vx, want, f.WALK * f.grip)

static func dash(f, dir: int, sim) -> void:
	f.state = "dash"
	f.t = 0
	f.dash_dir = dir
	f.tap_ttl = 0
	f.blocking = false
	sim.emit({"type": "dash", "i": sim.idx_of(f), "dir": dir})

static func tick_dash(f, p_jump: bool, p_punch: bool, p_kick: bool) -> void:
	f.t += 1
	var forward: bool = f.dash_dir == f.face
	f.vx = f.dash_dir * f.speed() * (f.DASH_SPEED if forward else f.BACKDASH_SPEED) * (1.0 if f.t < f.DASH_TICKS - 4 else 0.5)
	if forward and (p_punch or p_kick):
		if p_punch and not p_kick and f.rasengan > 0:
			f._thrust()
		else:
			f.start_move("throw" if p_punch and p_kick else ("rush" if p_punch else "slide"))
		f.vx = f.dash_dir * 7.0
	elif p_jump:
		f.state = "squat"
		f.t = 0
		f.halt()
	elif f.t >= f.DASH_TICKS:
		f.state = "normal"
		f.t = 0
		f.halt()

static func launched(f, _inp: Dictionary, sim, p_jump: bool) -> void:
	f.t += 1
	if f.t == 1:
		f.recover_asked = false
	if p_jump and f.t <= f.RECOVER_TO and not f.air_combo:
		f.recover_asked = true
	if f.recover_asked and f.t >= f.RECOVER_AT and f.y > 0.0 and not f.knocked_away and not f.no_recover and f.hp > 0:
		recover(f, sim)
		return
	f.vx *= 0.95
	f._pull()
	f.y += f.vy
	if f.y <= 0.0:
		f.y = 0.0
		if not f.bounced:
			# First landing: bounce back up.
			f.vy = 5.0
			f.vx *= 0.5
			f.bounced = true
			sim.emit({"type": "land", "i": sim.idx_of(f), "hard": true})
		else:
			# Second landing: knocked down.
			f.vy = 0.0
			f.state = "down"
			f.t = 0
			f.no_recover = false
			f.halt()

## Flip out of a launch: back in the air and free, but with no air attack.
static func recover(f, sim) -> void:
	f.state = "air"
	f.t = 0
	f.move = ""
	f.vx *= 0.3
	f.vy = maxf(f.vy, 5.0)
	f.grace = f.RECOVER_GRACE
	f.juggle = 0
	f.bounced = false
	f.recover_asked = false
	f.air_used = true
	f.air_jumps = 0
	Air.end(f)
	sim.emit({"type": "recover", "i": sim.idx_of(f), "x": f.x, "y": f.y})

## The move a button starts from neutral; holding toward or away changes it.
static func opening(f, button: String, inp: Dictionary) -> String:
	var way: float = f._dir(inp) * f.face
	if button == "punch":
		return "elbow" if way > 0.0 else ("hammer" if way < 0.0 else "jab")
	return "knee" if way > 0.0 else ("flip" if way < 0.0 else "kick")
