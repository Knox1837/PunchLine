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
		# From the pouch: a lighter blade, replaced after a while (see roster.gd).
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
		var from: float = b.x
		b.x += b.vx
		var foe = sim.fighters[1 - b.owner]
		# Everything the blade passed this tick counts, so it cannot skip through a body.
		var ahead: float = (foe.x - from) * signf(b.vx)
		if ahead > -REACH and ahead < SPEED + REACH and b.y >= foe.y and b.y <= foe.body_top() and not foe.invulnerable() and not foe.slips():
			sim.thrown.erase(b)
			_hit(sim, b, foe)
		elif b.x < sim.LEFT or b.x > sim.WIDTH:
			sim.thrown.erase(b)

## The weapon falls where its holder was struck, for either fighter to take.
static func _drop(sim, f) -> void:
	sim.items.append({"kind": f.weapon, "x": f.x, "y": f.y + HAND.y, "vy": POP, "ttl": Items.TTL})
	f.weapon = ""
	sim.emit({"type": "weapon_drop", "i": sim.idx_of(f), "x": f.x, "y": f.y + HAND.y})

## No Ki for either side: a free throw from range must not fill the meter.
static func _hit(sim, b: Dictionary, foe) -> void:
	var dir: int = 1 if b.vx > 0.0 else -1
	var blocked: bool = foe.blocking and foe.face == -dir
	var reeling: bool = foe.state in ["hitstun", "launched"]
	if blocked:
		foe.hp = maxi(0, foe.hp - int(b.get("chip", CHIP)))
		foe.vx = dir * BLOCK_PUSH
	else:
		# The blade stands in for an attacker: take_hit only reads its x.
		var juggled: bool = (foe.state == "launched" or foe.air_combo) and foe.juggle < 3   # not a throw
		if juggled:
			Air.begin(foe)
		foe.take_hit(b, HIT, int(b.get("dmg", DMG)), sim)
		foe.vx = dir * float(HIT.kb)
		foe.face = -dir
		if juggled:
			Air.keep_up(foe, false)
			foe.air_n += 1
			Air.register(sim, foe, b.get("src", "kunai_throw"), b.get("use", -1))
		foe.count_hit(dir, sim)
	var owner = sim.fighters[b.owner]
	if not owner.kit.ki:
		Ninja.mark(owner, dir)
		# A strike after the teleport carries this string on.
		if not blocked:
			owner.combo = owner.combo + 1 if reeling else 1
			if owner.rasengan > 0 and foe.hp > 0 and not foe.invulnerable() and owner.state not in Ninja.GONE + ["hitstun"]:
				# "y" is where on the body it struck.
				sim.cine = {"t": 0, "owner": b.owner, "kind": "kunai", "len": Ninja.MARK_CUT, "y": b.y - foe.y}
				sim.freeze = 0   # the cutscene is the pause, and poses must move in it
	sim.emit({"type": "weapon_hit", "i": 1 - b.owner, "x": foe.x, "y": b.y, "dir": dir, "blocked": blocked})
