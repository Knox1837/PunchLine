extends "res://scripts/fighters/rules.gd"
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

const CYCLONE_COST := 30.0    # Ki in the air
const CYCLONE_HITS := [5, 11, 17]
const CYCLONE_DMG := [4, 4, 6]  # the last one launches
const CYCLONE_REACH := 80.0
const CYCLONE_TICKS := 24

const CAGE_COST := 40.0        # block + punch
const CAGE_COOLDOWN := 480     # 8 s, so it cannot chain into itself
const CAGE_AT := 14            # the tick the pillars close
const CAGE_TICKS := 24
const CAGE_RANGE := 420.0
const CAGE_WIDE := 55.0
const CAGE_DMG := 6
const CAGE_STUN := 60

const SPEAR_COST := 30.0       # a held Spark Shot; 15 of it is already paid
const SPEAR_HOLD := 10         # ticks held before a tap becomes a charge
const SPEAR_MIN := 8
const SPEAR_FULL := 45
const SPEAR_DMG := 10
const SPEAR_EXTRA := 8         # added at full charge
const SPEAR_SPEED := 22.0
const SPEAR_TICKS := 14

const DRAGON_COST := 60.0      # block + away + Ki
const DRAGON_AT := 20
const DRAGON_TICKS := 42
const DRAGON_DMG := 22
const DRAGON_SPEED := 14.0
const DRAGON_TOP := 100.0      # jump higher than this to clear it

const STEP_COST := 20.0
const STEP_AT := 6          # the tick Volt moves; it can be hit out before then
const STEP_TICKS := 14
const STEP_GAP := 55.0      # how far from the foe it arrives

static func is_volt(f) -> bool:
	return f.kit.get("static", false)

## What Volt leaves on a fighter wears off, whoever that fighter is.
static func wear_off(f) -> void:
	f.mark = maxi(0, f.mark - 1)
	f.idle_ticks += 1
	f.cage_cd = maxi(0, f.cage_cd - 1)
	# The cage holds only while its victim is still stunned.
	f.caged = maxi(0, f.caged - 1) if f.state == "hitstun" else 0

static func update(f) -> void:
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
	if f.state == "air":
		# Once per jump, and not after a whiffed air move.
		if not f.air_used and not f.cyclone_used and f.ki >= f.cost(CYCLONE_COST):
			f.ki -= f.cost(CYCLONE_COST)
			f.air_used = true
			f.cyclone_used = true
			f.vy = maxf(f.vy, 4.0)
			_begin(f, "volt_cyclone")
		return
	if f.y > 0.0 or f.state != "normal":
		return
	var toward: bool = inp.get("right" if f.face == 1 else "left", false)
	var away: bool = inp.get("left" if f.face == 1 else "right", false)
	if inp.get("block", false) and away and f.ki >= f.cost(DRAGON_COST):
		f.ki -= f.cost(DRAGON_COST)
		_begin(f, "thunder_dragon")
	elif away and f.ki >= DROP_COST:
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

static func tick(f, foe, sim, holding := false) -> void:
	if f.move == "spark" and f.t == SPARK_RELEASE and holding and f.ki >= f.cost(SPEAR_COST) - f.cost(SPARK_COST):
		# Wait in the wind-up until this is clearly a tap or a hold.
		f.ki_hold += 1
		if f.ki_hold >= SPEAR_HOLD:
			f.ki -= f.cost(SPEAR_COST) - f.cost(SPARK_COST)
			_begin(f, "spear_charge")
			f.charge = 0.0
		else:
			f.t = SPARK_RELEASE - 1
		return
	if f.move == "spear_charge":
		f.charge = minf(1.0, float(f.t) / SPEAR_FULL)
		if f.t >= SPEAR_FULL or (not holding and f.t >= SPEAR_MIN):
			_throw_spear(f, sim)
	elif f.move == "spear_throw":
		if f.t >= SPEAR_TICKS:
			_end(f)
	elif f.move == "volt_cyclone":
		var n: int = CYCLONE_HITS.find(f.t)
		if n >= 0:
			_cyclone_hit(f, foe, sim, n)
		if f.t >= CYCLONE_TICKS:
			_end(f)
	elif f.move == "electric_cage":
		if f.t == CAGE_AT:
			_cage(f, foe, sim)
		if f.t >= CAGE_TICKS:
			_end(f)
	elif f.move == "thunder_dragon":
		if f.t == DRAGON_AT:
			sim.projectiles.append({
				"x": f.x + f.face * 40.0, "y": f.y + 60.0, "vx": f.face * DRAGON_SPEED,
				"owner": sim.idx_of(f), "dmg": DRAGON_DMG, "dragon": true, "src": f.move, "use": f.use_id, "x0": f.x + f.face * 40.0,
			})
		if f.t >= DRAGON_TICKS:
			_end(f)
	elif f.move == "flash_step":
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
				"owner": sim.idx_of(f), "dmg": SPARK_DMG, "spark": true, "src": f.move, "use": f.use_id,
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

