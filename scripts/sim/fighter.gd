extends RefCounted
## One fighter's state machine. Rules only: no drawing, no input polling.
## x is horizontal position; y is height above the floor (0 = standing on it), vy > 0 is up.

const Moves := preload("res://scripts/sim/moves.gd")

const Powers := preload("res://scripts/sim/powers.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")
const Air := preload("res://scripts/sim/air.gd")
const Cinder := preload("res://scripts/fighters/cinder/rules.gd")

const WALK := 4.5
const JUMP_VY := 13.0
const AIR_JUMP_VY := 11.0   # a second jump, made in the air by a kit that has one
const AIR_TOP := 280.0      # it carries no higher than this, however weak the gravity
const GRAVITY := 0.7
const SQUAT_TICKS := 4
const LEFT := -300.0   # the stage runs from here
const WIDTH := 1200.0  # to here, its right-hand wall
const MARGIN := 25.0
const BODY_H := 130.0
const PASS_GAP := 35.0   # how close an air rush comes

const PARRY_TICKS := 6      # window after a fresh block press
const PARRY_COOLDOWN := 24  # ticks before another press can open a window

const PERFECT_TICKS := 3    # blocking this close to the hit is a perfect parry
const PERFECT_KI := 20.0    # on top of what any parry pays
const PERFECT_SHADOW := 25.0
const FREE_DASH := 40       # ticks in which one tap dashes after a perfect parry

const PARRY_STUN := 30      # attacker's stun after being parried

const DOWN_TICKS := 40
const GETUP_TICKS := 18
const WAKE_GRACE := 10    # still untouchable this long after getting up

const MAX_STRING := 7     # this many hits in one string knocks the victim clear
const STRING_RESET := 30  # ticks free of stun before the string is forgotten
const STUN_DECAY := 2     # stun lost per hit after the third
const MIN_STUN := 12      # still long enough for cancel chains to connect

const BURST_COST := 35.0
const BURST_RANGE := 170.0
const BURST_GRACE := 24

const DASH_TAP := 14        # second press must come within this many ticks
const DASH_TICKS := 14
const DASH_SPEED := 11.0
const BACKDASH_SPEED := 9.0
const BACKDASH_SAFE := 8    # invulnerable ticks at the start of a backdash

# Air recovery: jump tapped early in a launch flips the victim out.
const RECOVER_AT := 10      # the flip happens no sooner than this into the launch
const RECOVER_TO := 18      # the last tick a tap still counts
const RECOVER_GRACE := 8    # untouchable only this long, so it can be baited

# Overdrive: once a match, low health brings a short burst of power.
const OVERDRIVE_AT := 0.3     # share of full health that sets it off
const OVERDRIVE_TICKS := 300  # 5 s
const OVERDRIVE_SPEED := 1.35
const OVERDRIVE_COST := 0.5   # share of the usual Ki cost

const THROW_SLOP := 2       # punch and kick this close together count as a throw

const SLIDE := 0.3          # share of the usual friction left on a floor with no grip at all

