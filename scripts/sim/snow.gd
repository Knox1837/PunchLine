extends RefCounted
## Snowballs, on stages with snow: block + punch scoops one up and lobs it.
## They cost nothing, are slow to throw, and a block stops them cold.

const SCOOP := 16        # ticks bent over before the ball leaves the hand
const TICKS := 34        # the whole throw, start to free again
const HAND := Vector2(40.0, 98.0)   # where the ball is let go, from the thrower's feet
const SPEED := 10.0
const LOFT := 4.0        # upward speed at release; kept low so it cannot sail over a head
const GRAVITY := 0.35
const REACH := 18.0
const DMG := 4
const HIT := {"stun": 14, "kb": 7.0, "stop": 4}
const BLOCK_PUSH := 3.0

## Starts the throw. The fighter is committed until it ends or is hit.
static func scoop(f) -> void:
	f.start_move("snowball")
	f.state = "power"
	f.blocking = false

## Lets go of the ball. Called by powers.gd on tick SCOOP of the throw.
static func throw(f, sim) -> void:
	var i: int = sim.idx_of(f)
	sim.snowballs.append({"x": f.x + f.face * HAND.x, "y": f.y + HAND.y, "vx": f.face * SPEED, "vy": LOFT, "owner": i})
	sim.emit({"type": "snow_throw", "i": i})

## Call once per tick: balls fly, hit the other fighter or break on the ice.
static func step(sim) -> void:
	for b in sim.snowballs.duplicate():
		b.vy -= GRAVITY
		b.x += b.vx
		b.y += b.vy
		var foe = sim.fighters[1 - b.owner]
		if absf(b.x - foe.x) < REACH and b.y >= foe.y and b.y <= foe.body_top() and not foe.invulnerable() and not foe.slips():
			sim.snowballs.erase(b)
			_hit(sim, b, foe)
		elif b.y <= 0.0 or b.x < sim.LEFT or b.x > sim.WIDTH:
			sim.snowballs.erase(b)
			sim.emit({"type": "snow_splat", "x": b.x})

## No Ki for either side: a free throw from range must not fill the meter.
static func _hit(sim, b: Dictionary, foe) -> void:
	var dir: int = 1 if b.vx > 0.0 else -1
	var blocked: bool = foe.blocking and foe.face == -dir
	if blocked:
		foe.vx = dir * BLOCK_PUSH
	else:
		# The ball stands in for an attacker: take_hit only reads its x.
		foe.take_hit(b, HIT, DMG, sim)
		foe.vx = dir * float(HIT.kb)
		foe.face = -dir
		foe.count_hit(dir, sim)
	sim.emit({"type": "snow_hit", "i": 1 - b.owner, "x": b.x, "y": b.y, "blocked": blocked})
