extends RefCounted
## The entrance before a match: a black title card, then both fighters come in.
## It poses the real fighters but never steps the sim. _restart() puts them back.
## Each fighter's part is in its own folder's entrance.gd.

const Sim := preload("res://scripts/sim/sim.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Hud := preload("res://scripts/view/hud.gd")
const Feedback := preload("res://scripts/view/feedback.gd")
const Lightning := preload("res://scripts/fighters/volt/lightning.gd")

const ENTRANCES := {
	"brawler": preload("res://scripts/fighters/brawler/entrance.gd"),
	"ninja": preload("res://scripts/fighters/ninja/entrance.gd"),
	"volt": preload("res://scripts/fighters/volt/entrance.gd"),
	"kicker": preload("res://scripts/fighters/kicker/entrance.gd"),
	"cinder": preload("res://scripts/fighters/cinder/entrance.gd"),
}

const CARD := 90      # ticks of black with the names
const ARRIVE := 90    # ticks to reach the mark
const END := 270      # 4.5 s, plus the Ninja's turn if he has to wait for it

## Ticks before the entrance is over.
static func _length(picks: Array) -> int:
	var more := 0
	for id in picks:
		more = maxi(more, maxi(ENTRANCES[id].wait(picks), ENTRANCES[id].extra_ticks()))
	return END + more


static func step(game) -> void:
	game.walkin += 1
	if game.walkin >= _length(game.sim.picks):
		game._restart()   # ends the entrance; "ROUND 1" follows
		return
	var sim = game.sim
	sim.tick += 1
	sim.events.clear()
	var t: int = game.walkin - CARD
	if t >= 0:
		for i in 2:
			_pose(game, i, t)
	for i in 2:
		game.anims[i].update(sim.fighters[i], sim)
	Feedback.effects(game)
	Lightning.volt_effects(game)
	game.cam_zoom = 1.0   # hold the camera still, so "offstage" stays offstage
	game.cam_x = 450.0
	game.sfx.update(sim)
	game.queue_redraw()

static func _pose(game, i: int, t: int) -> void:
	var f = game.sim.fighters[i]
	var mark: float = [300.0, 600.0][i]
	var from: float = [-70.0, 970.0][i]
	var anim = game.anims[i]
	anim.forced = ""
	f.vx = 0.0
	ENTRANCES[f.kit_id].pose(game, f, anim, t, mark, from)

## Streaks, craters, blades and leaves. The camera is at rest, so these are
## drawn straight in stage coordinates.
static func _flourishes(game, t: int) -> void:
	var picks: Array = game.sim.picks
	var kinds: Array = [picks[0]] if picks[0] == picks[1] else picks
	for id in kinds:
		ENTRANCES[id].under(game, t)
	for i in 2:
		ENTRANCES[picks[i]].side(game, i, t)
	for id in kinds:
		ENTRANCES[id].over(game, t)


static func draw(game) -> void:
	var t: int = game.walkin
	# Solid black for the card, then it lifts.
	var dark := 1.0 if t < CARD else 1.0 - (t - CARD) / 25.0
	if t >= CARD:
		_flourishes(game, t - CARD)
	if dark > 0.0:
		game.draw_rect(Rect2(0, 0, 900, 520), Color(0, 0, 0, dark))
	if t < CARD:
		var k := smoothstep(0.0, 18.0, float(t))
		var names: Array = game.sim.picks.map(func(id): return Roster.get_kit(id).name.to_upper())
		Hud.banner(game, names[0], 200, 60, Color(game.TINTS[0], k))
		Hud.banner(game, "VS", 262, 30, Color(Color("ffd23f"), smoothstep(20.0, 35.0, float(t))))
		Hud.banner(game, names[1], 330, 60, Color(game.TINTS[1], k))
	else:
		# Cinema bars while they make their entrance.
		game.draw_rect(Rect2(0, 0, 900, 50), Color.BLACK)
		game.draw_rect(Rect2(0, 470, 900, 50), Color.BLACK)
	if not game.mobile:
		game._text("Enter: skip", 0, 505, 13, Color(1, 1, 1, 0.6), 900)