var gravity := GRAVITY  # set per stage by the sim
var grip := 1.0         # floor traction, set per stage; below 1 the fighter slides
var skid := false       # sliding on, feet planted, rather than walking
var x := 0.0
var y := 0.0
var vx := 0.0
var vy := 0.0
var face := 1
var hp := 100
var ki := 25.0
var state := "normal"   # normal squat air attack power hitstun blockstun launched down getup
var move := ""
var t := 0              # ticks spent in the current state
var hit_done := false
var blocking := false
var parry := 0          # ticks left in the parry window
var parry_cd := 0
var stun := 0
var chain_next := ""
var buffer := ""
var buffer_ttl := 0
var juggle := 0
var air_combo := false        # being juggled (see air.gd)
var air_n := 0                # hits taken in this air combo
var air_ticks := 0
var hang := 0                 # ticks of light gravity after an air hit
var use_id := 0               # counts the moves this fighter has started
var air_recent: Array[String] = []   # the last moves to hit in this air combo
var air_use := -1             # the use_id of the last one counted
var stale_ttl := 0            # ticks left to tap jump out of a repeated move
var stale_lock := false       # jumped at the wrong time: the next repeat offers nothing
var stale_shut := false       # this window is the one that was forfeited
var bounced := false
var combo := 0
var chain_hits := 0     # hits taken in the current string
var calm := 0           # ticks since last stunned or floored
var grace := 0          # ticks of invulnerability left
var knocked_away := false
var tap_dir := 0
var tap_ttl := 0
var dash_dir := 0
var connected := false   # the current move landed unblocked
var guarded := false     # or was stopped by a block
var air_used := false    # a whiffed air move is the last until landing
var air_next := ""       # the air move pressed during this one
var cyclone_used := false   # Volt Cyclone is once per jump
var air_jumps := 0       # jumps left before landing (see roster.gd)
var chasing := false     # jumped after a launched foe
var flare := 0           # ticks left of a flare dash (see cinder.gd)
var flare_dir := 1.0     # the way it flies
var flares := 0          # dashes used since landing
var burn := 0            # ticks toward the next point lost to full Heat
var charge := 0.0
var ki_hold := 0         # ticks Ki was held past the point a blast would fire
var held: Dictionary = {}
var weapon := ""         # the weapon in hand, if any (see weapons.gd)
var title := ""
var walk := 0.0
var kit_id := Roster.DEFAULT
var kit: Dictionary = {}  # the character's numbers (see roster.gd)
var max_hp := 100
var shadow := 0.0         # the Ninja's gauge, in place of Ki (see ninja.gd)
var pouch := 0            # kunai ready to throw
var refills: Array = []   # ticks until each thrown one is replaced
const LEAP_CROUCH := 14
const LEAP_HEIGHT := 150.0
const LEAP_DIST := 260.0
const LEAP_COOLDOWN := 180
const LEAP_LAND := 20     # stuck this long after a heel drop that missed or was blocked
var leap_cd := 0
const GUILLOTINE_LAND := 36
var land_ticks := LEAP_LAND   # how long this landing holds him
const LEAP_GRACE := 10   # a touch pad cannot hold down and up at once
var guard_t := 0
const RICO_RANGE := 220.0   # how close to the wall behind him he must be
const RICO_SPEED := 8.0
const RICO_MAX := 50
const RICO_HEIGHT := 45.0
const RICO_CLING := 8
var rico_from := Vector2.ZERO   # where he pushed off, for the wind burst
var rico_cling := 0
var sub_cd := 0           # ticks until the Substitution is ready again
var warp := 0             # ticks left to teleport to a kunai that landed
var warp_dir := 1         # the way that kunai was flying
var warp_cd := 0          # ticks until a teleport can be offered again
var rasengan := 0         # ticks left on the Rasengan in hand, if one is formed
var recover_asked := false   # jump was tapped in time during this launch
var no_recover := false      # this launch cannot be flipped out of (a throw)
var free_dash := 0           # ticks left to dash with a single tap
var overdrive := 0           # ticks of overdrive left
var overdrive_used := false
var mark := 0                # ticks left on the Mark Volt has put on this fighter
var rushed := false           # already Chain Rushed in the current string
var strike_x := 0.0           # where a Thunder Drop will land
var overload := 0          # ticks of Electrical Overload left (see volt.gd)
var cage_cd := 0             # ticks until Volt can cast Electric Cage again
var caged := 0               # ticks left held in an Electric Cage
var idle_ticks := 0          # ticks since Volt last landed a hit
var aim := 0.0              # height the eye beam points at
var beam_to := Vector2.ZERO # where the eye beam ends: stage x, height
var laser_jump := false     # the eye beam was started with jump held too

func _init(x0: float, face0: int, title0: String, kit0: String = Roster.DEFAULT) -> void:
	x = x0
	face = face0
	title = title0
	kit_id = kit0
	kit = Roster.get_kit(kit0)
	max_hp = int(kit.hp)
	hp = max_hp
	ki = float(kit.get("start_ki", 25.0)) if kit.ki else 0.0
	pouch = int(kit.pouch)

## True on the tick a key goes from up to down.
func pressed(inp: Dictionary, key: String) -> bool:
	return bool(inp.get(key, false)) and not bool(held.get(key, false))

func speed() -> float:
	var s: float = OVERDRIVE_SPEED if overdrive > 0 else 1.0
	if Cinder.is_cinder(self):
		s *= Cinder.speed(self)
	return s * Volt.OVERLOAD_SPEED if Volt.overloaded(self) else s

## What a Ki power costs right now. Full-meter powers don't use this.
func cost(ki_cost: float) -> float:
	return ki_cost * (OVERDRIVE_COST if overdrive > 0 else 1.0)

