extends RefCounted
## The light of a burning fighter, for the additive layer.

const Screen := preload("res://scripts/view/screen.gd")
const CinderFX := Screen.CinderFX
const TINTS := Screen.TINTS
const Sim := Screen.Sim
const Figure := preload("res://scripts/view/figure.gd")


## The light of a burning fighter, for the additive layer.
static func fire_glow(game: Screen) -> void:
	for i in 2:
		var p = game.sim.fighters[i]
		if p.kit.get("heat", false):
			CinderFX.glow(game.glow, p, Figure.skeleton(game, p, game.anims[i]), CinderFX.palette(TINTS[i]), Sim.FLOOR, game.sim.tick)
