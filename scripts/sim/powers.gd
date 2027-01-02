extends RefCounted
## Ki powers. Rules only; all timings in ticks.

const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")

# The laser's entry is what it takes to start it; the beam itself is paid as it runs.
const COST := {"blast": 15.0, "laser": 10.0, "kame": 30.0, "bomb": 100.0}

# The eye beam runs for as long as its keys are held and there is Ki to burn.
const LASER_DRAIN := 0.5       # Ki per tick
const LASER_FIRST := 8         # the tick the beam leaves the eyes
const LASER_MIN := 18          # a tap still fires at least this long
const LASER_PULSE := 10        # ticks between hits
const LASER_DMG := 3
const LASER_TRACK := 3.0       # how fast the beam can follow the foe up or down
const LASER_WIDE := 55.0       # further than this above or below the chest, it misses
const EYES := 108.0

# Volcano Beam: the eye beam on a full meter. A cutscene, a short warning while
# the world runs again, then everything on the foe's side erupts.
const VOLCANO_CUT := 96     # ticks of cutscene, with the fight held still
const VOLCANO_WARN := 30    # then ticks of warning
const VOLCANO_FIRE := 90    # ticks the beam burns
const VOLCANO_END := 20
const VOLCANO_DMG := 34
const VOLCANO_SAFE := 90.0  # nearer than this, or behind, is out of its way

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
	elif (f.state != "normal" or inp.get("jump", false)) and f.ki >= COST.bomb:
		_volcano(f, sim)
	elif (f.state != "normal" or inp.get("jump", false)) and f.ki >= f.cost(COST.laser):
		_laser(f, inp)
	elif grounded and f.ki >= f.cost(COST.blast):
		f.ki -= f.cost(COST.blast)
		_begin(f, "blast")

static func _laser(f, inp: Dictionary) -> void:
	_begin(f, "laser")
	f.laser_jump = inp.get("jump", false)

static func _tick_laser(f, inp: Dictionary, foe, sim) -> void:
	# Every key that started it has to stay down.
	var holding: bool = inp.get("ki", false) and (not f.laser_jump or inp.get("jump", false))
	if f.ki <= 0.0 or (f.t > LASER_MIN and not holding):
		_end(f)
		return
	if f.t < LASER_FIRST:
		return
	f.ki = maxf(0.0, f.ki - f.cost(LASER_DRAIN))
	var chest: float = foe.y + 75.0
	if f.t == LASER_FIRST:
		f.aim = chest
	f.aim = move_toward(f.aim, chest, LASER_TRACK)
	var ahead: bool = (foe.x - f.x) * f.face > 0.0
	var hit: bool = ahead and not foe.invulnerable() and absf(f.aim - chest) < LASER_WIDE
	var end_x: float = foe.x if hit else (sim.WIDTH if f.face == 1 else sim.LEFT)
	f.beam_to = Vector2(end_x, f.aim)
	if hit and (f.t - LASER_FIRST) % LASER_PULSE == 0:
		# A light hit-stop, and no meter back, or it would feed itself.
		sim.power_hit(f, foe, LASER_DMG, Vector2.ZERO, 0.25, 2, false)

static func _volcano(f, sim) -> void:
	f.ki = 0.0
	_begin(f, "volcano")
	sim.cine = {"t": 0, "owner": sim.idx_of(f)}
	sim.projectiles = []
	sim.emit({"type": "volcano_cast", "i": sim.idx_of(f)})