func _tick_overdrive(sim) -> void:
	if overdrive > 0:
		overdrive -= 1
		if not kit.ki:
			sub_cd = maxi(0, sub_cd - 1)   # the Substitution comes back twice as fast
			warp_cd = maxi(0, warp_cd - 1)   # and so does the teleport
	elif not overdrive_used and hp > 0 and hp <= max_hp * OVERDRIVE_AT:
		overdrive_used = true
		overdrive = OVERDRIVE_TICKS
		sim.emit({"type": "overdrive", "i": sim.idx_of(self), "x": x, "y": y})

func can_act() -> bool:
	return state == "normal"

## A Flash Cut in flight slips past what is thrown or fired at it.
func slips() -> bool:
	return state == "power" and move == "flash_cut" and not hit_done and t > Ninja.FLASH_WIND and t <= Ninja.FLASH_WIND + Ninja.FLASH_TRAVEL

func invulnerable() -> bool:
	if state == "dash" and dash_dir != face and t < BACKDASH_SAFE:
		return true
	return state in ["down", "getup"] or grace > 0 or (knocked_away and state == "launched")

func body_top() -> float:
	# The Cyclone is low to the floor: high shots pass over it.
	if state == "attack" and move == "cyclone":
		return y + 55.0
	return y + BODY_H

func total_ticks(mv: Dictionary) -> int:
	# A quick fighter is done sooner, but never before the move is.
	return int(mv.startup) + int(mv.hold) + maxi(0, int(mv.recovery) - int(kit.get("snap", 0)))

func start_move(name: String) -> void:
	name = kit.swap.get(name, name)
	use_id += 1
	state = "attack"
	move = name
	t = 0
	grace = 0
	hit_done = false
	blocking = false
	chain_next = ""
	buffer = ""
	buffer_ttl = 0
	connected = false
	air_next = ""
	flare = 0
	if Moves.is_air(name) and y > 0.0:
		air_used = true
	guarded = false
	if Moves.MOVES.get(name, {}).get("orb", false):
		rasengan = 0
	# Air moves keep the jump's momentum.
	if not Moves.is_air(name):
		halt()

