extends RefCounted
## Ki powers. Rules only; all timings in ticks.

const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Ninja := preload("res://scripts/sim/ninja.gd")

const COST := {"blast": 15.0, "laser": 25.0, "kame": 30.0, "bomb": 100.0}

const BLAST_TICK := 8  # the blast leaves the hands
const HOLD_TICKS := 6  # Ki still held this long past then means Kamehameha

## Chooses the power for a fresh Ki press.
static func press(f, inp: Dictionary, sim) -> void:
	var grounded: bool = f.y <= 0.0 and f.state == "normal"
	var back: bool = inp.get("left" if f.face == 1 else "right", false)
	if grounded and inp.get("block", false):
		_begin(f, "powerup")
	elif grounded and back and f.ki >= COST.bomb:
		f.ki = 0.0
		_begin(f, "bomb_charge")
	elif (f.state != "normal" or inp.get("jump", false)) and f.ki >= f.cost(COST.laser):
		f.ki -= f.cost(COST.laser)
		_begin(f, "laser")
	elif grounded and f.ki >= f.cost(COST.blast):
		f.ki -= f.cost(COST.blast)
		_begin(f, "blast")

static func _begin(f, m: String) -> void:
	f.start_move(m)
	f.state = "power"
	f.blocking = false
	f.ki_hold = 0

static func _end(f) -> void:
	f.state = "normal" if f.y <= 0.0 else "air"
	f.move = ""
	f.t = 0

static func tick(f, inp: Dictionary, foe, sim) -> void:
	f.t += 1
	f.brake()
	if f.y > 0.0 or f.vy > 0.0:
		f.vy -= f.gravity * 0.5
		f.y = maxf(0.0, f.y + f.vy)
	var holding: bool = inp.get("ki", false)
	match f.move:
		"powerup":
			f.ki = minf(100.0, f.ki + 0.6)
			if not (holding and inp.get("block", false)):
				_end(f)
		"blast":
			# Jump pressed just after Ki still means laser eyes.
			if f.t <= 4 and inp.get("jump", false) and f.ki + f.cost(COST.blast) >= f.cost(COST.laser):
				f.ki += f.cost(COST.blast) - f.cost(COST.laser)
				_begin(f, "laser")
				return
			if f.t == BLAST_TICK and holding and f.ki + f.cost(COST.blast) >= f.cost(COST.kame):
				# Wait in the wind-up until this is clearly a tap or a hold.
				f.ki_hold += 1
				if f.ki_hold >= HOLD_TICKS:
					f.ki += f.cost(COST.blast) - f.cost(COST.kame)
					_begin(f, "kame_charge")
					f.charge = 0.0
				else:
					f.t = BLAST_TICK - 1
				return
			if f.t == BLAST_TICK:
				sim.projectiles.append({"x": f.x + f.face * 30.0, "y": f.y + 70.0, "vx": f.face * 12.0, "owner": sim.idx_of(f)})
			if f.t >= 24:
				_end(f)
		"kame_charge":
			f.charge = minf(1.0, f.charge + 1.0 / 78.0)
			if not holding and f.t >= 24:
				_begin(f, "kame_fire")
		"kame_fire":
			# The beam front travels, then holds; it hits once.
			var front: float = f.t * 25.0
			var dx: float = (foe.x - f.x) * f.face
			if not f.hit_done and dx > 0.0 and dx <= front and foe.y < 90.0 + 20.0 * f.charge:
				f.hit_done = true
				sim.power_hit(f, foe, roundi(12.0 + 16.0 * f.charge), Vector2(7, 9), 0.25)
			if f.t >= 60:
				_end(f)
		"laser":
			if f.t == 5:
				# Aimed from the eyes at the foe's chest; blockable.
				var eyes := Vector2(f.x, f.y + 108.0)
				var hit: bool = (foe.x - f.x) * f.face > 0.0 and not foe.invulnerable()
				var end := Vector2(foe.x, foe.y + 75.0) if hit else eyes + Vector2(f.face * 600.0, 0)
				sim.laser = {"a": eyes, "b": end, "ttl": 10}
				if hit:
					sim.power_hit(f, foe, 7, Vector2(1, 7), 0.25)
			if f.t >= 20:
				_end(f)
		"bomb_charge":
			f.charge = minf(1.0, f.t / 60.0)
			if not holding and f.t >= 60:
				sim.bomb = {"x": f.x, "y": 200.0, "vx": (foe.x - f.x) / 50.0, "vy": 0.0, "owner": sim.idx_of(f)}
				_begin(f, "bomb_throw")
		"bomb_throw":
			if f.t >= 26:
				_end(f)
		"snowball":
			if f.t == Snow.SCOOP:
				Snow.throw(f, sim)
			if f.t >= Snow.TICKS:
				_end(f)
		"kunai_throw":
			if f.t == Weapons.RELEASE:
				Weapons.release(f, sim)
			if f.t >= Weapons.TICKS:
				_end(f)
		"clone_cast":
			if f.t == Ninja.CAST:
				Ninja.summon(f, foe, sim)
			if f.t >= Ninja.CAST_TICKS:
				_end(f)
		"substitute":
			if f.t >= Ninja.SUB_TICKS:
				_end(f)

static func step_world(sim) -> void:
	if not sim.laser.is_empty():
		sim.laser.ttl -= 1
		if sim.laser.ttl <= 0:
			sim.laser = {}
	for p in sim.projectiles.duplicate():
		p.x += p.vx
		var owner = sim.fighters[p.owner]
		var foe = sim.fighters[1 - p.owner]
		if p.x < 0.0 or p.x > sim.WIDTH:
			sim.projectiles.erase(p)
		elif absf(p.x - foe.x) < 16.0 and p.y >= foe.y and p.y <= foe.body_top() and not foe.invulnerable():
			sim.projectiles.erase(p)
			sim.power_hit(owner, foe, 6, Vector2.ZERO, 0.34)
	if sim.bomb.is_empty():
		return
	var b: Dictionary = sim.bomb
	b.vy -= 0.16
	b.x += b.vx
	b.y += b.vy
	var target = sim.fighters[1 - b.owner]
	if b.y <= 0.0 or (absf(b.x - target.x) < 40.0 and b.y <= target.body_top()):
		if absf(b.x - target.x) < 90.0 and target.y < 90.0:
			sim.power_hit(sim.fighters[b.owner], target, 35, Vector2(4, 13), 0.25)
		sim.boom = {"x": b.x, "ttl": 20}
		sim.bomb = {}