## Cross to the other side of the foe, ready to strike. False if the foe broke
## out, or the string cap knocked it away.
static func _zigzag(f, foe) -> bool:
	if foe.invulnerable() or not foe.state in ["hitstun", "launched"]:
		return false
	var side := 1.0 if f.x < foe.x else -1.0
	f.x = clampf(foe.x + side * 45.0, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	f.y = foe.y
	f.face = 1 if foe.x >= f.x else -1
	return true

static func _rush_hit(f, foe, sim, n: int) -> void:
	if _zigzag(f, foe):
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
	if _zigzag(f, foe):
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

static func _throw_spear(f, sim) -> void:
	var power: float = f.charge
	_begin(f, "spear_throw")
	sim.projectiles.append({
		"x": f.x + f.face * 40.0, "y": f.y + 70.0, "vx": f.face * SPEAR_SPEED,
		"owner": sim.idx_of(f), "dmg": SPEAR_DMG + roundi(SPEAR_EXTRA * power),
		"src": f.move, "use": f.use_id,
		"spark": true, "spear": true,   # it shares the Spark Shot's one-at-a-time limit
	})

## A spinning kick that reaches both ways.
static func _cyclone_hit(f, foe, sim, n: int) -> void:
	if foe.invulnerable() or absf(foe.x - f.x) > CYCLONE_REACH or absf(foe.y - f.y) > 110.0:
		return
	if foe.x != f.x:
		f.face = 1 if foe.x > f.x else -1
	var launch := Vector2(3.0, 9.0) if n == CYCLONE_HITS.size() - 1 else Vector2.ZERO
	sim.power_hit(f, foe, CYCLONE_DMG[n], launch, 0.25, 4, false)

static func can_cage(f) -> bool:
	return is_volt(f) and f.state == "normal" and f.y <= 0.0 and f.cage_cd == 0 and f.ki >= f.cost(CAGE_COST)

## Aimed where the foe stands now, so walking or jumping away beats it.
static func cage(f, foe) -> void:
	f.ki -= f.cost(CAGE_COST)
	f.cage_cd = CAGE_COOLDOWN
	f.strike_x = foe.x
	_begin(f, "electric_cage")

static func _cage(f, foe, sim) -> void:
	sim.emit({"type": "cage", "i": sim.idx_of(f), "x": f.strike_x})
	if absf(foe.x - f.strike_x) > CAGE_WIDE or absf(f.strike_x - f.x) > CAGE_RANGE or foe.y >= 90.0 or foe.invulnerable():
		return
	var guarded: bool = foe.blocking and foe.face == -f.face
	sim.power_hit(f, foe, CAGE_DMG, Vector2.ZERO, 0.25, 8, false)
	# A block stops the stun; the string cap still knocks a foe out of it.
	if not guarded and foe.state == "hitstun" and not foe.knocked_away:
		foe.stun = CAGE_STUN
		foe.caged = CAGE_STUN
		foe.vx = 0.0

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

# --- The sim's hooks ---

static func on_speed(f) -> float:
	return OVERLOAD_SPEED if overloaded(f) else 1.0

static func on_damage_bonus(f) -> int:
	return overload_bonus(f)

static func on_tick(f) -> void:
	update(f)

static func on_ki_first(f, _inp: Dictionary, foe, sim) -> int:
	if not can_rush(f, foe):
		return NOT_MINE
	rush(f, foe, sim)
	return TAKEN

static func on_ki(f, inp: Dictionary, _foe, sim) -> bool:
	press(f, inp, sim)
	return false

static func can_pay_burst(f) -> bool:
	return f.ki >= f.cost(BURST_COST) and f.sub_cd == 0

static func pay_burst(f) -> void:
	f.ki -= f.cost(BURST_COST)
	f.sub_cd = BURST_COOLDOWN

static func on_guard_attack(f, punch: bool, kick: bool, foe) -> bool:
	if kick and can_clap(f):
		clap(f)
		return true
	if punch and can_cage(f):
		cage(f, foe)
		return true
	return false

static func on_build_meter(att, _mv: Dictionary, _sim) -> void:
	landed(att)

static func on_hurt(_f) -> void:
	pass   # its meter is filled only by landing hits

static func on_hit_landed(_att, foe, mv: Dictionary) -> void:
	if String(mv.limb).begins_with("f"):
		foe.mark = MARK_TICKS