## Advance this fighter by one tick (1/60 s).
func update(inp: Dictionary, foe, sim) -> void:
	var p_jump := pressed(inp, "jump")
	var p_punch := pressed(inp, "punch")
	var p_kick := pressed(inp, "kick")
	var p_ki := pressed(inp, "ki")
	Air.tick(self)

	if buffer != "":
		buffer_ttl -= 1
		if buffer_ttl < 0:
			buffer = ""
	blocking = false
	skid = false
	parry = maxi(0, parry - 1)
	parry_cd = maxi(0, parry_cd - 1)
	grace = maxi(0, grace - 1)
	tap_ttl = maxi(0, tap_ttl - 1)
	hang = maxi(0, hang - 1)
	if y <= 0.0:
		air_used = false
		cyclone_used = false
		air_jumps = int(kit.air_jumps)
		if vy <= 0.0:
			chasing = false
	calm = 0 if state in ["hitstun", "blockstun", "launched", "down", "getup"] else calm + 1
	if calm >= STRING_RESET:
		chain_hits = 0
	if chain_hits == 0:
		rushed = false
	sub_cd = maxi(0, sub_cd - 1)
	leap_cd = maxi(0, leap_cd - 1)
	free_dash = maxi(0, free_dash - 1)
	warp = maxi(0, warp - 1)
	warp_cd = maxi(0, warp_cd - 1)
	Ninja.restock(self)
	_tick_overdrive(sim)
	Volt.update(self)
	Cinder.update(self)
	if rasengan > 0:
		# Being hit scatters it.
		rasengan = 0 if state in ["hitstun", "launched", "down", "getup"] else rasengan - 1

	if p_ki and Volt.can_rush(self, foe):
		Volt.rush(self, foe, sim)
	elif p_ki and can_warp():
		Ninja.warp(self, foe, sim)
	elif p_ki and Cinder.is_cinder(self) and Cinder.press(self, inp, foe, sim):
		held = inp.duplicate()
		if flare == 0:
			return
	elif p_ki and state in ["normal", "squat", "air"]:
		if Volt.is_volt(self):
			Volt.press(self, inp, sim)
		elif kit.get("kicker", false):
			var toward: bool = inp.get("right" if face > 0 else "left", false)
			var back: bool = inp.get("left" if face > 0 else "right", false)
			if state == "air":
				if ki >= 25.0:
					ki -= 25.0
					face = 1 if foe.x >= x else -1
					start_move("guillotine")
					vy = maxf(vy, 7.0)   # room to turn over
					held = inp.duplicate()
					return
			elif inp.get("block", false):
				# The finisher, or nothing: never a cheaper move by accident.
				if ki >= 100.0:
					ki = 0.0
					face = 1 if foe.x >= x else -1
					start_move("eclipse")
					held = inp.duplicate()
					return
			elif back and ki >= 40.0 and near_back_wall():
				ki -= 40.0
				rico_cling = 0
				state = "power"
				move = "rico_back"
				t = 0
				blocking = false
				held = inp.duplicate()
				return
			elif toward and ki >= 35.0:
				ki -= 35.0
				start_move("barrage")
				held = inp.duplicate()
				return
			elif not toward and ki >= 30.0:
				ki -= 30.0
				start_move("cyclone")
				held = inp.duplicate()
				return
		elif kit.ki:
			Powers.press(self, inp, sim)
		else:
			Ninja.press(self, inp, sim)
	elif p_ki and can_burst():
		if kit.ki:
			_burst(foe, sim)
		else:
			Ninja.substitute(self, foe, sim)

	# A Rasengan can be driven in straight out of a teleport, without waiting to arrive.
	if p_punch and rasengan > 0 and state == "power" and move == "warp":
		_thrust()

	# A repeated move opens a way out of an air combo; jumping at any other time
	# gives up the next one.
	if p_jump and air_combo:
		if stale_ttl == 0:
			stale_lock = true
		elif not stale_shut and state in ["launched", "hitstun"] and not knocked_away and hp > 0:
			_recover(sim)
			held = inp.duplicate()
			return
	stale_ttl = maxi(0, stale_ttl - 1)

	match state:
		"normal":
			_tick_normal(inp, foe, sim, p_jump, p_punch, p_kick, p_ki)
		"dash":
			_tick_dash(p_jump, p_punch, p_kick)
		"squat":
			brake()
			t += 1
			if t >= SQUAT_TICKS:
				state = "air"
				t = 0
				vy = JUMP_VY
				sim.emit({"type": "jump", "i": sim.idx_of(self)})
		"air":
			vx = _dir(inp) * WALK * speed()
			if p_jump and air_jumps > 0:
				# A jump off nothing: it turns to face the foe, and is a jump
				# like any other, so it allows an air string of its own.
				air_jumps -= 1
				air_used = false
				face = 1 if foe.x >= x else -1
				vy = maxf(vy, minf(AIR_JUMP_VY, sqrt(2.0 * gravity * maxf(0.0, AIR_TOP - y))))
				sim.emit({"type": "jump", "i": sim.idx_of(self), "air": true, "x": x, "y": y})
			if (p_punch or p_kick) and move == "" and not air_used:
				face = 1 if foe.x >= x else -1
				start_move(air_move("punch" if p_punch else "kick", inp))
			if flare > 0:
				Cinder.fly(self, foe)
			else:
				_pull()
			y += vy
			if y <= 0.0:
				y = 0.0
				vy = 0.0
				if state == "attack" and Moves.is_air(move):
					state = "normal"
					move = ""
					t = 0
					hit_done = false
				else:
					state = "normal"
					t = 0
					halt()
					sim.emit({"type": "land", "i": sim.idx_of(self), "hard": false})
		"attack":
			var mv: Dictionary = Moves.MOVES[move]
			var air: bool = Moves.is_air(move)
			if air:
				_pull()
				if flying():
					vy = 0.0
				y = maxf(0.0, y + vy)
				if y <= 0.0:
					# Only the Heel Drop is also punished for being blocked.
					var whiffed: bool = not connected and not (guarded and move != "heel_drop")
					var stuck: bool = move in ["heel_drop", "ricochet", "guillotine"] and (whiffed or (move == "heel_drop" and foe.state == "blockstun"))
					land_ticks = GUILLOTINE_LAND if move == "guillotine" else LEAP_LAND
					state = "power" if stuck else "normal"
					move = "leap_land" if stuck else ""
					t = 0
					vy = 0.0
					held = inp.duplicate()
					return
			if p_jump and connected and mv.get("jump_cancel", false):
				# Follow a launched foe into the air.
				state = "air"
				move = ""
				t = 0
				vy = JUMP_VY
				air_used = false
				chasing = true
				held = inp.duplicate()
				sim.emit({"type": "jump", "i": sim.idx_of(self)})
				return
			var other: bool = (move == kit.swap.get("jab", "jab") and p_kick) or (move == kit.swap.get("kick", "kick") and p_punch)
			if other and t < THROW_SLOP and not hit_done:
				start_move("throw")
				held = inp.duplicate()
				return
			if air and (p_punch or p_kick):
				air_next = air_move("punch" if p_punch else "kick", inp)
			if air and air_next != "" and air_next != move and connected and _can_flow(foe):
				_follow_on(foe)
				held = inp.duplicate()
				return
			# Queue up to two presses so fast strings are not swallowed.
			if not air and (p_punch or p_kick) and chain_next.length() < 2:
				chain_next += "p" if p_punch else "k"
			if chain_next != "" and hit_done and t <= int(mv.startup) + int(mv.hold) + Moves.CHAIN_LATE:
				var button := "punch" if chain_next[0] == "p" else "kick"
				if mv.next.has(button):
					var rest := chain_next.substr(1)
					start_move(mv.next[button])
					chain_next = rest
					# Or the same press would count again next tick.
					held = inp.duplicate()
					return
			t += 1
			if move == "guillotine" and t == int(mv.startup):
				vy = minf(vy, -9.0)   # the leg comes down and he with it
			if mv.has("rehit") and t in mv.rehit and not (mv.has("linger") and connected):
				hit_done = false
			# A heel drop stays live until it connects or he lands.
			if mv.has("linger") and t > int(mv.startup) and not (connected or guarded):
				hit_done = false
			if mv.has("flat") and (connected or guarded):
				vx = -face * 3.0   # springs off whatever he hit
			elif mv.has("flat") and t > int(mv.startup) + int(mv.hold):
				vx *= 0.85
			elif mv.has("drift"):
				vx = face * float(mv.drift)
			elif mv.has("advance") and t <= int(mv.startup):
				var step := float(mv.advance)
				if air:
					# An air rush closes the gap and stops there, not out the far side.
					step = clampf((foe.x - x) * face - PASS_GAP, 0.0, step)
				vx = face * step
			elif air:
				vx *= 0.95
			else:
				drag(0.8)
			if t >= total_ticks(mv) and mv.has("into"):
				start_move(mv.into)
			elif t >= total_ticks(mv):
				# The same move again waits for this one to finish.
				if air and air_next != "" and connected and y > 0.0 and foe.air_combo and _can_flow(foe):
					_follow_on(foe)
					held = inp.duplicate()
					return
				state = "air" if y > 0.0 else "normal"
				move = ""
				t = 0
				hit_done = false
				chain_next = ""
				halt()
		"hitstun", "blockstun":
			stun -= 1
			drag(0.8)
			_fall()
			# A held block stays up, so a string cannot slip past it.
			var guard: bool = inp.get("block", false) and y <= 0.0
			blocking = guard and state == "blockstun"
			if stun <= 0:
				stun = 0
				state = "air" if y > 0.0 else "normal"
				t = 0
				blocking = guard
		"launched":
			_launched_physics(inp, sim, p_jump)
		"down":
			drag(0.9)
			t += 1
			if t >= DOWN_TICKS:
				state = "getup"
				t = 0
				halt()
		"getup":
			drag(0.9)
			t += 1
			if t >= GETUP_TICKS:
				state = "normal"
				t = 0
				halt()
				chain_hits = 0
				juggle = 0
				knocked_away = false
				grace = WAKE_GRACE
		"power":
			if move == "rico_back":
				_tick_rico()
			elif move == "leap":
				_tick_leap(p_kick)
			elif move == "leap_land":
				t += 1
				drag(0.6)
				if t >= land_ticks:
					state = "normal"
					move = ""
					t = 0
			else:
				Powers.tick(self, inp, foe, sim)

	var rushing: bool = state == "attack" and Moves.is_air(move) and Moves.MOVES[move].has("advance") and t <= int(Moves.MOVES[move].startup)
	# The Kicker's dives fly their own line.
	var diving: bool = Moves.MOVES.get(move, {}).get("linger", false)
	if chasing and not rushing and not diving and (state == "air" or Moves.is_air(move)):
		vx = clampf((foe.x - face * 55.0 - x) * 0.2, -9.0, 9.0)
	x = clampf(x + vx, LEFT + MARGIN, WIDTH - MARGIN)
	if state == "normal" and vx != 0.0 and not skid:
		walk += 0.25
	held = inp.duplicate()

