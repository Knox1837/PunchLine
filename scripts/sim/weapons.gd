extends RefCounted
## Weapons: dropped and picked up like the other items, then held until used or
## knocked loose. The first is the kunai: the holder's next standing punch throws it.

const Items := preload("res://scripts/sim/items.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Air := preload("res://scripts/sim/air.gd")

const RELEASE := 7       # ticks of wind-up before the blade leaves the hand
const TICKS := 22        # the whole throw, start to free again
const HAND := Vector2(40.0, 84.0)   # where it is let go, from the thrower's feet
const SPEED := 16.0      # it flies flat at chest height, so it can be jumped
const REACH := 18.0
const DMG := 10
const CHIP := 2          # damage that gets through a block
const HIT := {"stun": 18, "kb": 6.0, "stop": 6}
const BLOCK_PUSH := 4.0
const LOOSE := ["launched", "down"]   # being sent flying knocks a weapon out of the hand
const POP := 5.0         # upward speed of a weapon knocked loose

# The Ninja's pouch throws a volley instead: a kunai flying level with four
# shuriken spiralling round it. The whole of it is one hit.
const VOLLEY_SPEED := 14.0
const VOLLEY_HEIGHT := 62.0    # middle of the wave, from the thrower's feet
const VOLLEY_LENGTH := 220.0   # distance flown in one full turn of the spiral
const VOLLEY_SPREAD := 90.0    # distance over which the spiral opens out from the hand
const VOLLEY_HIT := {"stun": 22, "kb": 6.0, "stop": 9}
# [how far behind the kunai, how far out from its line, where round the spiral]
const VOLLEY := [[0.0, 0.0, 0.0], [14.0, 46.0, 0.0], [30.0, 46.0, PI * 0.5], [46.0, 46.0, PI], [62.0, 46.0, PI * 1.5]]

## Starts the throw. The fighter is committed until it ends or is hit.
static func wind_up(f) -> void:
	f.start_move("kunai_throw")
	f.state = "power"
	f.blocking = false

## Lets go of the blade. Called by powers.gd on tick RELEASE of the throw.
static func release(f, sim) -> void:
	var i: int = sim.idx_of(f)
	var b := {"kind": "kunai", "x": f.x + f.face * HAND.x, "y": f.y + HAND.y, "vx": f.face * SPEED, "owner": i, "dmg": DMG, "chip": CHIP, "src": f.move, "use": f.use_id}
	if f.weapon != "":
		b.kind = f.weapon
		f.weapon = ""
	elif f.pouch > 0:
		# From the pouch: the volley, replaced after a while (see the kit).
		b.kind = "volley"
		b.vx = f.face * VOLLEY_SPEED
		b.base = f.y + VOLLEY_HEIGHT
		b.y = b.base
		b.age = 0
		b.dmg = int(f.kit.pouch_dmg)
		b.chip = int(f.kit.pouch_chip)
		f.pouch -= 1
		f.refills.append(int(f.kit.refill))
	else:
		return
	sim.thrown.append(b)
	sim.emit({"type": "weapon_throw", "i": i})

## Call once per tick: held weapons are knocked loose, thrown ones fly and hit.
static func step(sim) -> void:
	for f in sim.fighters:
		if f.weapon != "" and f.state in LOOSE:
			_drop(sim, f)
	for b in sim.thrown.duplicate():
		b.x += b.vx
		if b.kind == "volley":
			b.age += 1
		var foe = sim.fighters[1 - b.owner]
		var struck := false
		var flying := false   # some part of it is still over the stage
		for at in blades(b):
			# Everything a blade passed this tick counts, so it cannot skip through a body.
			var ahead: float = (foe.x - (at.x - b.vx)) * signf(b.vx)
			if ahead > -REACH and ahead < absf(b.vx) + REACH and at.y >= foe.y and at.y <= foe.body_top() and not foe.invulnerable() and not foe.slips():
				b.y = at.y
				struck = true
				break
			flying = flying or (at.x >= sim.LEFT and at.x <= sim.WIDTH)
		if struck:
			sim.thrown.erase(b)
			_hit(sim, b, foe)
		elif not flying:
			sim.thrown.erase(b)

## Where each blade of a throw is: x on the stage, y above the floor. `exact`
## skips the rounding, for drawing.
static func blades(b: Dictionary, exact := false) -> Array:
	if b.kind != "volley":
		return [Vector2(b.x, b.y)]
	var out: Array = []
	var dir: float = signf(b.vx)
	for v in VOLLEY:
		var gone: float = b.age * VOLLEY_SPEED - v[0]
		if gone < 0.0:
			continue
		var wide: float = v[1] * minf(1.0, gone / VOLLEY_SPREAD)
		var off: float = wide * sin(spin(b, v))
		# Rounded, so both ends of an online match agree on every hit.
		out.append(Vector2(b.x - dir * v[0], b.base + (off if exact else roundf(off))))
	return out

## How far round the spiral one blade of a volley is.
static func spin(b: Dictionary, v: Array) -> float:
	return b.age * VOLLEY_SPEED * TAU / VOLLEY_LENGTH + v[2]

## The weapon falls where its holder was struck, for either fighter to take.
static func _drop(sim, f) -> void:
	sim.items.append({"kind": f.weapon, "x": f.x, "y": f.y + HAND.y, "vy": POP, "ttl": Items.TTL})
	f.weapon = ""
	sim.emit({"type": "weapon_drop", "i": sim.idx_of(f), "x": f.x, "y": f.y + HAND.y})

## What a thrown blade does to whoever it reaches: chip through a
## guard, otherwise a hit. No Ki for either side: a free throw from range must
## not fill the meter.
static func strike(sim, b: Dictionary, foe, dir: int, blocked: bool, hit: Dictionary) -> void:
	if blocked:
		foe.hp = maxi(0, foe.hp - int(b.get("chip", CHIP)))
		foe.vx = dir * BLOCK_PUSH
		return
	var reeling: bool = foe.state in ["hitstun", "launched"]
	# The blade stands in for an attacker: take_hit only reads its x.
	var juggled: bool = (foe.state == "launched" or foe.air_combo) and foe.juggle < 3   # not a throw
	if juggled:
		Air.begin(foe)
	foe.take_hit(b, hit, int(b.get("dmg", DMG)), sim)
	foe.vx = dir * float(hit.kb)
	foe.face = -dir
	if juggled:
		Air.keep_up(foe, false)
		foe.air_n += 1
		Air.register(sim, foe, b.get("src", "kunai_throw"), b.get("use", -1))
	foe.count_hit(dir, sim)
	var owner = sim.fighters[b.owner]
	if not owner.kit.ki:
		owner.combo = owner.combo + 1 if reeling else 1

static func _hit(sim, b: Dictionary, foe) -> void:
	var dir: int = 1 if b.vx > 0.0 else -1
	var blocked: bool = foe.blocking and foe.face == -dir
	strike(sim, b, foe, dir, blocked, VOLLEY_HIT if b.kind == "volley" else HIT)
	var owner = sim.fighters[b.owner]
	if not owner.kit.ki:
		Ninja.mark(owner)
		if not blocked and owner.rasengan > 0 and foe.hp > 0 and not foe.invulnerable() and owner.state not in Ninja.GONE + ["hitstun"]:
			# "y" is where on the body it struck.
			sim.cine = {"t": 0, "owner": b.owner, "kind": "kunai", "len": Ninja.MARK_CUT, "y": b.y - foe.y}
			sim.freeze = 0   # the cutscene is the pause, and poses must move in it
	sim.emit({"type": "weapon_hit", "i": 1 - b.owner, "x": foe.x, "y": b.y, "dir": dir, "blocked": blocked, "kind": b.kind})
