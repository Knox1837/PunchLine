extends "res://scripts/sim/fighter_state.gd"
## One fighter's state machine. Rules only: no drawing, no input polling.
## x is horizontal position; y is height above the floor (0 = standing on it), vy > 0 is up.

const Moves := preload("res://scripts/sim/moves.gd")

const Powers := preload("res://scripts/sim/powers.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Air := preload("res://scripts/sim/air.gd")
const Registry := preload("res://scripts/fighters/registry.gd")
const Movement := preload("res://scripts/sim/movement.gd")
const Damage := preload("res://scripts/sim/damage.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")

func _init(x0: float, face0: int, title0: String, kit0: String = Roster.DEFAULT) -> void:
	x = x0
	face = face0
	title = title0
	kit_id = kit0
	kit = Roster.get_kit(kit0)
	rules = Registry.rules_for(kit0)
	max_hp = int(kit.hp)
	hp = max_hp
	ki = float(kit.get("start_ki", 25.0)) if kit.ki else 0.0
	pouch = int(kit.pouch)

## True on the tick a key goes from up to down.
func pressed(inp: Dictionary, key: String) -> bool:
	return bool(inp.get(key, false)) and not bool(held.get(key, false))

func speed() -> float:
	var s: float = OVERDRIVE_SPEED if overdrive > 0 else 1.0
	return s * rules.on_speed(self)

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
	Volt.wear_off(self)
	rules.on_tick(self)
	if rasengan > 0:
		# Being hit scatters it.
		rasengan = 0 if state in ["hitstun", "launched", "down", "getup"] else rasengan - 1

	var taken: int = rules.on_ki_first(self, inp, foe, sim) if p_ki else rules.NOT_MINE
	if taken == rules.TAKEN_AND_DONE or taken == rules.TAKEN and flare > 0:
		held = inp.duplicate()
	if taken == rules.TAKEN_AND_DONE:
		return
	if taken == rules.NOT_MINE and p_ki and state in ["normal", "squat", "air"]:
		if rules.on_ki(self, inp, foe, sim):
			held = inp.duplicate()
			return
	elif taken == rules.NOT_MINE and p_ki and can_burst():
		rules.on_burst(self, foe, sim)

	# A Rasengan can be driven in straight out of a teleport, without waiting to arrive.
	if p_punch and rasengan > 0 and state == "power" and move == "warp":
		_thrust()

	# A repeated move opens a way out of an air combo; jumping at any other time
	# gives up the next one.
	if p_jump and air_combo:
		if stale_ttl == 0:
			stale_lock = true
		elif not stale_shut and state in ["launched", "hitstun"] and not knocked_away and hp > 0:
			Movement.recover(self, sim)
			held = inp.duplicate()
			return
	stale_ttl = maxi(0, stale_ttl - 1)

	if p_jump and rules.on_chase(self, foe, sim):
		held = inp.duplicate()
		return

	match state:
		"normal":
			Movement.tick_normal(self, inp, foe, sim, p_jump, p_punch, p_kick, p_ki)
		"dash":
			Movement.tick_dash(self, p_jump, p_punch, p_kick)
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
				rules.on_flare(self, foe)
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
					vy = -RICO_DIVE if rico_air else 0.0
				y = maxf(0.0, y + vy)
				if y <= 0.0:
					# The Heel Drop and Ricochet are also punished for being blocked.
					var whiffed: bool = not connected and not (guarded and move == "guillotine")
					var stuck: bool = move in ["heel_drop", "ricochet", "guillotine"] and (whiffed or (move == "heel_drop" and foe.state == "blockstun"))
					land_ticks = {"guillotine": GUILLOTINE_LAND, "ricochet": RICO_LAND}.get(move, LEAP_LAND)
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
			Movement.launched(self, inp, sim, p_jump)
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
			rules.on_power(self, inp, foe, sim, p_kick)

	var rushing: bool = state == "attack" and Moves.is_air(move) and Moves.MOVES[move].has("advance") and t <= int(Moves.MOVES[move].startup)
	# The Kicker's dives fly their own line.
	var diving: bool = Moves.MOVES.get(move, {}).get("linger", false)
	if chasing and not rushing and not diving and (state == "air" or Moves.is_air(move)):
		vx = clampf((foe.x - face * 55.0 - x) * 0.2, -9.0, 9.0)
	x = clampf(x + vx, LEFT + MARGIN, WIDTH - MARGIN)
	if state == "normal" and vx != 0.0 and not skid:
		walk += 0.25
	held = inp.duplicate()

func flying() -> bool:
	if state != "attack" or connected or guarded or move != "ricochet":
		return false
	var mv: Dictionary = Moves.MOVES.ricochet
	return t < int(mv.startup) + int(mv.hold)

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
	return state in ["hitstun", "launched"] and not knocked_away and rules.can_pay_burst(self) and hp > 0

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

## Knocked away without damage, dropping whatever it was doing.
func shove(dir: int) -> void:
	Damage.shove(self, dir)

func _dir(inp: Dictionary) -> float:
	return (1.0 if inp.get("right", false) else 0.0) - (1.0 if inp.get("left", false) else 0.0)

func _chainable(button: String) -> bool:
	return move != "" and Moves.MOVES.has(move) and Moves.MOVES[move].next.has(button)

## Called by the sim on the attacker when its hit is parried.
func get_parried(dir: int, sim) -> void:
	Damage.get_parried(self, dir, sim)

## Called by the sim after an unblocked hit, so no string can go on forever.
func count_hit(dir: int, sim) -> void:
	Damage.count_hit(self, dir, sim)

## Called by the sim when an unblocked hit lands on this fighter.
func take_hit(att, mv: Dictionary, dmg: int, sim) -> void:
	Damage.take_hit(self, att, mv, dmg, sim)