## The Leap: a crouch anyone can hit him out of, then one fixed arc with no
## steering. Its height is the same under any gravity, so the Moon cannot throw
## him off the screen.
func _tick_leap(p_kick: bool) -> void:
	t += 1
	if t < LEAP_CROUCH:
		return
	var up := sqrt(2.0 * gravity * LEAP_HEIGHT)
	if t == LEAP_CROUCH:
		vy = up
		vx = face * LEAP_DIST / (2.0 * up / gravity)
	vy -= gravity
	y = maxf(0.0, y + vy)
	if p_kick and vy < up * 0.45:
		start_move("heel_drop")
		vy = minf(vy, -2.0)
	elif y <= 0.0:
		state = "normal"
		move = ""
		t = 0
		vy = 0.0
		halt()

func near_back_wall() -> bool:
	var gap: float = x - (LEFT + MARGIN) if face > 0 else WIDTH - MARGIN - x
	return gap <= RICO_RANGE

func flying() -> bool:
	if state != "attack" or connected or guarded or move != "ricochet":
		return false
	var mv: Dictionary = Moves.MOVES.ricochet
	return t < int(mv.startup) + int(mv.hold)

## Ricochet: spring back to the wall behind, cling, then kick off it.
## He can be hit out of any of it.
func _tick_rico() -> void:
	t += 1
	var at_wall: bool = x <= LEFT + MARGIN + 70.0 if face > 0 else x >= WIDTH - MARGIN - 70.0
	# Started right by the wall, he still has to hop: a kick from the floor lands at once.
	if (not at_wall or y < RICO_HEIGHT) and t < RICO_MAX:
		vx = 0.0 if at_wall else -face * RICO_SPEED
		y = minf(RICO_HEIGHT, y + 6.0)
		return
	vx = 0.0
	rico_cling += 1
	if rico_cling >= RICO_CLING:
		rico_cling = 0
		rico_from = Vector2(x, y)
		start_move("ricochet")
		vy = 0.0