static func _tick_volcano(f, foe, sim) -> void:
	var burning: bool = f.t >= VOLCANO_WARN and f.t < VOLCANO_WARN + VOLCANO_FIRE
	if f.t == VOLCANO_WARN:
		sim.emit({"type": "volcano_fire", "i": sim.idx_of(f)})
	if burning and not f.hit_done and not foe.invulnerable() and (foe.x - f.x) * f.face > VOLCANO_SAFE:
		f.hit_done = true
		sim.power_hit(f, foe, VOLCANO_DMG, Vector2(6, 12), 0.25, 12, false)
	if f.t >= VOLCANO_WARN + VOLCANO_FIRE + VOLCANO_END:
		_end(f)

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
	if (f.y > 0.0 or f.vy > 0.0) and f.move != "petal_rain":   # which hangs in the air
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
			if f.t <= 4 and inp.get("jump", false) and f.ki + f.cost(COST.blast) >= COST.bomb:
				_volcano(f, sim)
				return
			if f.t <= 4 and inp.get("jump", false) and f.ki + f.cost(COST.blast) >= f.cost(COST.laser):
				f.ki += f.cost(COST.blast)
				_laser(f, inp)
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
				sim.projectiles.append({"x": f.x + f.face * 30.0, "y": f.y + 70.0, "vx": f.face * 12.0, "owner": sim.idx_of(f), "src": f.move, "use": f.use_id})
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
			_tick_laser(f, inp, foe, sim)
		"volcano":
			_tick_volcano(f, foe, sim)
		"bomb_charge":
			f.charge = minf(1.0, f.t / 60.0)
			if not holding and f.t >= 60:
				sim.bomb = {"x": f.x, "y": 200.0, "vx": (foe.x - f.x) / 50.0, "vy": 0.0, "owner": sim.idx_of(f), "src": f.move, "use": f.use_id}
				_begin(f, "bomb_throw")
		"bomb_throw":
			if f.t >= 26:
				_end(f)
		"spark", "flash_step", "thunder_drop", "chain_rush", "rising_arc":
			Volt.tick(f, foe, sim, holding)
		"thunderclap":
			Volt.tick(f, foe, sim)
		"barrage":
			Volt.tick(f, foe, sim)
		"spear_charge", "spear_throw", "volt_cyclone", "electric_cage", "thunder_dragon":
			Volt.tick(f, foe, sim, holding)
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
		"petal_rain":
			if f.t == Ninja.RAIN_CAST:
				Ninja.shower(f, foe, sim)
			if f.t >= Ninja.RAIN_TICKS:
				_end(f)
		"clone_cast":
			if f.t == Ninja.CAST:
				Ninja.summon(f, foe, sim)
			if f.t >= Ninja.CAST_TICKS:
				_end(f)
		"flash_cut":
			Ninja.flash(f, foe, sim)
			if f.t >= Ninja.FLASH_END:
				_end(f)
		"flash_blocked":
			if f.t >= Ninja.FLASH_BLOCKED:
				_end(f)
		"substitute":
			if f.t >= Ninja.SUB_TICKS:
				_end(f)
		"rasengan_form":
			if f.t >= Ninja.RASEN_FORM:
				Ninja.form(f, sim)
				_end(f)
		"warp":
			if f.t >= Ninja.WARP_TICKS:
				_end(f)

## The Thunder Spear and Dragon pass through: they strike once and fly on.
static func _piercing(sim, p: Dictionary, owner, foe) -> void:
	var dragon: bool = p.get("dragon", false)
	if p.get("done", false) or foe.invulnerable() or foe.slips():
		return
	if absf(p.x - foe.x) > (50.0 if dragon else 22.0):
		return
	if dragon:
		if foe.y > Volt.DRAGON_TOP:
			return
	elif p.y < foe.y or p.y > foe.body_top():
		return
	p.done = true
	var guarded: bool = foe.blocking and foe.face == -int(signf(p.vx))
	var before: int = foe.hp
	# The blow comes from the way the shot flies, whichever way Volt faces now.
	var face: int = owner.face
	owner.face = int(signf(p.vx))
	sim.power_hit(owner, foe, p.dmg, Vector2(7.0, 10.0) if dragon else Vector2.ZERO, 0.25 if dragon else 0.3, 12 if dragon else 7, false, p.get("src", ""), p.get("use", -1))
	owner.face = face
	if not dragon and not guarded and foe.hp < before:
		foe.mark = Volt.MARK_TICKS

static func step_world(sim) -> void:
	for p in sim.projectiles.duplicate():
		p.x += p.vx
		var owner = sim.fighters[p.owner]
		var foe = sim.fighters[1 - p.owner]
		if p.x < sim.LEFT or p.x > sim.WIDTH:
			sim.projectiles.erase(p)
		elif p.get("spear", false) or p.get("dragon", false):
			_piercing(sim, p, owner, foe)
		elif absf(p.x - foe.x) < 16.0 and p.y >= foe.y and p.y <= foe.body_top() and not foe.invulnerable() and not foe.slips():
			sim.projectiles.erase(p)
			if p.get("spark", false):
				# No Static back, or it would pay for itself. A block stops the Mark.
				var before: int = foe.hp
				var guarded: bool = foe.blocking and foe.face == -owner.face
				sim.power_hit(owner, foe, p.dmg, Vector2.ZERO, 0.34, 4, false, p.get("src", ""), p.get("use", -1))
				if not guarded and foe.hp < before:
					foe.mark = Volt.MARK_TICKS
			else:
				sim.power_hit(owner, foe, 6, Vector2.ZERO, 0.34, 6, true, p.get("src", ""), p.get("use", -1))
	if sim.bomb.is_empty():
		return
	var b: Dictionary = sim.bomb
	b.vy -= 0.16
	b.x += b.vx
	b.y += b.vy
	var target = sim.fighters[1 - b.owner]
	if b.y <= 0.0 or (absf(b.x - target.x) < 40.0 and b.y <= target.body_top()):
		if absf(b.x - target.x) < 90.0 and target.y < 90.0:
			sim.power_hit(sim.fighters[b.owner], target, 35, Vector2(4, 13), 0.25, 6, true, b.get("src", ""), b.get("use", -1))
		sim.boom = {"x": b.x, "ttl": 20}
		sim.bomb = {}
