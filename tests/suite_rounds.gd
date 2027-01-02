extends RefCounted
## Best of three.

const H := preload("res://tests/helpers.gd")
const Rounds := preload("res://scripts/sim/rounds.gd")
const Main := preload("res://scripts/main.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")
const Announcer := preload("res://scripts/audio/announcer.gd")

## Sound players only exist inside a running scene.
class Quiet extends Sfx:
	func update(_sim) -> void:
		pass

## Steps the match until a new round is due, or n ticks pass.
static func _run(sim, rounds, n: int) -> bool:
	for i in n:
		sim.step([Sim.no_input(), Sim.no_input()])
		if rounds.step(sim):
			return true
	return false

## Fights one round to a finish in which the given sides are knocked out.
static func _knock_out(rounds, losers: Array) -> Array:
	var sim = Sim.new()
	_run(sim, rounds, Rounds.INTRO)
	for i in losers:
		sim.fighters[i].hp = 0
	var more := _run(sim, rounds, Rounds.BREAK_PERFECT + 10)
	return [sim, more]

func test_best_of_three(t) -> void:
	var rounds = Rounds.new()
	t.check("a round opens locked", rounds.locked(), true)
	t.check("first to be announced", rounds.title(), "ROUND 1")
	t.check("then another round follows", _knock_out(rounds, [1])[1], true)
	t.check("Blue has one", rounds.wins, [1, 0])
	t.check("one knockout counts once", rounds.number, 2)
	_knock_out(rounds, [0])
	t.check("level at one each", rounds.title(), "FINAL ROUND")
	t.check("the decider ends it", _knock_out(rounds, [0])[1], false)
	t.check("Red takes the match", [rounds.champion, rounds.wins], [1, [1, 2]])

func test_drawn_round(t) -> void:
	var rounds = Rounds.new()
	t.check("a double knockout is replayed", _knock_out(rounds, [0, 1])[1], true)
	t.check("and scores nothing", [rounds.number, rounds.wins], [1, [0, 0]])

func test_perfect(t) -> void:
	var rounds = Rounds.new()
	_knock_out(rounds, [1])
	var sim = Sim.new()
	rounds = Rounds.new()
	_run(sim, rounds, Rounds.INTRO)
	sim.fighters[1].hp = 0
	_run(sim, rounds, 1)
	t.check("an untouched winner is perfect", rounds.perfect, true)
	sim = Sim.new()
	rounds = Rounds.new()
	_run(sim, rounds, Rounds.INTRO)
	sim.fighters[0].hp = 50
	_run(sim, rounds, 1)
	sim.fighters[0].hp = sim.fighters[0].max_hp
	sim.fighters[1].hp = 0
	_run(sim, rounds, 1)
	t.check("healing back does not make it perfect", rounds.perfect, false)

func test_announcer_cues(t) -> void:
	var rounds = Rounds.new()
	var sim = Sim.new()
	var said: Array = []
	for i in Rounds.INTRO + 100:
		if i == Rounds.INTRO + 10:
			sim.fighters[1].hp = 0
		sim.step([Sim.no_input(), Sim.no_input()])
		rounds.step(sim)
		var line: String = Announcer.cue(rounds)
		if line != "":
			said.append(line)
	t.check("each line is called once", said, ["round_1", "fight", "ko", "perfect"])

## A longer recording would be cut off by the next line.
func test_clips_fit(t) -> void:
	var length := func(line: String) -> float:
		return load(Announcer.DIR + line + ".ogg").get_length()
	for line in ["round_1", "round_2", "final_round"]:
		t.check(line + " ends before FIGHT", length.call(line) < Rounds.INTRO / 60.0, true)
	# The knockout's first 30 ticks run at a third of the speed.
	var perfect_at := Announcer.PERFECT_AT * 3 / 60.0
	t.check("K.O. ends before Perfect", length.call("ko") < perfect_at, true)
	var next_round := perfect_at + (Rounds.BREAK_PERFECT - Announcer.PERFECT_AT) / 60.0
	t.check("Perfect ends before the next round", perfect_at + length.call("perfect") < next_round, true)

func test_stage_timers_wait(t) -> void:
	var rounds = Rounds.new()
	var sim = Sim.new("volcano")
	_run(sim, rounds, Rounds.INTRO)
	t.check("geysers count from FIGHT", sim.hazard_timer, 0)

func test_rounds_in_game(t) -> void:
	var game = Main.new()
	game.sfx.free()
	game.sfx = Quiet.new()
	game.net.panel = PanelContainer.new()
	game.net.panel.visible = false
	game.start_match("moon", ["ninja", "brawler"])
	for i in Rounds.INTRO:
		game.tick([H.inp(["right"]), H.inp([])])
	t.check("nobody moves during the announcement", game.sim.fighters[0].x, 300.0)
	game.sim.fighters[1].hp = 0
	for i in Rounds.BREAK_PERFECT + 10:
		game.tick()
		if game.rounds.number == 2:
			break
	t.check("the next round refills health", [game.sim.fighters[0].hp, game.sim.fighters[1].hp], [90, 100])
	t.check("on the same stage, keeping the score", [game.sim.stage_id, game.rounds.wins], ["moon", [1, 0]])
	game.command(KEY_R)
	t.check("restart clears the score", [game.rounds.number, game.rounds.wins], [1, [0, 0]])
	game.command(KEY_ESCAPE)
	t.check("Esc pauses the match", [game.paused, game.on_title], [true, false])
	game.show_title()
	game.command(KEY_N)
	game.command(KEY_D)
	t.check("which picks stage and fighter", [game.sim.stage_id, game.sim.picks[0]], ["ice", "volt"])
	game.command(KEY_ENTER)
	t.check("and Enter starts the match", [game.on_title, game.sim.fighters[0].x], [false, 300.0])
	game.show_title()
	game.start_fight()
	for i in 600:
		if game.walkin < 0:
			break
		game._physics_process(0.0)
	t.check("the entrance ends with both on their marks", [game.walkin, game.sim.fighters[0].x, game.sim.fighters[1].x], [-1, 300.0, 600.0])
	game.rounds.champion = 0
	game.rounds.since_ko = 300
	game.Victory.step(game)
	t.check("the champion celebrates", game.anims[0].forced != "", true)
	# A knockout against the wall: stop the Ninja and the Brawler, and keep them in view.
	for kit in ["ninja", "brawler"]:
		game.sim.picks = [kit, "brawler"]
		game._restart()
		var winner = game.sim.fighters[0]
		winner.x = 1175.0
		game.sim.fighters[1].x = 1170.0
		game.rounds.champion = 0
		for n in 320:
			game.rounds.since_ko = game.Victory.AT + n
			game.Victory.step(game)
		t.check(kit + " stays on screen at the wall", absf(winner.x - game.cam_x) <= 450.0, true)
		t.check(kit + " stands clear of the loser", absf(winner.x - game.sim.fighters[1].x) >= 130.0, true)
		if kit == "ninja":
			t.check("the Ninja ends with his blade sheathed", game.anims[0].stowed, true)
	game._restart()
	t.check("and a rematch ends it", [game.Victory.time(game), game.anims[0].forced], [-1, ""])
	for node in [game.glow, game.voice, game.sfx, game.net.panel, game.net, game]:
		node.free()