## A dead stop where the floor has grip; on a slippery one the momentum carries on.
func halt() -> void:
	if grip >= 1.0 or y > 0.0:
		vx = 0.0

## One tick of standing still: instant with grip, a slow skid to a stop without.
func brake() -> void:
	if grip >= 1.0 or y > 0.0:
		vx = 0.0
	else:
		vx = move_toward(vx, 0.0, WALK * grip)

## One tick of friction: `keep` is the share of speed left on a floor with grip.
func drag(keep: float) -> void:
	if grip >= 1.0 or y > 0.0:
		vx *= keep
	else:
		vx *= lerpf(1.0, keep, lerpf(SLIDE, 1.0, grip))

## Gravity for states that don't steer the jump themselves.
func _fall() -> void:
	if y > 0.0 or vy > 0.0:
		_pull()
		y = maxf(0.0, y + vy)
		if y <= 0.0:
			vy = 0.0

## One tick of gravity: lighter while an air hit holds the fighter up, and then
## nothing carries it further off the top of the screen.
func _pull() -> void:
	vy -= gravity * (Air.HANG_GRAVITY if hang > 0 else 1.0)
	if hang > 0 and y >= AIR_TOP:
		vy = minf(vy, 0.0)

## The move an air attack button makes; toward or away from the foe changes it.
func air_move(button: String, inp: Dictionary) -> String:
	if button == "punch" and rasengan > 0:
		return "air_rasengan"
	var way := _dir(inp) * face
	var name: String
	if button == "punch":
		name = "air_rush" if way > 0.0 else ("air_slam" if way < 0.0 else "air_punch")
	else:
		name = "air_spin" if way > 0.0 else ("air_flip" if way < 0.0 else "air_kick")
	return kit.swap.get(name, name)

## Any air move flows into any other on a juggled foe. Against one who is only
## jumping there is just the short string: punch, kick, slam.
func _can_flow(foe) -> bool:
	# A slam, or one of the Kicker's dives, is seen through.
	if move in Air.SLAMS or Moves.MOVES[move].get("linger", false):
		return false
	if foe.air_combo or air_next in Air.SLAMS:
		return true
	return move == kit.swap.get("air_punch", "air_punch") and air_next == kit.swap.get("air_kick", "air_kick")

## Start the air move waiting in air_next, turned toward the foe.
func _follow_on(foe) -> void:
	face = 1 if foe.x >= x else -1
	start_move(air_next)

