extends RefCounted
## Stage hazard: a lava geyser. It warns at a fixed spot, then erupts and burns
## and launches any fighter standing there. The quiet between geysers shrinks as
## the match goes on. Spots and timing follow a fixed schedule (no randomness), so
## both players can learn it and a match replays exactly.

const SPOTS := [450.0, 250.0, 650.0, 350.0, 550.0]  # geyser x positions, in turn
const WARN := 90      # ticks the ground glows before the eruption
const ACTIVE := 24    # ticks the eruption lasts
const REACH := 55.0   # half-width of the column
const DMG := 12
const LAUNCH := Vector2(4.0, 11.0)
const HIT := {"stun": 16, "kb": 0.0, "stop": 6}

static func erupting(hz: Dictionary) -> bool:
	return not hz.is_empty() and hz.t >= WARN

static func step(sim) -> void:
	if sim.hazard.is_empty():
		_schedule(sim)
		return
	var hz: Dictionary = sim.hazard
	hz.t += 1
	if hz.t == WARN:
		sim.emit({"type": "hazard_erupt", "x": hz.x})
	if hz.t >= WARN + ACTIVE:
		sim.hazard = {}
		return
	if not erupting(hz):
		return
	for i in 2:
		var f = sim.fighters[i]
		if hz.burned[i] or f.invulnerable() or absf(f.x - hz.x) > REACH:
			continue
		hz.burned[i] = true
		_burn(sim, f, hz)

## Quiet ticks before the next warning: fewer after each geyser, down to the stage's floor.
static func quiet(sim) -> int:
	var st: Dictionary = sim.stage
	return maxi(st.hazard_min, st.hazard_interval - st.hazard_step * sim.hazard_count)

## Starts the next warning once the quiet has passed.
static func _schedule(sim) -> void:
	if sim.stage.hazard_interval <= 0:
		return
	sim.hazard_timer += 1
	if sim.hazard_timer < quiet(sim):
		return
	sim.hazard_timer = 0
	var x: float = SPOTS[sim.hazard_count % SPOTS.size()]
	sim.hazard_count += 1
	sim.hazard = {"x": x, "t": 0, "burned": [false, false]}
	sim.emit({"type": "hazard_warn", "x": x})

## Blocking does not help: the lava comes from below. The fighter is thrown up
## and away from the middle of the column.
static func _burn(sim, f, hz: Dictionary) -> void:
	var dir: int = 1 if f.x > hz.x else (-1 if f.x < hz.x else -f.face)
	# The geyser stands in for the attacker; take_hit only reads its x.
	f.take_hit(hz, HIT, DMG, sim)
	f.state = "launched"
	f.vx = dir * LAUNCH.x
	f.vy = LAUNCH.y
	f.y = maxf(f.y, 1.0)
	f.juggle = 0
	f.bounced = false
	sim.emit({"type": "hazard_hit", "i": sim.idx_of(f), "x": f.x, "y": f.y})
