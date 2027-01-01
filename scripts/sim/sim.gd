extends RefCounted
## Game rules only: no drawing, keyboard or network code.
## Deterministic: fixed 60 ticks per second, no randomness.
## Coordinates: x is stage position, y is height above the floor (0 = grounded);
## the floor line sits at screen y = FLOOR.

const LEFT := -300.0   # the stage runs from here
const WIDTH := 1200.0  # to here, its right-hand wall
const FLOOR := 420.0
const GRAVITY := 0.7
const Moves := preload("res://scripts/sim/moves.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")

const Powers := preload("res://scripts/sim/powers.gd")
const Clash := preload("res://scripts/sim/clash.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Items := preload("res://scripts/sim/items.gd")
const Hazards := preload("res://scripts/sim/hazards.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")
const Cinder := preload("res://scripts/fighters/cinder/rules.gd")
const Air := preload("res://scripts/sim/air.gd")
const Eclipse := preload("res://scripts/fighters/kicker/eclipse.gd")

const PUSH_DIST := 32.0
const PUSH_H := 40.0
const MARGIN := 25.0
const BLOCK_CHIP := 1
const BLOCKSTUN := 10
const KICK_GAIN := 9.0         # the Kicker's Temper for a kick that hits
const KICK_BLOCK_GAIN := 3.0   # and for one that is blocked

var fighters: Array = []
var picks: Array = [Roster.DEFAULT, Roster.DEFAULT]   # each player's character
var clones: Array = []   # shadow clones on the stage (see ninja.gd)
var stage_id := Stage.DEFAULT
var stage: Dictionary = {}
var freeze := 0
var winner := ""
var events: Array[Dictionary] = []
var tick := 0
var latched: Array = [{}, {}]
var projectiles: Array = []
var bomb: Dictionary = {}
var cine: Dictionary = {}   # set while a cutscene plays
var boom: Dictionary = {}
var clash: Dictionary = {}   # set while two Kamehamehas collide (see clash.gd)
var snowballs: Array = []
var thrown: Array = []   # weapons in flight
var items: Array = []
var item_timer := 0   # ticks since the last drop (or since the match began)
var item_count := 0   # drops so far, which picks the next spot and kind
var hazard: Dictionary = {}   # the geyser warning or erupting now, if any
var hazard_timer := 0
var hazard_count := 0

func _init(id: String = Stage.DEFAULT, chosen: Array = []) -> void:
	stage_id = id
	if chosen.size() == 2:
		picks = chosen.duplicate()
	reset()

static func no_input() -> Dictionary:
	return {"left": false, "right": false, "jump": false, "block": false, "punch": false, "kick": false, "ki": false}

func reset() -> void:
	stage = Stage.get_stage(stage_id)
	fighters = [Fighter.new(300.0, 1, "Blue", picks[0]), Fighter.new(600.0, -1, "Red", picks[1])]
	clones = []
	for f in fighters:
		f.gravity = stage.gravity
		f.grip = stage.grip
	freeze = 0
	winner = ""
	events = []
	tick = 0
	projectiles = []
	bomb = {}
	cine = {}
	boom = {}
	clash = {}
	snowballs = []
	thrown = []
	items = []
	item_timer = 0
	item_count = 0
	hazard = {}
	hazard_timer = 0
	hazard_count = 0

func idx_of(f) -> int:
	return 0 if fighters[0] == f else 1

## A body for a shadow clone: a fighter the sim moves, but not a player.
func new_shade(i: int):
	var body = Fighter.new(fighters[i].x, fighters[i].face, fighters[i].title, picks[i])
	body.gravity = stage.gravity
	return body

## Player i's clone, if one is out.
func clone_of(i: int):
	for c in clones:
		if c.owner == i:
			return c
	return null

## The body of the clone that fighter f is up against, if one is out.
func shade_against(f):
	var c = clone_of(1 - idx_of(f))
	return c.body if c != null and c.body != f else null

func emit(ev: Dictionary) -> void:
	events.append(ev)

## Advances the game by one tick (1/60 s).
func step(inputs: Array) -> void:
	events.clear()
	tick += 1
	# The rest of the fight waits while two beams collide.
	if not clash.is_empty():
		Clash.tick(self)
		for i in 2:
			fighters[i].held = inputs[i].duplicate()
			latched[i] = {}
		_check_ko()
		return
	# And so does it during a cutscene.
	if not cine.is_empty():
		cine.t += 1
		for i in 2:
			fighters[i].held = inputs[i].duplicate()
			latched[i] = {}
		var marked: bool = cine.get("kind", "") == "kunai"
		if marked:
			Ninja.ambush(self)
		elif cine.get("kind", "") == "eclipse":
			Eclipse.step(self)
		if cine.t >= cine.get("len", Powers.VOLCANO_CUT):
			var i: int = cine.owner
			cine = {}
			if marked:
				# The blow the cutscene showed lands as the fight resumes.
				var p = fighters[i]
				p.hit_done = true
				_apply_hit({"att": i, "face": p.face, "move": p.move, "x": p.x, "y": p.y, "shade": null})
		return
	# Hit-stop: the world holds still. held is NOT updated, so a button pressed
	# during the freeze is still an edge on the first unfrozen tick.
	if freeze > 0:
		freeze -= 1
		# Remember taps made during hit-stop.
		for i in 2:
			for key in ["punch", "kick", "ki", "jump"]:
				if inputs[i].get(key, false):
					latched[i][key] = true
			# In the air the direction picks the move, so it is kept with the tap.
			if fighters[i].y > 0.0 and (inputs[i].get("punch", false) or inputs[i].get("kick", false)):
				latched[i]["left"] = inputs[i].get("left", false)
				latched[i]["right"] = inputs[i].get("right", false)
		return
	var ins: Array = [inputs[0].duplicate(), inputs[1].duplicate()]
	for i in 2:
		ins[i].merge(latched[i], true)
		latched[i] = {}
	if winner != "":
		ins = [no_input(), no_input()]
	for i in 2:
		fighters[i].update(ins[i], fighters[1 - i], self)
	Ninja.step(self)
	if winner == "":
		_resolve_melee()
		Powers.step_world(self)
		Snow.step(self)
		Weapons.step(self)
		Items.step(self)
		Hazards.step(self)
	_pushbox()
	for f in fighters:
		f.x = clampf(f.x, LEFT + MARGIN, WIDTH - MARGIN)
	if winner == "":
		_check_ko()
	if winner == "":
		Clash.check(self)

func _resolve_melee() -> void:
	# Collect hits first so neither player gets priority when both connect.
	var hits := []
	# Each striker: [the player it hits for, its body, true for a shadow clone]
	var strikers := [[0, fighters[0], false], [1, fighters[1], false]]
	for c in clones:
		strikers.append([c.owner, c.body, true])
	for s in strikers:
		var i: int = s[0]
		var p = s[1]
		if p.state != "attack" or p.hit_done:
			continue
		var mv: Dictionary = Moves.MOVES[p.move]
		if p.t != int(mv.startup) and not p.t in mv.get("rehit", []) and not (mv.has("flat") and p.t > int(mv.startup)):
			continue
		p.hit_done = true
		p.vx += p.face * float(mv.lunge)
		# A fighter's swing also hurts the other side's clone, if it reaches.
		var theirs = clone_of(1 - i)
		if not s[2] and theirs != null and _reaches(p, mv, theirs.body):
			Ninja.hurt(self, theirs, int(mv.dmg), p.face * float(mv.kb))
		if _reaches(p, mv, fighters[1 - i]):
			hits.append({"att": i, "face": p.face, "move": p.move, "x": p.x, "y": p.y, "shade": p if s[2] else null})
	for hit in _settle_throws(hits):
		_apply_hit(hit)

## True if p's move, at its contact tick, connects with foe.
func _reaches(p, mv: Dictionary, foe) -> bool:
	var dx: float = (foe.x - p.x) * p.face
	var in_range: bool = dx > -10.0 and dx < float(mv.reach)
	var can_be_hit: bool = not foe.invulnerable()
	if mv.get("throw", false):
		# Only someone free on the ground can be grabbed: no throwing out of stun.
		can_be_hit = can_be_hit and foe.y <= 0.0 and foe.state in ["normal", "squat", "attack", "dash", "power"]
	elif mv.get("air", false):
		# Air attacks need the two fighters at roughly the same height.
		var above: float = p.y - foe.y
		can_be_hit = can_be_hit and above > -80.0 and above < 110.0
	elif mv.low:
		can_be_hit = can_be_hit and foe.y <= 0.0
	else:
		can_be_hit = can_be_hit and foe.y < float(mv.max_h)
	return in_range and can_be_hit

## A strike from the other side beats a throw landing on the same tick; two
## throws cancel out.
func _settle_throws(hits: Array) -> Array:
	var is_throw := func(h): return Moves.MOVES[h.move].get("throw", false)
	var out := hits.filter(func(h): return not is_throw.call(h) or not hits.any(
		func(o): return o.att != h.att and not is_throw.call(o)))
	if out.filter(is_throw).size() < 2:
		return out
	for i in 2:
		fighters[i].shove(-fighters[i].face)
	freeze = maxi(freeze, 6)
	emit({"type": "tech"})
	return out.filter(func(h): return not is_throw.call(h))

func _apply_hit(hit: Dictionary) -> void:
	var i: int = hit.att
	var p = fighters[i]
	var foe = fighters[1 - i]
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
			p.get_parried(dir, self)
		else:
			# A parry is all it takes to dispel a clone.
			for c in clones.filter(func(c): return c.body == shade):
				Ninja.dispel(self, c, true)
			freeze = maxi(freeze, 8)
		var perfect: bool = foe.parry > Fighter.PARRY_TICKS - Fighter.PERFECT_TICKS
		if foe.kit.ki:
			foe.ki = minf(100.0, foe.ki + 10.0 + (Fighter.PERFECT_KI if perfect else 0.0))
		elif perfect and clone_of(1 - i) == null:
			foe.shadow = minf(Ninja.FULL, foe.shadow + Fighter.PERFECT_SHADOW)
		if perfect:
			foe.free_dash = Fighter.FREE_DASH
		foe.parry = 0
		emit({
			"type": "hit", "i": i, "x": impact_x, "y": impact_y, "dir": dir, "move": hit.move,
			"blocked": true, "parried": true, "perfect": perfect, "heavy": false, "combo": p.combo, "clone": shade != null,
		})
		return
	if blocked:
		striker.guarded = true
		foe.hp = maxi(0, foe.hp - int(mv.get("chip", BLOCK_CHIP)))
		foe.vx = dir * float(mv.kb) * (1.0 if mv.has("blast") else 0.6)   # a blast shoves through a guard
		foe.state = "blockstun"
		foe.stun = BLOCKSTUN
		foe.t = 0
		foe.blocking = false
		if shade == null:
			p.combo = 1
			if _builds_temper(p, mv):
				p.ki = minf(100.0, p.ki + KICK_BLOCK_GAIN)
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
			var dmg: int = Air.damage(float(mv.dmg) * power, foe.air_n) + Volt.overload_bonus(p) + Cinder.bonus(p)
			if shade == null:
				foe.air_n += 1
			foe.hp = maxi(0, foe.hp - dmg)
			freeze = maxi(freeze, int(mv.stop))
			spike = foe.air_ticks >= Air.LIMIT or hit.move in Air.SLAMS
			var l = Air.SPIKE if spike else mv.get("juggle", mv.launch)
			if shade == null and not spike:
				Air.register(self, foe, hit.move, striker.use_id)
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
			dmg += Volt.overload_bonus(p) + Cinder.bonus(p)
			foe.take_hit(striker, mv, dmg, self)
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
		foe.count_hit(dir, self)
		_gain(p, foe, mv, shade != null)
		if Volt.is_volt(p) and String(mv.limb).begins_with("f"):
			foe.mark = Volt.MARK_TICKS
		if mv.get("cine", false) and shade == null and foe.hp > 0:
			Eclipse.start(self, i)
	if spike:
		Air.end(foe)
	emit({
		"type": "hit", "i": i, "x": impact_x, "y": impact_y, "dir": dir, "move": hit.move,
		"blocked": blocked, "heavy": mv.launch != null, "combo": p.combo, "clone": shade != null,
	})

## What a landed hit builds: Ki, or for the Ninja shadow, and only its own sword
## earns that. A clone's hit builds nothing for its owner.
func _gain(att, foe, mv: Dictionary = {}, by_clone: bool = false) -> void:
	if foe.air_combo and foe.air_n > Air.GAIN_HITS:
		return
	if by_clone:
		pass
	elif Volt.is_volt(att):
		Volt.landed(att)
	elif att.kit.ki:
		att.ki = minf(100.0, att.ki + (KICK_GAIN if _builds_temper(att, mv) else float(mv.get("temper", att.kit.get("gain", 6.0)))))
	else:
		Ninja.gain(att, mv, self)
	if foe.kit.ki and not Volt.is_volt(foe):
		foe.ki = minf(100.0, foe.ki + 4.0)

## His ordinary kicks build Temper fast. Signature moves do not, or the ones that
## hit several times would pay for themselves.
func _builds_temper(att, mv: Dictionary) -> bool:
	return att.kit.get("kicker", false) and String(mv.get("limb", "")).begins_with("f") and not mv.get("signature", false)

## Damage from a Ki power. chip is the share that gets through a block.
## src and use name the move it came from, for a shot that outlives it.
func power_hit(att, foe, dmg: int, launch: Vector2, chip: float, stop: int = 6, gain: bool = true, src: String = "", use: int = -1) -> void:
	if foe.invulnerable():
		return
	var dir: int = att.face
	if chip > 0.0 and foe.blocking and foe.face == -dir:
		foe.hp = maxi(0, foe.hp - maxi(1, int(dmg * chip)))
		foe.vx = dir * 4.0
		return
	var juggled: bool = (foe.state == "launched" or foe.air_combo) and foe.juggle < 3   # not a throw
	if juggled:
		Air.begin(foe)
	foe.take_hit(att, {"stun": 16, "kb": 5.0, "stop": stop}, dmg, self)
	if att.x == foe.x:
		foe.face = -dir
	if launch != Vector2.ZERO:
		foe.state = "launched"
		foe.vx = dir * launch.x
		foe.vy = launch.y
		foe.y = maxf(foe.y, 1.0)
		foe.bounced = false
	if juggled:
		Air.keep_up(foe, launch != Vector2.ZERO)
		foe.air_n += 1
		Air.register(self, foe, src if src != "" else att.move, use if use >= 0 else att.use_id)
	foe.count_hit(dir, self)
	if gain:
		_gain(att, foe)

func _pushbox() -> void:
	var a = fighters[0]
	var b = fighters[1]
	if a.y >= PUSH_H or b.y >= PUSH_H or a.invulnerable() or b.invulnerable():
		return
	var dx: float = b.x - a.x
	if absf(dx) >= PUSH_DIST:
		return
	var s := 1.0 if dx > 0.0 else -1.0
	if absf(dx) < 0.001:
		s = 1.0 if a.face == 1 else -1.0
	var need: float = PUSH_DIST * s - dx   # signed amount b.x - a.x must grow
	var lo := LEFT + MARGIN
	var hi := WIDTH - MARGIN
	a.x = clampf(a.x - need * 0.5, lo, hi)
	b.x = clampf(b.x + need * 0.5, lo, hi)
	var gap: float = (b.x - a.x) * s
	if gap < PUSH_DIST:
		var rem: float = PUSH_DIST - gap
		if s > 0.0:
			b.x = clampf(b.x + rem, lo, hi)
			a.x = clampf(b.x - PUSH_DIST, lo, hi)
		else:
			b.x = clampf(b.x - rem, lo, hi)
			a.x = clampf(b.x + PUSH_DIST, lo, hi)

func _check_ko() -> void:
	var blue = fighters[0]
	var red = fighters[1]
	if blue.hp > 0 and red.hp > 0:
		return
	if blue.hp <= 0 and red.hp <= 0:
		winner = "Draw"
		emit({"type": "ko", "i": -1})
	elif red.hp <= 0:
		winner = blue.title + " wins"
		emit({"type": "ko", "i": 1})
	else:
		winner = red.title + " wins"
		emit({"type": "ko", "i": 0})