## A combo breaker: Ki pressed while being hit. It costs Ki, or for a
## character without Ki it waits on a cooldown.
func can_burst() -> bool:
	var paid: bool = ki >= cost(BURST_COST) if kit.ki else sub_cd == 0
	if Volt.is_volt(self):
		paid = ki >= cost(Volt.BURST_COST) and sub_cd == 0
	return state in ["hitstun", "launched"] and not knocked_away and paid and hp > 0

func _thrust() -> void:
	air_used = air_used or y > 0.0
	start_move("air_rasengan" if y > 0.0 else "rasengan")

## A kunai has landed and the Ninja is free to follow it, or still finishing a throw.
func can_warp() -> bool:
	var free: bool = state in ["normal", "squat", "air"] or (state == "power" and move == "kunai_throw")
	return warp > 0 and free and hp > 0

## Nobody carries two weapons; a pouch takes a kunai only when one is missing.
func wants_weapon() -> bool:
	return weapon == "" and (int(kit.pouch) == 0 or pouch < int(kit.pouch))

func _burst(foe, sim) -> void:
	if Volt.is_volt(self):
		ki -= cost(Volt.BURST_COST)
		sub_cd = Volt.BURST_COOLDOWN
	else:
		ki -= cost(BURST_COST)
	state = "air" if y > 0.0 else "normal"
	t = 0
	stun = 0
	vx = 0.0
	vy = 0.0
	chain_hits = 0
	juggle = 0
	Air.end(self)
	grace = BURST_GRACE
	if absf(foe.x - x) < BURST_RANGE and not foe.invulnerable():
		foe.shove(1 if foe.x >= x else -1)
	sim.freeze = maxi(sim.freeze, 8)
	sim.emit({"type": "burst", "i": sim.idx_of(self)})

## Knocked away without damage, dropping whatever it was doing.
func shove(dir: int) -> void:
	state = "hitstun"
	stun = 20
	t = 0
	vx = dir * 14.0
	move = ""
	hit_done = false
	blocking = false
	chain_next = ""

## The move a button starts from neutral; holding toward or away changes it.
func _opening(button: String, inp: Dictionary) -> String:
	var way := _dir(inp) * face
	if button == "punch":
		return "elbow" if way > 0.0 else ("hammer" if way < 0.0 else "jab")
	return "knee" if way > 0.0 else ("flip" if way < 0.0 else "kick")

func _dir(inp: Dictionary) -> float:
	return (1.0 if inp.get("right", false) else 0.0) - (1.0 if inp.get("left", false) else 0.0)

func _chainable(button: String) -> bool:
	return move != "" and Moves.MOVES.has(move) and Moves.MOVES[move].next.has(button)

func _tick_normal(inp: Dictionary, foe, sim, p_jump: bool, p_punch: bool, p_kick: bool, _p_ki: bool) -> void:
	face = 1 if foe.x >= x else -1
	# Holding the way to an enemy clone close behind turns to face it.
	var shade = sim.shade_against(self) if _dir(inp) * face < 0.0 else null
	if shade != null and (shade.x - x) * face < 0.0 and absf(shade.x - x) < Ninja.TURN:
		face = -face
	var tapped := 1 if pressed(inp, "right") else (-1 if pressed(inp, "left") else 0)
	if free_dash > 0 and tapped != 0:
		free_dash = 0
		_dash(tapped, sim)
		return
	blocking = bool(inp.get("block", false))
	guard_t = LEAP_GRACE if blocking else maxi(0, guard_t - 1)
	if p_jump and guard_t > 0 and leap_cd == 0 and kit.get("kicker", false):
		state = "power"
		move = "leap"
		t = 0
		guard_t = 0
		blocking = false
		leap_cd = LEAP_COOLDOWN
		halt()
		return
	if blocking:
		if pressed(inp, "block") and parry_cd == 0:
			parry = PARRY_TICKS
			parry_cd = PARRY_COOLDOWN
		if p_kick and Volt.can_clap(self):
			Volt.clap(self)
			return
		if p_punch and Volt.can_cage(self):
			Volt.cage(self, foe)
			return
		if p_punch and sim.stage.snowballs:
			Snow.scoop(self)
			return
		brake()
		return
	# Consume a buffered press on the first actionable tick.
	if buffer != "":
		var m := buffer
		buffer = ""
		buffer_ttl = 0
		start_move(_opening(m, inp))
		return
	if p_punch and p_kick:
		start_move("throw")
		return
	if p_punch and rasengan > 0:
		_thrust()
		return
	if p_punch and weapon != "":
		Weapons.wind_up(self)
		return
	if p_punch:
		start_move(_opening("punch", inp))
		return
	if p_kick:
		start_move(_opening("kick", inp))
		return
	if p_jump:
		state = "squat"
		t = 0
		halt()
		return
	if tapped != 0:
		if tapped == tap_dir and tap_ttl > 0:
			_dash(tapped, sim)
			return
		tap_dir = tapped
		tap_ttl = DASH_TAP
	if grip >= 1.0:
		vx = _dir(inp) * WALK * speed()
	else:
		var want := _dir(inp) * WALK * speed()
		skid = vx != 0.0 and want * vx <= 0.0
		vx = move_toward(vx, want, WALK * grip)

