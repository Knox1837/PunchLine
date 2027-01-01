extends RefCounted
## Where a fighter's look differs from everyone's. The drawing code calls these on
## the look of whoever it is drawing; a fighter overrides only its own touches.
## Drawing only: nothing here may change the fight.

const Anim := preload("res://scripts/anim/anim.gd")

const INK := Color("0a0814")

# --- Colours ---

static func trail_color(tint: Color) -> Color:
	return tint

static func meter_color(_tint: Color) -> Color:
	return Color("ffd23f")

static func ghost_tint(tint: Color) -> Color:
	return tint

## Outline, body and eye colours.
static func palette(_anim, color: Color, alpha: float) -> Dictionary:
	return {"ink": Color(INK, alpha), "color": color, "eye": Color(1, 1, 1, alpha)}

# --- The figure ---

## Behind the figure.
static func under(_game, _p, _anim, _body: Dictionary, _color: Color, _alpha: float) -> void:
	pass

## One limb, drawn once in ink (pass 0) and once in colour.
static func limb(game, _p, _anim, pts: PackedVector2Array, _n: int, pass_no: int, c: Color, _color: Color, _alpha: float, _far: bool) -> void:
	game.draw_polyline(pts, c, 14.0 if pass_no == 0 else 8.0, true)

## Over the limbs and head, before the face.
static func over(_game, _p, _anim, _body: Dictionary, _color: Color, _alpha: float) -> void:
	pass

## What it wears on its head, before the face.
static func head(_game, _p, _anim, _body: Dictionary, _ink: Color, _color: Color, _alpha: float, _turning: bool, _down: bool) -> void:
	pass

## Where its head really is, and how far it is tipped, as [head, tilt].
static func fix_head(_p, head_at: Vector2, tilt: float, _neck: Vector2, _hip: Vector2) -> Array:
	return [head_at, tilt]

# --- The close-up of the Kicker's finisher ---

static func closeup(tint: Color) -> Dictionary:
	return {"color": tint, "edge": INK, "eye": Color.WHITE}

static func closeup_spine(_game, _tint: Color, _spine: Array) -> void:
	pass

## On the head, in life-size coordinates around its middle.
static func closeup_head(_game, _tint: Color) -> void:
	pass

# --- The HUD ---

## The line under its meter. `ready` is false while something more urgent is said.
static func ready_line(_game, _p, _x: float, _tint: Color, _ready: bool) -> void:
	pass

# --- Posing ---

## Once a tick, before it is posed.
static func record(_anim, _p, _sim) -> void:
	pass

## Once a tick, on top of the pose.
static func shape(_anim, _p) -> void:
	pass

## A clip of its own for a move it shares with the others, or "".
static func own_clip(_p) -> String:
	return ""

## A stance by name: a sword changes how a fighter stands and guards.
static func stance(p, id: String) -> Array:
	return Anim.POSES[Anim.ARMED.get(id, id) if p.kit.sword else id]
