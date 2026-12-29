extends RefCounted
## Game rules only: no drawing, keyboard or network code.
## Deterministic: fixed 60 ticks per second, no randomness.
## Coordinates: x is stage position, y is height above the floor (0 = grounded);
## the floor line sits at screen y = FLOOR.

const WIDTH := 900.0
const FLOOR := 420.0
const GRAVITY := 0.7
const Moves := preload("res://scripts/sim/moves.gd")
const Fighter := preload("res://scripts/sim/fighter.gd")

const PUSH_DIST := 32.0
const PUSH_H := 40.0
const MARGIN := 25.0
const BLOCK_CHIP := 1
const BLOCKSTUN := 10

var fighters: Array = []
var freeze := 0
var winner := ""
var events: Array[Dictionary] = []
var tick := 0

func _init() -> void:
	reset()

static func no_input() -> Dictionary:
	return {"left": false, "right": false, "jump": false, "block": false, "punch": false, "kick": false, "ki": false}

func reset() -> void:
	fighters = [Fighter.new(300.0, 1, "Blue"), Fighter.new(600.0, -1, "Red")]
	freeze = 0
	winner = ""
	events = []
	tick = 0

func idx_of(f) -> int:
	return 0 if fighters[0] == f else 1

func emit(ev: Dictionary) -> void:
	events.append(ev)

## Advances the game by one tick (1/60 s).
func step(inputs: Array) -> void:
	events.clear()
	tick += 1
	# Hit-stop: the world holds still. held is NOT updated, so a button pressed
	# during the freeze is still an edge on the first unfrozen tick.
	if freeze > 0:
		freeze -= 1
		return
	var ins: Array = inputs
	if winner != "":
		ins = [no_input(), no_input()]
	for i in 2:
		fighters[i].update(ins[i], fighters[1 - i], self)
	if winner == "":
		_resolve_melee()
	_pushbox()
	for f in fighters:
		f.x = clampf(f.x, MARGIN, WIDTH - MARGIN)
	if winner == "":
		_check_ko()

func _resolve_melee() -> void:
	# Collect hits first so neither player gets priority when both connect.
	var hits := []
	for i in 2:
		var p = fighters[i]
		var foe = fighters[1 - i]
		if p.state != "attack" or p.hit_done:
			continue
		var mv: Dictionary = Moves.MOVES[p.move]
		if p.t != int(mv.startup):
			continue
		p.hit_done = true
		p.vx += p.face * float(mv.lunge)
		var dx: float = (foe.x - p.x) * p.face
		if dx > -10.0 and dx < float(mv.reach) and foe.y < float(mv.max_h) and not foe.invulnerable():
			hits.append({"att": i, "face": p.face, "move": p.move, "x": p.x, "y": p.y})
	for hit in hits:
		_apply_hit(hit)

func _apply_hit(hit: Dictionary) -> void:
	var i: int = hit.att
	var p = fighters[i]
	var foe = fighters[1 - i]
	var mv: Dictionary = Moves.MOVES[hit.move]
	var dir: int = hit.face
	var blocked: bool = foe.blocking and foe.face == -dir
	var impact_x: float = hit.x + dir * float(mv.reach) * 0.7
	var impact_y: float = foe.y + 70.0
	if blocked:
		foe.hp = maxi(0, foe.hp - BLOCK_CHIP)
		foe.vx = dir * float(mv.kb) * 0.6
		foe.state = "blockstun"
		foe.stun = BLOCKSTUN
		foe.t = 0
		foe.blocking = false
	else:
		foe.take_hit(p, mv, int(mv.dmg), self)
	emit({
		"type": "hit", "i": i, "x": impact_x, "y": impact_y, "dir": dir, "move": hit.move,
		"blocked": blocked, "heavy": mv.launch != null, "combo": p.combo,
	})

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
	var lo := MARGIN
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
