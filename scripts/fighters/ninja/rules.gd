extends "res://scripts/fighters/rules.gd"
## The Ninja's own rules. It has no Ki: the Ki button throws the kunai in its
## pouch (a volley from the ground, a Petal Rain from above), sword hits fill a
## shadow gauge that buys a Shadow Clone, and the combo breaker is a Substitution
## on a cooldown. A volley that lands can be teleported in behind.

const Moves := preload("res://scripts/sim/moves.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Air := preload("res://scripts/sim/air.gd")

const FULL := 100.0
const GAIN := 17.0         # shadow per sword hit that lands: six fill the gauge

const SUB_COOLDOWN := 720  # ticks (12 s) before another Substitution
const SUB_STEP := 90.0     # how far behind the attacker the Ninja reappears
const SUB_AWAY := 170.0    # or this far in front, when there is no room behind
const SUB_TICKS := 10      # ticks spent landing, unable to act
const SUB_GRACE := 16      # untouchable through the landing and a moment after
const SUB_STOP := 10       # ticks everything holds still on the swap, so the eye can follow it

const WARP_WINDOW := 45    # ticks after a kunai lands in which Ki teleports to it
const WARP_COOLDOWN := 360 # ticks (6 s) before another teleport is offered
const WARP_STEP := 55.0    # how far behind the foe the Ninja appears
const WARP_TICKS := 6      # ticks spent arriving, unable to act

# Petal Rain: Ki above the foe after a double jump. The kunai bursts overhead,
# the floor under the foe is marked, and then blades come down on the mark.
const RAIN_CLEAR := 60.0   # how far above the foe's feet the Ninja has to be
const RAIN_CAST := 10      # tick of the move the kunai bursts on; a hit before it keeps the kunai
const RAIN_TICKS := 24     # the whole move, hanging in the air
const RAIN_CUT := 24       # ticks the fight holds still on the burst
const RAIN_WARN := 30      # then the floor is marked for this long
const RAIN_FALL := 30      # and the blades fall for this long
const RAIN_LAND := 4       # the first of them reaches the floor this far into the fall
const RAIN_REACH := 130.0  # half the width of the mark
const RAIN_LAST := RAIN_FALL - 4   # and the last of them this far in
# Whoever is caught is cut again and again, then floored by the last blade.
const RAIN_PECK := 6       # ticks between cuts
const RAIN_PECK_DMG := 2   # what each takes; the last takes the rest of the damage
const RAIN_PECK_HIT := {"stun": 18, "kb": 0.0, "stop": 2}
const RAIN_END_HIT := {"stun": 22, "kb": 3.0, "stop": 9}
const RAIN_LAUNCH := Vector2(3.0, 8.0)   # away from the middle of the mark, and up

const RASEN_COST := 35.0   # shadow a Rasengan takes, spent once it has formed
const RASEN_FORM := 18     # ticks to form it, standing; a hit stops it and the gauge is kept
const RASEN_HOLD := 240    # ticks (4 s) it lasts in the hand

# A kunai that lands unguarded while a Rasengan is in hand sets off a cutscene: the
# Ninja teleports above and behind the foe and dives, driving it into its back.
const MARK_CUT := 92       # ticks the fight holds still for it
const MARK_IMPACT := 14    # tick of it on which the blade is shown striking
const MARK_WARP := 30      # on which the Ninja appears overhead
const MARK_STRIKE := 48    # and on which the dive reaches the foe's back
const MARK_STEP := 60.0    # how far behind the foe it is as the fight resumes
const MARK_HEIGHT := 60.0  # and how far above, to finish the dive

const CAST := 12           # tick of the cast on which the clone appears
const CAST_TICKS := 24     # the whole cast; it can be hit out of
const LIFE := 300          # ticks (5 s) a clone lasts
const HP := 14             # damage a clone takes before it is gone
const STAGGER := 16        # ticks a hit leaves it reeling, repeating nothing
const PUSH := 3.0          # how hard something thrown shoves it; a strike shoves it as it would a fighter
const SHOT := 5            # damage from a Ki blast or a snowball, which carry no number of their own
const DELAY := 8           # ticks after the Ninja that the clone repeats an attack
const SCALE := 0.5         # share of the damage a clone's hit does
const SPEED := 7.0         # how fast the clone moves to stay opposite the Ninja
const WIDTH := 20.0        # half-width of the clone for anything thrown at it
const GONE := ["launched", "down", "getup"]   # the clone fades when its owner is floored
const TURN := 150.0        # a fighter can turn on a clone that is this close behind it

# Flash Cut: toward + Ki with half a gauge. An iai dash that cuts the foe on the way through.
const FLASH_COST := 50.0   # shadow it takes
const FLASH_WIND := 10     # ticks of wind-up; a hit in them stops it and the gauge is kept
const FLASH_TRAVEL := 6    # ticks of dash after that
const FLASH_DIST := 260.0  # how far the dash goes if nothing stops it
const FLASH_END := 70      # the whole move when it connects or misses: time to sheathe the blade
const FLASH_BLOCKED := 42  # ticks the Ninja reels in front of a guard that stopped it: nothing is sheathed
const FLASH_REACH := 60.0  # the cut lands once the foe is this close ahead
const FLASH_DMG := 16
const FLASH_CHIP := 0.17   # share that gets through a block: 2 of 16
const FLASH_CUT := 40     # ticks of cutscene on the blade leaving its scabbard, before the dash
const FLASH_STOP := 20    # and on the follow-through when the cut lands
const FLASH_FOLLOW := 15  # tick of the move the follow-through pose sits on
const FLASH_LAUNCH := Vector2(1.2, -7.0)   # a clean cut knocks the foe down
const FLASH_BEHIND := 70.0 # where the Ninja comes out behind the foe

## The shadow power a Ki press asks for with the keys held beside it, if the
## gauge can pay. With a Rasengan in hand there is none: Ki only throws.
static func special(f, inp: Dictionary, sim) -> String:
	if f.rasengan > 0:
		return ""
	if inp.get("block", false) and f.shadow >= RASEN_COST:
		return "rasengan_form"
	if inp.get("left" if f.face == 1 else "right", false) and f.shadow >= FULL and sim.clone_of(sim.idx_of(f)) == null:
		return "clone_cast"
	if inp.get("right" if f.face == 1 else "left", false) and f.shadow >= FLASH_COST:
		return "flash_cut"
	return ""

## Whether Ki would bring the Petal Rain: double jumped, above the foe, kunai ready.
static func can_rain(f, foe) -> bool:
	return f.state == "air" and f.pouch > 0 and f.air_jumps == 0 and f.y >= foe.y + RAIN_CLEAR

## The Ki button, pressed while free to act.
static func press(f, inp: Dictionary, foe, sim) -> void:
	if can_rain(f, foe):
		f.start_move("petal_rain")
		f.state = "power"
		f.chasing = false
		f.vy = 0.0
		return
	if f.state != "normal" or f.y > 0.0:
		return
	var move := special(f, inp, sim)
	if move != "":
		f.warp = 0
		f.start_move(move)
		f.state = "power"
	elif f.pouch > 0 or (f.rasengan > 0 and f.weapon != ""):
		Weapons.wind_up(f)

## The kunai bursts. Called by powers.gd on tick RAIN_CAST.
static func shower(f, foe, sim) -> void:
	var i: int = sim.idx_of(f)
	f.pouch -= 1
	f.refills.append(int(f.kit.refill))
	f.air_used = true   # no air attack after it
	sim.rains.append({"owner": i, "x": foe.x, "t": 0, "dmg": int(f.kit.pouch_dmg), "dealt": 0,
		"done": false, "clone_done": false})
	if sim.cine.is_empty():
		sim.cine = {"t": 0, "owner": i, "kind": "rain", "len": RAIN_CUT}
		sim.freeze = 0
	sim.emit({"type": "rain_cast", "i": i, "x": f.x, "y": f.y})

## Call once per tick: each rain marks its floor, then comes down on it, cutting
## the foe while it is under the blades and its clone once. No guard stops it, and
## it offers no teleport and sets off no ambush.
static func rain(sim) -> void:
	for r in sim.rains.duplicate():
		r.t += 1
		if r.t >= RAIN_WARN + RAIN_FALL:
			sim.rains.erase(r)
			continue
		if r.t == RAIN_WARN:
			sim.emit({"type": "rain_fall", "i": r.owner, "x": r.x})
		if r.t < RAIN_WARN + RAIN_LAND or sim.winner != "":
			continue
		var theirs = sim.clone_of(1 - r.owner)
		if theirs != null and not r.clone_done and absf(theirs.body.x - r.x) <= RAIN_REACH:
			r.clone_done = true
			hurt(sim, theirs, r.dmg, PUSH if theirs.body.x >= r.x else -PUSH)
		var fall: int = r.t - RAIN_WARN
		var last := fall == RAIN_LAST
		if r.done or fall > RAIN_LAST or (not last and (fall - RAIN_LAND) % RAIN_PECK != 0):
			continue
		var foe = sim.fighters[1 - r.owner]
		if absf(foe.x - r.x) > RAIN_REACH or foe.invulnerable() or foe.slips():
			continue
		r.done = last
		_pelt(sim, r, foe, last)

static func _pelt(sim, r: Dictionary, foe, last: bool) -> void:
	var left: int = r.dmg - r.dealt
	var dmg: int = left if last else mini(RAIN_PECK_DMG, left)
	# The whole rain counts as one hit of a combo.
	if r.dealt == 0:
		var owner = sim.fighters[r.owner]
		owner.combo = owner.combo + 1 if foe.state in ["hitstun", "launched"] else 1
	r.dealt += dmg
	var dir: int = -foe.face if foe.x == r.x else int(signf(foe.x - r.x))
	if last:
		foe.take_hit({"x": foe.x - dir}, RAIN_END_HIT, dmg, sim)
		Air.end(foe)
		foe.state = "launched"
		foe.stun = 0
		foe.vx = dir * RAIN_LAUNCH.x
		foe.vy = RAIN_LAUNCH.y
		foe.y = maxf(foe.y, 1.0)
		foe.bounced = true
		foe.knocked_away = true   # floored: nothing follows it
	elif foe.state == "launched" or foe.air_combo:
		foe.hp = maxi(0, foe.hp - dmg)   # already tumbling: the cut does not stop that
	else:
		# take_hit turns the foe to face its attacker; this keeps it as it was.
		foe.take_hit({"x": foe.x + foe.face}, RAIN_PECK_HIT, dmg, sim)
	sim.emit({"type": "rain_hit", "i": 1 - r.owner, "x": foe.x, "y": foe.y, "final": last})

## The Rasengan is ready in the hand. Called by powers.gd on tick RASEN_FORM.
static func form(f, sim) -> void:
	f.shadow = maxf(0.0, f.shadow - RASEN_COST)
	f.rasengan = RASEN_HOLD
	sim.emit({"type": "rasengan", "i": sim.idx_of(f)})

## Called by the sim each tick of that cutscene: the teleport overhead, and word
## of when each beat is reached.
static func ambush(sim) -> void:
	var i: int = sim.cine.owner
	var f = sim.fighters[i]
	var foe = sim.fighters[1 - i]
	var t: int = sim.cine.t
	if t == MARK_IMPACT:
		sim.emit({"type": "mark_impact", "i": 1 - i})
	elif t == MARK_WARP:
		var behind: float = foe.x - foe.face * MARK_STEP
		# With its back to a wall, the foe is moved out far enough to get behind it.
		var to: float = clampf(behind, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
		foe.x += to - behind
		f.x = to
		f.y = foe.y + MARK_HEIGHT
		f.vx = 0.0
		f.vy = 0.0
		f.face = foe.face
		f.chasing = false
		f.air_used = true
		f.warp = 0
		f.warp_cd = WARP_COOLDOWN
		f.start_move("air_rasengan")
		f.t = int(Moves.MOVES[f.move].startup)
		sim.emit({"type": "mark_warp", "i": i})
	elif t == MARK_STRIKE:
		sim.emit({"type": "mark_strike", "i": 1 - i})

## A thrown kunai has hit the foe or its guard.
static func mark(f) -> void:
	if f.warp_cd == 0:
		f.warp = WARP_WINDOW

## Vanishes and reappears behind the foe the kunai landed on, at its height.
static func warp(f, foe, sim) -> void:
	var ev := {"type": "warp", "i": sim.idx_of(f), "x": f.x, "y": f.y}
	var behind: float = foe.x - foe.face * WARP_STEP
	# With its back to a wall, the foe is moved out far enough to get behind it.
	var to: float = clampf(behind, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	foe.x += to - behind
	f.x = to
	f.y = foe.y
	f.vx = 0.0
	f.vy = 0.0
	f.face = 1 if foe.x >= f.x else -1
	f.start_move("warp")
	f.state = "power"
	f.air_used = false
	f.chasing = false
	f.warp = 0
	f.warp_cd = WARP_COOLDOWN
	ev["to"] = f.x
	ev["to_y"] = f.y
	sim.emit(ev)

## Counts down the pouch's refills. Call once per tick.
static func restock(f) -> void:
	for n in f.refills.size():
		f.refills[n] -= 1
	while not f.refills.is_empty() and f.refills[0] <= 0:
		f.refills.pop_front()
		f.pouch = mini(int(f.kit.pouch), f.pouch + 1)

## Shadow for a sword hit that landed. Nothing builds while a clone is out.
static func gain(f, mv: Dictionary, sim) -> void:
	if mv.get("sword", false) and sim.clone_of(sim.idx_of(f)) == null:
		f.shadow = minf(FULL, f.shadow + GAIN * (2.0 if f.overdrive > 0 else 1.0))

## The combo breaker: vanish from the attacker's hands and land behind it.
static func substitute(f, foe, sim) -> void:
	var side: int = 1 if foe.x > f.x else (-1 if foe.x < f.x else -foe.face)
	var to: float = foe.x + side * SUB_STEP
	if to < f.LEFT + f.MARGIN or to > f.WIDTH - f.MARGIN:
		to = foe.x - side * SUB_AWAY
	var ev := {"type": "substitute", "i": sim.idx_of(f), "x": f.x, "y": f.y}
	f.x = clampf(to, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
	f.y = 0.0
	f.vx = 0.0
	f.vy = 0.0
	f.face = 1 if foe.x >= f.x else -1
	f.state = "power"
	f.move = "substitute"
	f.t = 0
	f.stun = 0
	f.chain_hits = 0
	f.juggle = 0
	Air.end(f)
	f.bounced = false
	f.grace = SUB_GRACE
	f.sub_cd = SUB_COOLDOWN
	sim.freeze = maxi(sim.freeze, SUB_STOP)
	ev["to"] = f.x
	sim.emit(ev)

## Called by powers.gd each tick of a Flash Cut. The gauge is spent as the dash begins.
## A guarded cut ends there: the blade is knocked back and the Ninja reels (flash_blocked).
static func flash(f, foe, sim) -> void:
	if f.t == FLASH_WIND and not f.hit_done:
		f.shadow = maxf(0.0, f.shadow - FLASH_COST)
		sim.emit({"type": "flash_cut", "i": sim.idx_of(f), "x": f.x})
		sim.cine = {"t": 0, "owner": sim.idx_of(f), "kind": "flash", "len": FLASH_CUT}
	elif f.t > FLASH_WIND and f.t <= FLASH_WIND + FLASH_TRAVEL and not f.hit_done:
		f.x = clampf(f.x + f.face * FLASH_DIST / FLASH_TRAVEL, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
		var ahead: float = (foe.x - f.x) * f.face
		if absf(ahead) < FLASH_REACH and foe.y < 90.0 and not foe.invulnerable():
			f.hit_done = true
			var guarded: bool = foe.blocking and foe.face == -f.face and not foe.invulnerable()
			sim.power_hit(f, foe, FLASH_DMG, FLASH_LAUNCH, FLASH_CHIP, FLASH_STOP)
			sim.emit({"type": "flash_hit", "i": sim.idx_of(f), "x": foe.x, "y": foe.y, "blocked": guarded})
			if guarded:
				f.start_move("flash_blocked")
				f.state = "power"
			else:
				f.x = clampf(foe.x + f.face * FLASH_BEHIND, f.LEFT + f.MARGIN, f.WIDTH - f.MARGIN)
				f.face = -f.face
				f.t = FLASH_FOLLOW

## The clone steps out on the far side of the foe. Called by powers.gd on tick CAST.
static func summon(f, foe, sim) -> void:
	var i: int = sim.idx_of(f)
	var body = sim.new_shade(i)
	body.x = _post(f, foe)
	body.face = 1 if foe.x >= body.x else -1
	body.max_hp = HP
	body.hp = HP
	f.shadow = 0.0
	sim.clones.append({"owner": i, "body": body, "life": LIFE, "queue": []})
	sim.emit({"type": "clone_spawn", "i": i, "x": body.x})

## Call once per tick, before hits are resolved: clones fade, move and repeat attacks.
static func step(sim) -> void:
	for c in sim.clones.duplicate():
		var owner = sim.fighters[c.owner]
		var foe = sim.fighters[1 - c.owner]
		var body = c.body
		c.life -= 1
		if c.life <= 0 or sim.winner != "" or owner.state in GONE:
			dispel(sim, c, false)
			continue
		var shot := _shot(sim, c, foe)
		if shot > 0 and hurt(sim, c, shot, PUSH if body.x >= foe.x else -PUSH):
			continue
		for q in c.queue:
			q.wait -= 1
		if owner.state == "attack" and owner.t == 0:
			# A reeling clone misses the strike.
			if _copied(owner.move) and body.state != "hitstun":
				c.queue.append({"move": owner.move, "wait": DELAY})
			else:
				c.queue.clear()
		body.update({}, foe, sim)
		body.x = clampf(body.x, body.LEFT + body.MARGIN, body.WIDTH - body.MARGIN)
		if not c.queue.is_empty() and c.queue[0].wait <= 0:
			body.face = 1 if foe.x >= body.x else -1
			body.start_move(c.queue.pop_front().move)
		elif body.state == "normal" and foe.state != "attack":
			# It keeps its post, but stands its ground against a swing: it can be cut down.
			body.x = move_toward(body.x, _post(owner, foe), SPEED)

## A hit on a clone, shoving it at speed `shove`. It reels and drops what it was
## about to repeat; with its health gone, so is the clone. True if that ended it.
static func hurt(sim, c: Dictionary, dmg: int, shove: float) -> bool:
	var body = c.body
	sim.freeze = maxi(sim.freeze, 4)
	body.hp -= dmg
	if body.hp <= 0:
		dispel(sim, c, true)
		return true
	c.queue.clear()
	body.state = "hitstun"
	body.move = ""
	body.t = 0
	body.hit_done = false
	body.stun = STAGGER
	body.vx = shove
	sim.emit({"type": "clone_hit", "i": c.owner, "x": body.x, "y": body.y, "hp": body.hp})
	return false

static func dispel(sim, c: Dictionary, struck: bool) -> void:
	sim.clones.erase(c)
	sim.emit({"type": "clone_end", "i": c.owner, "x": c.body.x, "y": c.body.y, "struck": struck})

## Where the clone stands: as far beyond the foe as its owner is in front of it.
static func _post(owner, foe) -> float:
	return clampf(2.0 * foe.x - owner.x, owner.LEFT + owner.MARGIN, owner.WIDTH - owner.MARGIN)

## Ground strikes are repeated; throws, air moves and the Rasengan are not.
static func _copied(move: String) -> bool:
	var mv: Dictionary = Moves.MOVES[move]
	return not mv.get("throw", false) and not mv.get("air", false) and not mv.get("orb", false)

## The damage done by something the foe threw or fired that has reached the
## clone, which uses it up. A Kamehameha is more than any clone can take.
static func _shot(sim, c: Dictionary, foe) -> int:
	var body = c.body
	var ahead: float = (body.x - foe.x) * foe.face
	if foe.move == "kame_fire" and ahead > 0.0 and ahead <= foe.t * 25.0:
		return HP
	for flying in [sim.projectiles, sim.snowballs, sim.thrown]:
		for b in flying:
			var spots: Array = Weapons.blades(b) if b.has("kind") else [Vector2(b.x, b.y)]
			if b.owner != c.owner and spots.any(func(at): return absf(at.x - body.x) < WIDTH and at.y <= body.body_top()):
				flying.erase(b)
				return int(b.get("dmg", SHOT))
	return 0

# --- The sim's hooks ---

static func on_ki_first(f, inp: Dictionary, foe, sim) -> int:
	# A shadow power cuts the tail of a throw short.
	if f.state == "power" and f.move == "kunai_throw" and f.t >= Weapons.RELEASE and special(f, inp, sim) != "":
		f.state = "normal"
		f.move = ""
		f.t = 0
	# And on the ground one takes the key from the teleport.
	if not f.can_warp() or (f.y <= 0.0 and special(f, inp, sim) != ""):
		return NOT_MINE
	warp(f, foe, sim)
	return TAKEN

static func on_ki(f, inp: Dictionary, foe, sim) -> bool:
	press(f, inp, foe, sim)
	return false

static func can_pay_burst(f) -> bool:
	return f.sub_cd == 0

static func on_burst(f, foe, sim) -> void:
	substitute(f, foe, sim)

static func on_build_meter(att, mv: Dictionary, sim) -> void:
	gain(att, mv, sim)
