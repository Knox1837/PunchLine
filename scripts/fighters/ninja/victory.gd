extends "res://scripts/fighters/victory.gd"
## The Ninja's victory: flick the blade clean, sheathe it, bow to the loser.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Data := preload("res://scripts/anim/anim_data.gd")

# The Ninja: flick the blade clean, sheathe it, then bow to the loser.
const FLICK := 34
const DRAW_BACK := 66
const SLIDE := 88
const CLICK := 138
const TURN := 160
const BOW := 176
const RISE := 262


static func celebrate(game, f, foe, anim, t: int) -> void:
	if t < FLICK:
		SceneKit.make_room(f, foe)
	f.face = 1 if foe.x >= f.x else -1

	var pose := "crouch"
	if t >= BOW and t < RISE:
		pose = "bow"
	elif t >= TURN:
		pose = "attention"
	elif t >= SLIDE:
		pose = "noto_in"
	elif t >= DRAW_BACK:
		pose = "noto_out"
	elif t >= FLICK + 14:
		pose = "flick_low"
	elif t >= FLICK:
		pose = "flick_high"
	elif t >= 20:
		pose = "ready"
	anim.forced = pose

	if t >= FLICK and t < FLICK + 14:
		_blade(anim, lerpf(Anim.GUARD, -150.0, smoothstep(0.0, 10.0, t - FLICK)))
	elif t >= FLICK + 14 and t < DRAW_BACK:
		_blade(anim, lerpf(-150.0, 42.0, clampf((t - FLICK - 14) / 4.0, 0.0, 1.0)))
	elif t >= DRAW_BACK and t < CLICK:
		# Back over the shoulder, to lie along the scabbard.
		_blade(anim, lerpf(42.0, -185.0, smoothstep(0.0, float(SLIDE - DRAW_BACK), t - DRAW_BACK)))
		anim.scabbard = clampf((t - DRAW_BACK) / 10.0, 0.0, 1.0)
		if t >= SLIDE:
			# The hand rides the blade home, slow at the last.
			var k := 1.0 - pow(1.0 - (t - SLIDE) / float(CLICK - SLIDE), 2.0)
			anim.pose = Anim.blend(Data.POSES.noto_out, Data.POSES.noto_in, k)
	anim.stowed = t >= CLICK
	if t >= CLICK:
		anim.scabbard = 1.0
		anim.grip = 0.0
	# The head goes down with the back, and comes up with it.
	anim.bow = lerpf(anim.bow, 0.75 if pose == "bow" else 0.0, 0.14)
	if pose == "bow" or (t >= RISE and t < RISE + 30):
		anim.pose = Anim.blend(Data.POSES.attention, Data.POSES.bow, anim.bow / 0.75)

	if t == FLICK + 14:
		SceneKit.sound(game, "blade")
	if t == SLIDE:
		SceneKit.sound(game, "swish")
	if t == CLICK:
		SceneKit.sound(game, "block")


## Holds the blade at `deg`, with the second hand left free of the hilt. Set outright:
## the pose's own resting angle would otherwise drag it back every tick.
static func _blade(anim, deg: float) -> void:
	anim.blade = deg
	anim.flat = 0.0
	anim.grip = 0.0


## The arc of the flick, and the glint as the guard meets the scabbard.
static func _ninja_shine(game, f, at: Vector2, t: int) -> void:
	var face := float(f.face)
	var swing := t - FLICK - 14
	if swing >= 0 and swing < 12:
		var fade := 1.0 - swing / 12.0
		var from := -2.2 if face > 0.0 else PI + 2.2
		var to := 0.75 if face > 0.0 else PI - 0.75
		game.draw_arc(at + Vector2(face * 12.0, -76), 66.0, from, to, 24, Color(1, 1, 1, fade), 7.0 * fade + 1.0)
	if t >= CLICK and t < CLICK + 16:
		var g := at + Vector2(face * 8.0, -57)
		var size := 30.0 * sin((t - CLICK) / 16.0 * PI)
		game.draw_line(g - Vector2(size, 0), g + Vector2(size, 0), Color.WHITE, 2.5)
		game.draw_line(g - Vector2(0, size), g + Vector2(0, size), Color.WHITE, 2.5)

static func pose(game, f, i: int, t: int) -> void:
	celebrate(game, f, game.sim.fighters[1 - i], game.anims[i], t)

## Black feathers drift down.
static func draw(game, f, _i: int, t: int, at: Vector2, shift: Vector2, _tint: Color) -> void:
	for n in 40:
		var p := Vector2(fposmod(n * 97.0 + sin(t * 0.03 + n) * 30.0, 900.0), 60.0 + fposmod(n * 53.0 + t * 1.3, 390.0))
		var way := Vector2.from_angle(n + sin(t * 0.05 + n)) * 9.0
		game.draw_line(p - way, p + way, Color(0.02, 0.0, 0.05, 0.9), 5.0)
	game.draw_set_transform(shift)
	_ninja_shine(game, f, at, t)

static func name_at() -> int:
	return 45
