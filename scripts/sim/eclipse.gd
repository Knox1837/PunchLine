extends RefCounted
## The Kicker's finisher once its first kick lands: a cutscene (drawn by
## view/eclipse_cut.gd) of kicks from every side, ending in a one-inch punch.

const Air := preload("res://scripts/sim/air.gd")

const LEN := 297
const FLURRY := 40    # the first kick of the flurry is due just after this
const BEATS := [46, 60, 72, 83, 93, 102, 110, 117, 123, 128]
const TOTALITY := 136 # the sun is covered and everything stops
const CLOSE := 184    # in close on the hand
const HEARTS := [204, 220]
const PUNCH := 228
const SNAP := 7       # ticks of the punch itself, before the flash
const BEAT_DMG := 1
const PUNCH_DMG := 14

static func start(sim, i: int) -> void:
	var f = sim.fighters[i]
	var foe = sim.fighters[1 - i]
	var x: float = clampf(foe.x - f.face * 25.0, f.LEFT + f.MARGIN + 70.0, f.WIDTH - f.MARGIN - 70.0)
	sim.cine = {"t": 0, "owner": i, "kind": "eclipse", "len": LEN, "x": x}
	sim.freeze = 0

static func step(sim) -> void:
	var c: Dictionary = sim.cine
	var t: int = c.t
	var i: int = c.owner
	var f = sim.fighters[i]
	var foe = sim.fighters[1 - i]

	# Both are off the stage while the cutscene has the screen.
	f.state = "air"
	f.move = ""
	f.x = c.x
	f.y = 120.0
	f.vx = 0.0
	f.vy = 0.0
	f.hit_done = true
	foe.state = "launched"
	foe.move = ""
	foe.x = c.x + f.face * 60.0
	foe.y = 120.0
	foe.vx = 0.0
	foe.vy = 1.0
	foe.face = -f.face
	foe.blocking = false
	foe.knocked_away = true   # no breaking out of a finisher

	if t == 1:
		sim.emit({"type": "eclipse_rise", "i": i})
	elif t in BEATS:
		_hurt(sim, i, BEAT_DMG, "eclipse_hit")
	elif t in HEARTS:
		sim.emit({"type": "eclipse_beat", "i": i})
	elif t == PUNCH:
		_hurt(sim, i, PUNCH_DMG, "eclipse_punch_hit")

	if t >= LEN:
		_release(f, foe, c.x)

static func _hurt(sim, i: int, dmg: int, event: String) -> void:
	var foe = sim.fighters[1 - i]
	foe.hp = maxi(0, foe.hp - dmg)
	sim.fighters[i].combo += 1
	sim.emit({"type": event, "i": i})

## Back on the stage: him still holding the punch, them flying from it.
static func _release(f, foe, x: float) -> void:
	f.x = x - f.face * 30.0
	f.y = 0.0
	f.state = "attack"
	f.move = "eclipse_punch"
	f.t = 1
	foe.x = x + f.face * 40.0
	foe.y = 60.0
	foe.vx = f.face * 14.0
	foe.vy = 7.0
	foe.t = 0
	foe.juggle = 3   # nothing follows a finisher
	Air.end(foe)
	foe.bounced = false
	foe.no_recover = true
