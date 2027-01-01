extends "res://scripts/fighters/rules.gd"
## Cinder's rules: Heat (kept where Ki is), the flare dash and the fire powers.
## Heat makes it faster and hit harder; a full bar burns it until some is spent.

const FLARE_TICKS := 10
const FLARE_SPEED := 15.0
const FLARES := 2          # dashes in one flight
const FLARE_LIFT := 60.0   # a dash from the floor takes off to this height
const FLARE_GAP := 55.0    # a dash at the foe stops this far short

const HOT := 60.0          # from here each hit does 1 more
const BURN_EVERY := 45     # ticks between points of health lost to a full bar
const PILLAR_COST := 30.0
const COMET_COST := 25.0

static func is_cinder(f) -> bool:
	return f.kit.get("heat", false)

static func speed(f) -> float:
	return 1.18 + 0.17 * f.ki / 100.0

static func bonus(f) -> int:
	return 1 if is_cinder(f) and f.ki >= HOT else 0

static func update(f) -> void:
	if not is_cinder(f):
		return
	if f.y <= 0.0 and f.state != "air":
		f.flares = 0
	if f.state != "air":
		f.flare = 0
	if f.ki < 100.0:
		f.burn = 0
		return
	f.burn += 1
	if f.burn >= BURN_EVERY:
		f.burn = 0
		f.hp = maxi(mini(f.hp, 1), f.hp - 1)

## A fresh Ki press. Returns true if it was Cinder's to use.
static func press(f, inp: Dictionary, foe, sim) -> bool:
	var way: float = f._dir(inp)
	var toward: bool = way * f.face > 0.0
	var away: bool = way * f.face < 0.0
	# In the air it may also cut short an air attack that has landed.
	var striking: bool = f.state == "attack" and f.connected and f.y > 0.0 and f.Moves.is_air(f.move) and f.move != "comet"
	if f.state == "air" or striking:
		if inp.get("block", false):
			if f.ki >= f.cost(COMET_COST):
				f.ki -= f.cost(COMET_COST)
				f.face = 1 if foe.x >= f.x else -1
				f.start_move("comet")
				f.vy = -11.0
		elif f.flares < FLARES:
			_dash(f, way if way != 0.0 else (1.0 if foe.x >= f.x else -1.0), foe, sim)
		return true
	if not f.state in ["normal", "squat"]:
		return false
	f.face = 1 if foe.x >= f.x else -1
	if inp.get("block", false):
		# The pillar or nothing: never a cheaper move by accident.
		if f.ki >= f.cost(PILLAR_COST):
			f.ki -= f.cost(PILLAR_COST)
			f.start_move("fire_pillar")
	elif away:
		if f.ki >= 100.0:
			f.ki = 0.0
			f.start_move("supernova")
	elif toward:
		_dash(f, way, foe, sim)
	else:
		f.start_move("scarf_whip")
	return true

static func _dash(f, way: float, foe, sim) -> void:
	f.flares += 1
	f.flare = FLARE_TICKS
	f.flare_dir = signf(way)
	f.state = "air"
	f.move = ""
	f.t = 0
	f.y = maxf(f.y, FLARE_LIFT)
	f.vy = 0.0
	f.hang = 0
	f.air_used = false
	f.chasing = false
	f.blocking = false
	f.face = 1 if foe.x >= f.x else -1
	sim.emit({"type": "dash", "i": sim.idx_of(f), "dir": int(f.flare_dir)})

## One tick of a dash: level flight, stopping in front of a foe it was aimed at.
static func fly(f, foe) -> void:
	f.flare -= 1
	f.vy = 0.0
	var gap: float = (foe.x - f.x) * f.flare_dir
	var aimed: bool = gap > 0.0 and absf(foe.y - f.y) < 110.0
	f.vx = f.flare_dir * (clampf(gap - FLARE_GAP, 0.0, FLARE_SPEED) if aimed else FLARE_SPEED)

# --- The sim's hooks ---

## A dummy full of Heat would burn, and count as hits nobody made.
static func on_idle_drain(f) -> bool:
	f.ki = 0.0
	return true

static func on_speed(f) -> float:
	return speed(f)

static func on_damage_bonus(f) -> int:
	return bonus(f)

static func on_tick(f) -> void:
	update(f)

static func on_flare(f, foe) -> void:
	fly(f, foe)

static func on_ki_first(f, inp: Dictionary, foe, sim) -> int:
	if not press(f, inp, foe, sim):
		return NOT_MINE
	# A dash still flies this tick; anything else starts on the next.
	return TAKEN_AND_DONE if f.flare == 0 else TAKEN
