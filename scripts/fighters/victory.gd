extends RefCounted
## What a fighter's victory scene builds on. `t` counts from when it starts.

## Poses and moves the winner, player i.
static func pose(_game, _f, _i: int, _t: int) -> void:
	pass

## What is painted round it. `at` is its feet and `shift` takes the stage to the screen.
static func draw(_game, _f, _i: int, _t: int, _at: Vector2, _shift: Vector2, _tint: Color) -> void:
	pass

## How close the camera comes.
static func zoom(_t: int) -> float:
	return 1.0

## When "X WINS" appears.
static func name_at() -> int:
	return 0
