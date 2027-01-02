extends "res://scripts/fighters/victory.gd"
## Volt's victory: lightning strikes him again and again.

const SceneKit := preload("res://scripts/view/scenes/scene_kit.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")
const Sim := preload("res://scripts/sim/sim.gd")


static func celebrate(game, f, anim, t: int) -> void:
	anim.forced = "crouch" if t < 25 else "raise_high"
	if t >= 30 and t % 40 == 30:
		Lightning.zap(game, "strike", Vector2(f.x, Sim.FLOOR), Vector2(f.x, Sim.FLOOR), 24)
		game.shake = 12.0
		game.flash = 0.35
		SceneKit.sound(game, "thunder")

static func pose(game, f, i: int, t: int) -> void:
	celebrate(game, f, game.anims[i], t)

## A ring of sparks circles him.
static func draw(game, _f, _i: int, t: int, at: Vector2, shift: Vector2, _tint: Color) -> void:
	game.draw_set_transform(shift)
	for n in 10:
		var a := t * 0.12 + n * TAU / 10.0
		var p := at + Vector2(cos(a) * 62.0, -60.0 + sin(a) * 20.0)
		game.draw_line(p, p + Vector2.from_angle(a * 3.0) * 14.0, Color("bff0ff"), 3.0)

static func name_at() -> int:
	return 45
