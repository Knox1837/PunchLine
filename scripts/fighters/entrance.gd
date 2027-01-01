extends RefCounted
## What a fighter's entrance builds on. `t` counts from when the names' card
## starts to lift. A fighter overrides what it uses.

## Places and poses the fighter, who comes from `from` to stand at `mark`.
static func pose(_game, _f, anim, _t: int, _mark: float, _from: float) -> void:
	anim.forced = "stand"

## Drawn once, under both fighters' own flourishes.
static func under(_game, _t: int) -> void:
	pass

## Drawn for each side this fighter is on.
static func side(_game, _i: int, _t: int) -> void:
	pass

## Drawn once, over everything.
static func over(_game, _t: int) -> void:
	pass

## Ticks it holds back so the other fighter can finish first.
static func wait(_picks: Array) -> int:
	return 0

## Ticks its entrance runs past the usual end.
static func extra_ticks() -> int:
	return 0
