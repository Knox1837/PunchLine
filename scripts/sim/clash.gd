extends RefCounted
## Two Kamehamehas at once: the beams collide, a short cutscene shows the
## struggle, then the richer fighter's beam wins. Rules only; timings in ticks.

const MEET := 16       # the beams have reached each other
const CUT_IN := 36     # close-ups start
const CUT_OUT := 116   # close-ups end
const PUSH := 140      # the struggle breaks
const END := 164       # the beam reaches the loser
const ROOM := 460.0    # least distance between the fighters
const SPREAD := 10     # ticks taken to slide close fighters apart
const SPEED := 25.0    # beam travel per tick, as in powers.gd
const HANDS := 52.0
const DRAW := -1

static func check(sim) -> void:
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	var moves := [a.move, b.move]
	if not "kame_fire" in moves:
		return
	for f in sim.fighters:
		if not f.move in ["kame_fire", "kame_charge"] or f.hit_done:
			return
	if a.face == b.face or (b.x - a.x) * a.face <= 0.0:
		return
	var head_start := []
	# Whoever was still charging answers at once.
	for f in sim.fighters:
		if f.move == "kame_charge":
			f.move = "kame_fire"
			f.t = 0
		head_start.append(f.t * SPEED)
	# A beam already past the middle is pushed back to it.
	var half := maxf(0.0, (absf(b.x - a.x) - HANDS * 2.0) * 0.5)
	var lead := 0.0
	for i in 2:
		var past := clampf(head_start[i] - half, 0.0, maxf(0.0, half - 30.0))
		lead += past * sim.fighters[i].face
	sim.clash = {"t": 0, "winner": _winner(a, b), "head_start": head_start, "lead": lead,
		"from": [a.x, b.x], "to": _spread(sim)}
	sim.projectiles = []
	sim.emit({"type": "clash_start"})

## Both have already paid for the beam, so this compares what is left.
static func _winner(a, b) -> int:
	if not is_equal_approx(a.ki, b.ki):
		return 0 if a.ki > b.ki else 1
	if not is_equal_approx(a.charge, b.charge):
		return 0 if a.charge > b.charge else 1
	return DRAW

static func tick(sim) -> void:
	var c: Dictionary = sim.clash
	c.t += 1
	for i in 2:
		var f = sim.fighters[i]
		f.t = mini(f.t + 1, 30)
		f.x = lerpf(c.from[i], c.to[i], minf(1.0, float(c.t) / SPREAD))
	if c.t == MEET:
		sim.emit({"type": "clash_meet"})
	elif c.t >= END:
		_finish(sim)

## Where each fighter should stand so the beams have room to meet.
static func _spread(sim) -> Array:
	var a = sim.fighters[0]
	var b = sim.fighters[1]
	if absf(b.x - a.x) >= ROOM:
		return [a.x, b.x]
	var edge: float = sim.MARGIN + ROOM * 0.5
	var low: float = sim.LEFT + edge
	var mid := clampf((a.x + b.x) * 0.5, low, sim.WIDTH - edge)
	return [mid - a.face * ROOM * 0.5, mid - b.face * ROOM * 0.5]

static func _finish(sim) -> void:
	var c: Dictionary = sim.clash
	var x := point(sim)
	sim.clash = {}
	sim.emit({"type": "clash_end"})
	if c.winner == DRAW:
		for f in sim.fighters:
			f.shove(-f.face)
	else:
		var f = sim.fighters[c.winner]
		var foe = sim.fighters[1 - c.winner]
		sim.power_hit(f, foe, roundi(12.0 + 16.0 * f.charge), Vector2(7, 9), 0.0)
		# The winning beam lingers for a moment, then fades.
		f.hit_done = true
		f.t = 50
		x = foe.x
	sim.boom = {"x": x, "ttl": 20}

## True while the close-ups are on screen.
static func in_cutscene(sim) -> bool:
	return not sim.clash.is_empty() and sim.clash.t >= CUT_IN and sim.clash.t < CUT_OUT

## Stage x where the beams press against each other.
static func point(sim) -> float:
	var c: Dictionary = sim.clash
	var a: float = _hand(sim.fighters[0])
	var b: float = _hand(sim.fighters[1])
	var mid: float = (a + b) * 0.5 + c.lead * (1.0 - smoothstep(0.0, float(MEET), float(c.t)))
	var sway: float = sin((c.t - MEET) * 0.11) * 45.0 if c.t > MEET else 0.0
	if c.winner == DRAW or c.t <= PUSH:
		return mid + sway
	var k := clampf(float(c.t - PUSH) / (END - PUSH), 0.0, 1.0)
	return lerpf(mid + sway, b if c.winner == 0 else a, k * k)

## How far fighter i's beam reaches from its hands: never past the other beam.
static func reach(sim, i: int) -> float:
	var f = sim.fighters[i]
	var gap: float = maxf(0.0, (point(sim) - _hand(f)) * f.face)
	return minf(gap, sim.clash.head_start[i] + sim.clash.t * SPEED)

static func _hand(f) -> float:
	return f.x + f.face * HANDS
