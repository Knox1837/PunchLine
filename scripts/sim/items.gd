extends RefCounted
## Item drops: a pickup falls onto the stage on a fixed schedule and either
## fighter can grab it by touching it. No randomness, so a match replays exactly.
## Some are used up on the spot; a weapon is kept in the hand (see weapons.gd).

const SPOTS := [450.0, 300.0, 600.0, 375.0, 525.0]  # drop x positions, in turn
const KINDS := ["kunai", "senzu", "kunai", "orb"]  # in turn: a weapon, then something to use up
const WEAPONS := ["kunai"]
const FLOORED := ["launched", "down", "getup"]     # a fighter in these states cannot pick anything up
const TTL := 600          # ticks an item stays before it vanishes
const DROP_HEIGHT := 300.0
const REACH_X := 32.0
const REACH_Y := 70.0
const SENZU_HP := 25
const ORB_KI := 40.0

static func step(sim) -> void:
	_spawn(sim)
	for it in sim.items:
		it.ttl -= 1
		if it.y > 0.0 or it.vy > 0.0:
			it.vy -= sim.stage.gravity
			it.y = maxf(0.0, it.y + it.vy)
			if it.y <= 0.0:
				it.vy = 0.0
	for it in sim.items.duplicate():
		var taker = _taker(sim, it)
		if taker != null:
			_apply(sim, taker, it)
			sim.items.erase(it)
		elif it.ttl <= 0:
			sim.items.erase(it)

## Starts the next drop once the stage's interval has passed with no item out.
static func _spawn(sim) -> void:
	var gap: int = sim.stage.item_interval
	if gap <= 0 or not sim.items.is_empty():
		return
	sim.item_timer += 1
	if sim.item_timer < gap:
		return
	sim.item_timer = 0
	var n: int = sim.item_count
	sim.item_count += 1
	sim.items.append({"kind": KINDS[n % KINDS.size()], "x": SPOTS[n % SPOTS.size()],
		"y": DROP_HEIGHT, "vy": 0.0, "ttl": TTL})
	sim.emit({"type": "item_spawn", "kind": sim.items[-1].kind})

## The fighter touching the item. If both are, the one closer to it wins.
## Nobody carries two weapons, so an armed fighter leaves a second one lying,
## and so does a Ninja whose pouch is full.
static func _taker(sim, it: Dictionary):
	var best = null
	var best_dx := REACH_X
	for f in sim.fighters:
		var dx: float = absf(f.x - it.x)
		if f.state in FLOORED or (it.kind in WEAPONS and not f.wants_weapon()):
			continue
		if f.hp > 0 and dx <= best_dx and absf(f.y - it.y) <= REACH_Y:
			best = f
			best_dx = dx
	return best

static func _apply(sim, f, it: Dictionary) -> void:
	if it.kind in WEAPONS and int(f.kit.pouch) > 0:
		# A kunai goes into the pouch, which is full again at once.
		f.pouch = int(f.kit.pouch)
		f.refills.clear()
	elif it.kind in WEAPONS:
		f.weapon = it.kind
	elif it.kind == "senzu":
		f.hp = mini(f.max_hp, f.hp + SENZU_HP)
	elif f.kit.ki:
		f.ki = minf(100.0, f.ki + ORB_KI)
	else:
		# The orb fills whichever gauge the fighter has.
		f.shadow = minf(100.0, f.shadow + ORB_KI)
	sim.emit({"type": "item_pickup", "i": sim.idx_of(f), "kind": it.kind, "x": it.x})
