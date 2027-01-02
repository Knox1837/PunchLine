extends RefCounted
## What one landed or blocked strike does to both fighters.

const Moves := preload("res://scripts/sim/moves.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Air := preload("res://scripts/sim/air.gd")
const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")

static func apply(sim, hit: Dictionary) -> void:
	var i: int = hit.att
	var p = sim.fighters[i]
	var foe = sim.fighters[1 - i]
	# A shadow clone strikes in its owner's place: half the damage, and the
	# combo it adds to is the owner's.
	var shade = hit.get("shade")
	var striker = shade if shade != null else p
	var power: float = Ninja.SCALE if shade != null else 1.0
	var mv: Dictionary = Moves.MOVES[hit.move]
	var dir: int = hit.face
	var thrown: bool = mv.get("throw", false)
	var blocked: bool = not thrown and not mv.get("unblockable", false) and foe.blocking and foe.face == -dir
	var impact_x: float = hit.x + dir * float(mv.reach) * 0.7
	var impact_y: float = foe.y + 70.0
	var spike := false
	if blocked and foe.parry > 0 and foe.state == "normal":
		if shade == null:
			p.get_parried(dir, sim)
		else:
			# A parry is all it takes to dispel a clone.
			for c in sim.clones.filter(func(c): return c.body == shade):
				Ninja.dispel(sim, c, true)
			sim.freeze = maxi(sim.freeze, 8)
		var perfect: bool = foe.parry > Fighter.PARRY_TICKS - Fighter.PERFECT_TICKS
		if foe.kit.ki:
			foe.ki = minf(100.0, foe.ki + 10.0 + (Fighter.PERFECT_KI if perfect else 0.0))
		elif perfect and sim.clone_of(1 - i) == null:
			foe.shadow = minf(Ninja.FULL, foe.shadow + Fighter.PERFECT_SHADOW)
		if perfect:
			foe.free_dash = Fighter.FREE_DASH
		foe.parry = 0
		sim.emit({
			"type": "hit", "i": i, "x": impact_x, "y": impact_y, "dir": dir, "move": hit.move,
			"blocked": true, "parried": true, "perfect": perfect, "heavy": false, "combo": p.combo, "clone": shade != null,
		})
		return
	if blocked:
		striker.guarded = true
		foe.hp = maxi(0, foe.hp - int(mv.get("chip", sim.BLOCK_CHIP)))
		foe.vx = dir * float(mv.kb) * (1.0 if mv.has("blast") else 0.6)   # a blast shoves through a guard
		foe.state = "blockstun"
		foe.stun = sim.BLOCKSTUN
		foe.t = 0
		foe.blocking = false
		if shade == null:
			p.combo = 1
			p.rules.on_blocked_strike(p, mv)
	else:
		# Hits on a launched foe are juggles; the foe stays launched.
		if foe.state == "launched" or foe.air_combo:
			if foe.juggle >= 3:
				return   # thrown: no follow-up
			Air.begin(foe)
			foe.state = "launched"
			foe.stun = 0
			foe.t = 0
			p.combo += 1
			striker.connected = true
			var dmg: int = Air.damage(float(mv.dmg) * power, foe.air_n) + p.rules.on_damage_bonus(p)
			if shade == null:
				foe.air_n += 1
			foe.hp = maxi(0, foe.hp - dmg)
			sim.freeze = maxi(sim.freeze, int(mv.stop))
			spike = foe.air_ticks >= Air.LIMIT or hit.move in Air.SLAMS
			var l = Air.SPIKE if spike else mv.get("juggle", mv.launch)
			if shade == null and not spike:
				Air.register(sim, foe, hit.move, striker.use_id)
			if l != null:
				foe.vx = dir * float(l.x)
				foe.vy = float(l.y)
			else:
				# From the air it holds the foe up; from the floor it pops them.
				foe.vx = dir * 3.0
				foe.vy = 2.0 if mv.get("air", false) else maxf(foe.vy, 6.5)
			foe.face = -dir
			foe.move = ""
			foe.hit_done = false
			foe.buffer = ""
			foe.buffer_ttl = 0
		else:
			# Normal hit: build combo only while the foe is in hitstun or launched.
			var pre_state: String = foe.state
			if pre_state in ["hitstun", "launched"]:
				p.combo += 1
			else:
				p.combo = 1
			var dmg: int = max(1, roundi(float(mv.dmg) * Moves.combo_scale(p.combo) * power))
			dmg += p.rules.on_damage_bonus(p)
			foe.take_hit(striker, mv, dmg, sim)
			striker.connected = true
			if mv.launch != null:
				var l = mv.launch
				foe.state = "launched"
				foe.t = 0
				foe.vx = dir * float(l.x)
				foe.vy = float(l.y)
				foe.y = maxf(foe.y, 1.0)
				foe.juggle = 0
				foe.bounced = false
				foe.no_recover = thrown
				if thrown:
					# A throw ends in a knockdown with no follow-up.
					foe.juggle = 3
					foe.bounced = true
			spike = hit.move in Air.SLAMS
	if not blocked and mv.get("air", false) and not mv.get("linger", false) and not spike and foe.air_combo and foe.y > 0.0 and striker.state == "attack":
		Air.follow(striker, foe)
	if spike:
		# Slammed: down it goes, and nothing follows it there.
		foe.knocked_away = true
		foe.bounced = true
	if not blocked:
		foe.count_hit(dir, sim)
		sim._gain(p, foe, mv, shade != null)
		p.rules.on_hit_landed(p, foe, mv)
		if mv.get("cine", false) and shade == null and foe.hp > 0:
			Eclipse.start(sim, i)
	if spike:
		Air.end(foe)
	sim.emit({
		"type": "hit", "i": i, "x": impact_x, "y": impact_y, "dir": dir, "move": hit.move,
		"blocked": blocked, "heavy": mv.launch != null, "combo": p.combo, "clone": shade != null,
	})
