extends "res://scripts/fighters/look.gd"

const CinderFX := preload("res://scripts/fighters/cinder/fx.gd")
const Sim := preload("res://scripts/sim/sim.gd")

static func trail_color(tint: Color) -> Color:
	return CinderFX.palette(tint).mid

static func meter_color(tint: Color) -> Color:
	return CinderFX.palette(tint).mid

static func ghost_tint(tint: Color) -> Color:
	return CinderFX.palette(tint).mid

## It burns, except as a silhouette.
static func palette(anim, color: Color, alpha: float) -> Dictionary:
	if anim.silhouette:
		return super(anim, color, alpha)
	var fire: Dictionary = CinderFX.palette(color)
	return {"ink": Color(fire.outer, alpha), "color": Color(fire.coal, alpha), "eye": Color(fire.coal, alpha)}

static func under(game, p, anim, body: Dictionary, color: Color, alpha: float) -> void:
	if not anim.silhouette:
		CinderFX.behind(game, p, body, anim.wake, CinderFX.palette(color), Sim.FLOOR, game.sim.tick, alpha)

static func over(game, p, anim, body: Dictionary, color: Color, alpha: float) -> void:
	if anim.silhouette:
		return
	var fire: Dictionary = CinderFX.palette(color)
	CinderFX.cracks(game, p, body, fire, game.sim.tick, alpha)
	CinderFX.head(game, body.head, fire, alpha)

static func closeup(tint: Color) -> Dictionary:
	var fire: Dictionary = CinderFX.palette(tint)
	return {"color": fire.coal, "edge": fire.outer, "eye": fire.coal}

static func closeup_spine(game, tint: Color, spine: Array) -> void:
	var fire: Dictionary = CinderFX.palette(tint)
	game.draw_polyline(PackedVector2Array(spine), fire.mid, 22.0, true)
	game.draw_polyline(PackedVector2Array(spine), fire.core, 8.0, true)

static func closeup_head(game, tint: Color) -> void:
	CinderFX.head(game, Vector2.ZERO, CinderFX.palette(tint), 1.0)

static func ready_line(game, p, x: float, tint: Color, ready: bool) -> void:
	if ready and p.ki >= 100.0:
		game._text("BURNING!  SUPERNOVA:  AWAY + KI", x, 74, 13, CinderFX.palette(tint).mid, 370)

## Where its joints have just been, for the flames to trail from.
static func record(anim, p, _sim) -> void:
	anim.wake.push_front([anim.joint(p, 0), anim.joint(p, 4), anim.joint(p, 6), anim.joint(p, 8), anim.joint(p, 10)])
	if anim.wake.size() > 7:
		anim.wake.pop_back()
