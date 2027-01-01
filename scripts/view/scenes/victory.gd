extends RefCounted
## The winner's celebration. It only poses, moves and paints the winner, from a clock
## both online peers share, so they stay in step. Each fighter's part is in its
## own folder's victory.gd.

const Sim := preload("res://scripts/sim/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Hud := preload("res://scripts/view/hud.gd")

const SCENES := {
	"brawler": preload("res://scripts/fighters/brawler/victory.gd"),
	"ninja": preload("res://scripts/fighters/ninja/victory.gd"),
	"volt": preload("res://scripts/fighters/volt/victory.gd"),
	"kicker": preload("res://scripts/fighters/kicker/victory.gd"),
	"cinder": preload("res://scripts/fighters/brawler/victory.gd"),
}

const AT := 210      # ticks after the knockout, once the announcer has had his say

static func time(game) -> int:
	var r = game.rounds
	return r.since_ko - AT if r.champion >= 0 and r.since_ko >= AT else -1


static func step(game) -> void:
	var t := time(game)
	if t < 0:
		return
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	# Look wherever he is: the stage is wider than the screen.
	var scene: GDScript = SCENES[f.kit_id]
	game.cam_zoom = scene.zoom(t)
	var half: float = 450.0 / game.cam_zoom
	game.cam_x = clampf(f.x, Sim.LEFT + half, Sim.WIDTH - half)
	# Whatever he was doing when the match ended, he stops.
	f.state = "normal"
	f.move = ""
	f.vx = 0.0
	f.vy = 0.0
	f.y = 0.0
	scene.pose(game, f, i, t)

static func draw(game) -> void:
	var t := time(game)
	var i: int = game.rounds.champion
	var f = game.sim.fighters[i]
	var tint: Color = game.TINTS[i]
	var at := Vector2(f.x, Sim.FLOOR)
	var shift := Vector2(450.0 - game.cam_x, 0)   # stage to screen
	var scene: GDScript = SCENES[f.kit_id]
	scene.draw(game, f, i, t, at, shift, tint)
	game.draw_set_transform(Vector2.ZERO)
	var bar := 60.0 * smoothstep(0.0, 20.0, float(t))
	game.draw_rect(Rect2(0, 0, 900, bar), Color.BLACK)
	game.draw_rect(Rect2(0, 520 - bar, 900, bar), Color.BLACK)
	var from: int = scene.name_at()
	if t >= from:
		var k := smoothstep(0.0, 14.0, float(t - from))
		var size := 60
		var who: String = Roster.get_kit(f.kit_id).name.to_upper()
		Hud.banner(game, "%s WINS" % who, 140, size, Color(tint, k))
		Hud.banner(game, "%d - %d" % [game.rounds.wins[i], game.rounds.wins[1 - i]], 185, 28, Color(Color("ffd23f"), k))
	if t >= 45 and not game.mobile:
		game._text("R: rematch    Esc: title", 0, 495, 16, Color(1, 1, 1, smoothstep(45.0, 65.0, float(t))), 900)
