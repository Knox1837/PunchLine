extends RefCounted
## What being hit, parried, shoved or breaking out does to a fighter.

const Air := preload("res://scripts/sim/air.gd")

static func burst(f, foe, sim) -> void:
	f.rules.pay_burst(f)
	f.state = "air" if f.y > 0.0 else "normal"
	f.t = 0
	f.stun = 0
	f.vx = 0.0
	f.vy = 0.0
	f.chain_hits = 0
	f.juggle = 0
	Air.end(f)
	f.grace = f.BURST_GRACE
	if absf(foe.x - f.x) < f.BURST_RANGE and not foe.invulnerable():
		foe.shove(1 if foe.x >= f.x else -1)
	sim.freeze = maxi(sim.freeze, 8)
	sim.emit({"type": "burst", "i": sim.idx_of(f)})

## Knocked away without damage, dropping whatever it was doing.
static func shove(f, dir: int) -> void:
	f.state = "hitstun"
	f.stun = 20
	f.t = 0
	f.vx = dir * 14.0
	f.move = ""
	f.hit_done = false
	f.blocking = false
	f.chain_next = ""

## Called by the sim on the attacker when its hit is parried.
static func get_parried(f, dir: int, sim) -> void:
	f.state = "hitstun"
	f.stun = f.PARRY_STUN
	f.t = 0
	f.vx = -dir * 3.0
	f.move = ""
	f.hit_done = false
	f.blocking = false
	f.chain_next = ""
	f.buffer = ""
	f.buffer_ttl = 0
	sim.freeze = maxi(sim.freeze, 8)

## Called by the sim after an unblocked hit, so no string can go on forever.
static func count_hit(f, dir: int, sim) -> void:
	f.chain_hits += 1
	if f.chain_hits < f.MAX_STRING or f.hp <= 0 or f.air_combo:
		return
	f.state = "launched"
	f.t = 0
	f.stun = 0
	f.vx = dir * 8.0
	f.vy = 7.0
	f.y = maxf(f.y, 1.0)
	f.bounced = true
	f.knocked_away = true
	sim.emit({"type": "knockaway", "i": sim.idx_of(f)})

## Called by the sim when an unblocked hit lands on this fighter.
static func take_hit(f, att, mv: Dictionary, dmg: int, sim) -> void:
	var dir := 1 if att.x <= f.x else -1
	f.hp = maxi(0, f.hp - dmg)
	f.state = "hitstun"
	f.chasing = false
	f.stun = int(mv.stun)
	if f.stun > 0:
		f.stun = maxi(mini(f.stun, f.MIN_STUN), f.stun - f.STUN_DECAY * maxi(0, f.chain_hits - 2))
	f.t = 0
	f.vx = dir * float(mv.kb)
	f.face = -dir
	f.move = ""
	f.hit_done = false
	f.blocking = false
	f.chain_next = ""
	f.buffer = ""
	f.buffer_ttl = 0
	sim.freeze = maxi(sim.freeze, int(mv.stop))