func _dash(dir: int, sim) -> void:
	state = "dash"
	t = 0
	dash_dir = dir
	tap_ttl = 0
	blocking = false
	sim.emit({"type": "dash", "i": sim.idx_of(self), "dir": dir})

func _tick_dash(p_jump: bool, p_punch: bool, p_kick: bool) -> void:
	t += 1
	var forward := dash_dir == face
	vx = dash_dir * speed() * (DASH_SPEED if forward else BACKDASH_SPEED) * (1.0 if t < DASH_TICKS - 4 else 0.5)
	if forward and (p_punch or p_kick):
		if p_punch and not p_kick and rasengan > 0:
			_thrust()
		else:
			start_move("throw" if p_punch and p_kick else ("rush" if p_punch else "slide"))
		vx = dash_dir * 7.0
	elif p_jump:
		state = "squat"
		t = 0
		halt()
	elif t >= DASH_TICKS:
		state = "normal"
		t = 0
		halt()

func _launched_physics(_inp: Dictionary, sim, p_jump: bool) -> void:
	t += 1
	if t == 1:
		recover_asked = false
	if p_jump and t <= RECOVER_TO and not air_combo:
		recover_asked = true
	if recover_asked and t >= RECOVER_AT and y > 0.0 and not knocked_away and not no_recover and hp > 0:
		_recover(sim)
		return
	vx *= 0.95
	_pull()
	y += vy
	if y <= 0.0:
		y = 0.0
		if not bounced:
			# First landing: bounce back up.
			vy = 5.0
			vx *= 0.5
			bounced = true
			sim.emit({"type": "land", "i": sim.idx_of(self), "hard": true})
		else:
			# Second landing: knocked down.
			vy = 0.0
			state = "down"
			t = 0
			no_recover = false
			halt()

## Flip out of a launch: back in the air and free, but with no air attack.
func _recover(sim) -> void:
	state = "air"
	t = 0
	move = ""
	vx *= 0.3
	vy = maxf(vy, 5.0)
	grace = RECOVER_GRACE
	juggle = 0
	bounced = false
	recover_asked = false
	air_used = true
	air_jumps = 0
	Air.end(self)
	sim.emit({"type": "recover", "i": sim.idx_of(self), "x": x, "y": y})

## Called by the sim on the attacker when its hit is parried.
func get_parried(dir: int, sim) -> void:
	state = "hitstun"
	stun = PARRY_STUN
	t = 0
	vx = -dir * 3.0
	move = ""
	hit_done = false
	blocking = false
	chain_next = ""
	buffer = ""
	buffer_ttl = 0
	sim.freeze = maxi(sim.freeze, 8)

## Called by the sim after an unblocked hit, so no string can go on forever.
func count_hit(dir: int, sim) -> void:
	chain_hits += 1
	if chain_hits < MAX_STRING or hp <= 0 or air_combo:
		return
	state = "launched"
	t = 0
	stun = 0
	vx = dir * 8.0
	vy = 7.0
	y = maxf(y, 1.0)
	bounced = true
	knocked_away = true
	sim.emit({"type": "knockaway", "i": sim.idx_of(self)})

## Called by the sim when an unblocked hit lands on this fighter.
func take_hit(att, mv: Dictionary, dmg: int, sim) -> void:
	var dir := 1 if att.x <= x else -1
	hp = maxi(0, hp - dmg)
	state = "hitstun"
	chasing = false
	stun = int(mv.stun)
	if stun > 0:
		stun = maxi(mini(stun, MIN_STUN), stun - STUN_DECAY * maxi(0, chain_hits - 2))
	t = 0
	vx = dir * float(mv.kb)
	face = -dir
	move = ""
	hit_done = false
	blocking = false
	chain_next = ""
	buffer = ""
	buffer_ttl = 0
	sim.freeze = maxi(sim.freeze, int(mv.stop))
