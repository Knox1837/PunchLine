extends "res://scripts/fighters/victory.gd"
## The Brawler's victory: one run of strikes, then his fist in the air.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Anim := preload("res://scripts/anim/anim.gd")

# The Brawler: punch, punch, kick, kick, leaping uppercut in one run, then his fist in the air.
const ONE_TWO := 30
const UPPER := 80
const LAND := 124
const PUMP := 144
# Each strike and the tick it starts: as the one before reaches the end of its hold.
const COMBO := [["jab", ONE_TWO], ["cross", 40], ["roundhouse", 50], ["spin", 64]]


static func celebrate(game, f, anim, t: int) -> void:
	var feet := Vector2(f.x, Sim.FLOOR)
	anim.rot = 0.0
	anim.forced = "idle"
	if t >= ONE_TWO and t < UPPER:
		var n := COMBO.size() - 1
		while t < COMBO[n][1]:
			n -= 1
		var id: String = COMBO[n][0]
		var m: Dictionary = Moves.MOVES[id]
		var at: int = t - COMBO[n][1]
		_strike(f, anim, id, at)
		if at == m.startup:
			var kick: bool = m.limb.begins_with("f")
			var tip: Vector2 = anim.joint(f, Anim.LIMB[m.limb])
			game.impacts.append({"at": tip, "dir": f.face, "blocked": false, "life": 9, "size": 1.4 if kick else 0.8})
			game.shake = 12.0 if kick else 6.0
			SceneKit.sound(game, "heavy" if kick else "punch")
	elif t >= UPPER and t < LAND:
		# The fight's own uppercut, held at full stretch while it carries him up.
		_strike(f, anim, "uppercut", mini(t - UPPER, 10))
		var k := clampf((t - UPPER - 6) / float(LAND - UPPER - 6), 0.0, 1.0)
		f.y = 130.0 * 4.0 * k * (1.0 - k)
		if t == UPPER + 6:
			SceneKit.sound(game, "heavy")
			SceneKit.dust(game, feet, Vector2(0, -1), 14.0)
	elif t >= LAND and t < PUMP:
		anim.forced = "squat" if t < LAND + 8 else "stand"
		if t == LAND:
			SceneKit.slam(game, f.x, 16.0)
			game.flash = 0.0
			SceneKit.sound(game, "ko")
	elif t >= PUMP:
		# Two pumps of the fist, and it stays up.
		anim.forced = "champion" if (t >= PUMP + 10 and t < PUMP + 24) or t >= PUMP + 34 else "pump"
		if t in [PUMP + 10, PUMP + 34]:
			SceneKit.sound(game, "block")


## One of the fight's own attacks, `at` ticks in: its pose and the trail it leaves.
## It flows out of whatever pose he was in when it started.
static func _strike(f, anim, id: String, at: int) -> void:
	if at == 0:
		anim.from = anim.pose.duplicate()
		anim.swing += 1
	anim.pose = Anim.attack_pose(id, at, anim.from)
	f.move = id
	f.t = at
	anim._add_trail(f)
	f.move = ""

static func pose(game, f, i: int, t: int) -> void:
	var foe = game.sim.fighters[1 - i]
	if t < ONE_TWO:
		SceneKit.make_room(f, foe)
	f.face = 1 if foe.x >= f.x else -1
	celebrate(game, f, game.anims[i], t)

## Gold confetti, once he has landed.
static func draw(game, _f, _i: int, t: int, _at: Vector2, _shift: Vector2, tint: Color) -> void:
	if t >= LAND:
		SceneKit.confetti(game, t - LAND, t, tint)

## His name lands with his fist.
static func name_at() -> int:
	return LAND
