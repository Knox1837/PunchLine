extends "res://scripts/fighters/entrance.gd"
## Cinder borrows the Brawler's moves to come in, without the crater and eyes.

const BrawlerEntrance := preload("res://scripts/fighters/brawler/entrance.gd")

static func pose(game, f, anim, t: int, mark: float, from: float) -> void:
	BrawlerEntrance.pose(game, f, anim, t, mark, from)
