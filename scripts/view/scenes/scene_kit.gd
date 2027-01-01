extends RefCounted
## What the entrances and victory scenes share: sounds, dust, stars and stepping about.

const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")

const ROOM := 140.0  # how far off the loser he stands to bow


static func sound(game, cue: String) -> void:
	if game.sfx.is_inside_tree():   # the tests run without speakers
		game.sfx._play(cue)


static func dust(game, at: Vector2, v: Vector2, r: float) -> void:
	game.puffs.append({"at": at, "v": v, "life": 22, "r": r})


static func slam(game, x: float, power: float) -> void:
	game.shake = power
	game.flash = power / 45.0
	var at := Vector2(x, Sim.FLOOR - 4.0)
	game.rings.append({"at": at, "life": 14})
	for n in 14:
		var v := Vector2((n - 6.5) * 1.7, -randf_range(0.5, 3.0))
		game.puffs.append({"at": at, "v": v, "life": 26, "r": 14.0})
		game.sparks.append({"at": at, "v": v * 2.0, "life": 16})


static func star(game, at: Vector2, r: float, color: Color) -> void:
	game.draw_line(at - Vector2(r, 0), at + Vector2(r, 0), color, 2.5, true)
	game.draw_line(at - Vector2(0, r), at + Vector2(0, r), color, 2.5, true)
	game.draw_circle(at, r * 0.18, color)


static func mix(a: Dictionary, b: Dictionary, k: float) -> Dictionary:
	var out := {}
	for key in a:
		out[key] = a[key].lerp(b[key], smoothstep(0.0, 1.0, k))
	return out


## Plays the moves one after another from tick 0, then returns to guard.
static func play_moves(f, t: int, list: Array) -> void:
	f.state = "normal"
	f.move = ""
	for id in list:
		var m: Dictionary = Moves.MOVES[id]
		var length: int = m.startup + m.hold + m.recovery
		if t >= 0 and t < length:
			f.state = "attack"
			f.move = id
			f.t = t
			return
		t -= length


## Gold and his own colour, falling from the moment `since` counts from.
static func confetti(game, since: int, t: int, tint: Color) -> void:
	for n in 60:
		var p := Vector2(fposmod(n * 83.0, 900.0), fposmod(n * 41.0 + since * (2.0 + n % 3), 520.0))
		game.draw_line(p, p + Vector2.from_angle(n + t * 0.2) * 9.0, Color("ffd23f") if n % 3 else tint, 4.0)


## Steps back from the loser, far enough not to be celebrating on top of him.
static func make_room(f, foe) -> void:
	if absf(f.x - foe.x) < ROOM:
		var side := signf(f.x - foe.x) if f.x != foe.x else -float(f.face)
		var spot: float = foe.x + side * ROOM
		if spot < Sim.LEFT + 40.0 or spot > Sim.WIDTH - 40.0:
			spot = foe.x - side * ROOM
		f.x = move_toward(f.x, spot, 5.0)
