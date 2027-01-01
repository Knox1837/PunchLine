extends RefCounted
## Health bars, prompts, round marks and banners.

const Screen := preload("res://scripts/view/screen.gd")
const Sim := Screen.Sim
const TINTS := Screen.TINTS
const Style := Screen.Style
const Ninja := Screen.Ninja
const CinderFX := Screen.CinderFX
const SHADOW := Screen.SHADOW
const Volt := Screen.Volt
const STEEL := Screen.STEEL
const Training := Screen.Training
const Rounds := Screen.Rounds
const Announcer := Screen.Announcer
const Props := preload("res://scripts/view/props.gd")

# [hits needed, letter, word, color]
const RANKS := [
	[2, "D", "Dirty", Color("b8c2d0")],
	[3, "C", "Cruel", Color("7dd0ff")],
	[4, "B", "Brutal", Color("7dff9a")],
	[5, "A", "Anarchic", Color("ffd23f")],
	[7, "S", "Savage", Color("ff9e3d")],
	[10, "SS", "Sadistic", Color("ff5a36")],
	[13, "SSS", "Sensational", Color("ff2d4d")],
]

## What a side's Ki key is called. Online, each player uses Blue's keys.
static func ki_key(game: Screen, i: int) -> String:
	if game.mobile:
		return "KI"
	return game.controls.key_name(0 if game.net.online() else i, "ki")


## Over a juggled fighter's head on a repeated move: the tap that flips out of it.
static func escape_prompt(game: Screen, i: int) -> bool:
	var p = game.sim.fighters[i]
	if p.stale_ttl == 0 or p.hp <= 0 or (i == 1 and (game.use_ai or game.training != null)):
		return false
	var key := "UP" if game.mobile else game.controls.key_name(0 if game.net.online() else i, "jump")
	var at := Vector2(clampf(p.x, Sim.LEFT + 60.0, Sim.WIDTH - 60.0), Sim.FLOOR - p.y - 142.0)
	var lit: float = 0.4 if p.stale_shut else 1.0
	keycap(game, at, key, "LOCKED" if p.stale_shut else "JUMP!", lit, 1.0, 14.0 * key.length())
	return true


## Over a Ninja's head: the key that gets it out of a combo or teleports it to
## its kunai while that is on offer, how long until a Substitution when it is
## not, and an arrow once it has substituted.
static func prompts(game: Screen) -> void:
	if game.training != null and game.training.watch:
		return
	for i in 2:
		var p = game.sim.fighters[i]
		if escape_prompt(game, i) or p.kit.ki or p.hp <= 0:
			continue
		var at := Vector2(clampf(p.x, Sim.LEFT + 60.0, Sim.WIDTH - 60.0), Sim.FLOOR - p.y - 142.0)
		if p.can_warp() and not (i == 1 and game.use_ai):
			keycap(game, at, ki_key(game, i), "TELEPORT!", 1.0, 1.0 + 0.12 * sin(game.sim.tick * 0.6))
		elif game.found[i] > 0:
			var k: float = minf(1.0, game.found[i] / 15.0)
			var point := at + Vector2(0, 16.0 + 3.0 * sin(game.found[i] * 0.4))
			game.draw_colored_polygon(PackedVector2Array([point + Vector2(-10, -15), point + Vector2(10, -15), point]), Color(TINTS[i], k))
		elif i == 1 and game.use_ai:
			continue
		elif p.can_burst():
			keycap(game, at, ki_key(game, i), "SUBSTITUTE!", 1.0, 1.0 + 0.12 * sin(game.sim.tick * 0.6))
		elif p.state in ["hitstun", "launched"] and p.sub_cd > 0:
			keycap(game, at, ki_key(game, i), "%d s" % ceili(p.sub_cd / 60.0), 0.4, 0.8)


## A key to press, with what it does written over it.
static func keycap(game: Screen, at: Vector2, key: String, label: String, lit: float, grow: float, width := 24.0) -> void:
	var size := Vector2(maxf(24.0, width), 24.0)
	var box := Rect2(at - size * 0.5 * grow, size * grow)
	game.draw_rect(box.grow(2.5), Color(Color("0a0814"), lit))
	game.draw_rect(box, Color(1, 1, 1, lit))
	game._text(key, at.x - 40.0, at.y + 7.0 * grow, int(19 * grow), Color(Color("0a0814"), lit), 80)
	game._text(label, at.x - 100.0, at.y - 20.0, 14, Color(1, 1, 1, lit), 200)


static func hud(game: Screen) -> void:
	for i in 2:
		var p = game.sim.fighters[i]
		var x := 510.0 if i == 1 else 20.0
		var color: Color = TINTS[i]
		# Both bars lean toward the middle, like blades drawn against each other.
		var lean := 9.0 if i == 0 else -9.0
		slab(game, x - 7, 15, 384, 44, lean, Color(Style.NIGHT, 0.75))
		slab(game, x, 20, 3.7 * p.max_hp, 20, lean, Color(color, 0.16))
		slab(game, x, 20, 3.7 * p.hp, 20, lean, color)
		slab(game, x, 20, 3.7 * p.hp, 6, lean * 0.3, Color(1, 1, 1, 0.25))
		slant(game, "%s  %s" % [p.title, p.kit.name.to_upper()], x, 13, 13, Style.BONE, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 370)
		var clone = game.sim.clone_of(i)
		var can_cast: bool = not p.kit.ki and p.shadow >= Ninja.FULL and clone == null
		if p.kit.ki:
			slab(game, x, 44, 3.7 * p.ki, 9, lean * 0.45, Color("7df9ff") if p.kit.get("static", false) else (CinderFX.palette(color).mid if p.kit.get("heat", false) else Color("ffd23f")))
		else:
			# The shadow gauge: it flashes once it can buy a clone, and drains
			# with the clone's time while one is out. Under it, the pouch.
			var fill: float = p.shadow if clone == null else Ninja.FULL * clone.life / Ninja.LIFE
			var lit: float = 0.35 + 0.35 * sin(game.sim.tick * 0.3) if can_cast else 0.0
			slab(game, x, 44, 3.7 * fill, 9, lean * 0.45, SHADOW.lightened(lit))
			for n in p.pouch:
				Props.kunai(game, Vector2(x + 20.0 + n * 34.0, 69.0), Vector2.RIGHT, 0.9)
		# The training dummy presses nothing, so it is told nothing.
		var told: bool = game.training == null or (i == 0 and not game.training.watch)
		var urgent: bool = p.can_burst() or p.can_warp()
		var ready: bool = told and not urgent
		if ready and p.kit.ki and not p.kit.get("static", false) and not p.kit.get("kicker", false) and not p.kit.get("heat", false) and p.ki >= 100.0:
			game._text("VOLCANO BEAM READY:  JUMP + KI", x, 74, 13, Color("ff8c1a"), 370)
		if ready and p.kit.get("heat", false) and p.ki >= 100.0:
			game._text("BURNING!  SUPERNOVA:  AWAY + KI", x, 74, 13, CinderFX.palette(color).mid, 370)
		if ready and p.kit.get("kicker", false) and p.ki >= 100.0:
			game._text("ECLIPSE READY:  BLOCK + KI", x, 74, 13, Color("c79bff"), 370)
		if ready and Volt.is_volt(p) and p.ki >= Volt.DROP_COST:
			game._text("THUNDER DROP READY:  AWAY + KI", x, 74, 13, Color("7df9ff"), 370)
		if Volt.overloaded(p):
			game._text("OVERLOAD  %d s" % ceili(p.overload / 60.0), x, 146, 16, Color("7df9ff"), 370)
		if p.overdrive > 0:
			game._text("OVERDRIVE  %d" % ceili(p.overdrive / 60.0), x, 146, 16, Color("ff8c1a"), 370)
		var comboing: bool = p.combo > 1 and game.sim.fighters[1 - i].state in ["hitstun", "launched"]
		# The key by name, unless the CPU is the one holding it.
		var key: String = "KI" if i == 1 and game.use_ai else ki_key(game, i)
		if not told:
			pass
		elif p.can_burst():
			game._text("PRESS KI TO BREAK FREE" if p.kit.ki else "PRESS %s NOW TO SUBSTITUTE" % key, x, 74, 15, Color.WHITE, 370)
		elif p.can_warp():
			game._text("PRESS %s TO TELEPORT" % key, x, 74, 15, Color.WHITE, 370)
		elif p.rasengan > 0:
			game._text("RASENGAN:  PUNCH TO STRIKE", x, 74, 13, Color("8fd4ff"), 370)
		elif p.weapon != "":
			game._text("KUNAI:  PUNCH TO THROW", x, 74, 13, STEEL, 370)
		elif can_cast:
			game._text("SHADOW CLONE:  AWAY + KI", x, 74, 13, SHADOW.lightened(0.4), 370)
		elif not p.kit.ki and not comboing:
			# Substitution: when it can be used, or a bar filling until it can.
			var lit: float = 0.9 if p.sub_cd == 0 else 0.5
			var wait: String = "READY:  %s WHILE BEING HIT" % key if p.sub_cd == 0 else "%d s" % ceili(p.sub_cd / 60.0)
			game._text("SUBSTITUTION  " + wait, x + 85, 74, 12, Color(1, 1, 1, lit), 285)
			game.draw_rect(Rect2(x + 167, 79, 120, 3), Color(1, 1, 1, 0.16))
			game.draw_rect(Rect2(x + 167, 79, 120.0 * (1.0 - p.sub_cd / float(Ninja.SUB_COOLDOWN)), 3), Color(1, 1, 1, lit))
		var notes: Array[String] = []
		if told and not p.kit.ki and p.rasengan == 0 and p.shadow >= Ninja.RASEN_COST:
			notes.append("RASENGAN:  BLOCK + KI")
		if p.warp_cd > 0:
			notes.append("TELEPORT  %d s" % ceili(p.warp_cd / 60.0))
		if not comboing and not notes.is_empty():
			game._text("     ".join(notes), x, 94, 12, Color(1, 1, 1, 0.7), 370)
		if comboing:
			style_rank(game, i, p.combo)
	if not game.mobile:
		slant(game, "Esc: menu", 0, 508, 13, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	if game.training != null:
		training_panel(game)
		return
	slant(game, game.sim.stage.name.to_upper(), 0, 92, 14, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	# The stage's rule is only worth reading as a round begins.
	if game.sim.stage.tip != "" and game.rounds.age < 360:
		game._text(game.sim.stage.tip, 0, 110, 13, Color(1, 1, 1, 0.8), 900)
	round_marks(game)
	announce(game)


## The combo counter, with a letter that climbs as the string does.
static func style_rank(game: Screen, i: int, combo: int) -> void:
	var rank: Array = RANKS[0]
	for step in RANKS:
		if combo >= step[0]:
			rank = step
	var x := 24.0 if i == 0 else 506.0
	var align := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var swell := int(16 * game.pop[i])
	slant(game, rank[1], x, 164, 58 + swell, rank[3], align, 370)
	slant(game, rank[2], x, 186, 19, Style.BONE, align, 370)
	slant(game, "%d HITS" % combo, x, 212, 24 + swell / 2, Style.GOLD, align, 370)


## The training arena's readout, down the left side.
static func training_panel(game: Screen) -> void:
	if game.training.watch:
		slant(game, "CPU vs CPU", 0, 94, 22, Style.RED, HORIZONTAL_ALIGNMENT_CENTER, 900)
		slant(game, "BLUE  %d  -  %d  RED" % game.training.wins, 0, 118, 18, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 900)
		if game.sim.winner != "":
			banner(game, game.sim.winner.to_upper(), 210, 46, Style.BONE)
		return
	slant(game, "TRAINING", 0, 94, 22, Style.RED, HORIZONTAL_ALIGNMENT_CENTER, 900)
	slant(game, "Dummy %s" % Training.MODE_NAMES[game.training.mode].to_lower(), 0, 112, 13, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	slant(game, "COMBO  %d hits   %d damage" % [game.training.hits, game.training.damage], 0, 132, 16, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 900)
	slant(game, "BEST  %d damage" % game.training.best, 0, 150, 13, Style.BONE, HORIZONTAL_ALIGNMENT_CENTER, 900)
	for n in game.training.moves.size():
		var newest: float = 1.0 - (game.training.moves.size() - 1 - n) * 0.12
		slant(game, game.training.moves[n], 24, 240 + n * 20, 15, Color(Style.BONE, newest), HORIZONTAL_ALIGNMENT_LEFT, 200)


## A grid on the floor, so distances can be read.
static func training_floor(game: Screen) -> void:
	var x := Sim.LEFT
	while x <= Sim.WIDTH:
		game.draw_line(Vector2(x, Sim.FLOOR), Vector2(x + (x - game.cam_x) * 0.35, Sim.FLOOR + 80.0), Color(Style.RED, 0.4), 2.0)
		x += 60.0
	for y in [14.0, 38.0, 70.0]:
		game.draw_line(Vector2(Sim.LEFT - 100.0, Sim.FLOOR + y), Vector2(Sim.WIDTH + 100.0, Sim.FLOOR + y), Color(Style.RED, 0.25), 2.0)


## A parallelogram whose top is pushed sideways by lean.
static func slab(game: Screen, x: float, y: float, width: float, height: float, lean: float, color: Color) -> void:
	if width < 1.0:
		return
	game.draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + width + lean, y), Vector2(x + width, y + height), Vector2(x, y + height)]), color)


static func slant(game: Screen, text: String, x: float, y: float, size: int, color: Color, align: HorizontalAlignment, width: float) -> void:
	var font := Style.font()
	game.draw_string_outline(font, Vector2(x, y), text, align, width, size, maxi(4, size / 5), Color(0.04, 0.01, 0.02, 0.85 * color.a))
	game.draw_string(font, Vector2(x, y), text, align, width, size, color)


## Rounds won, at the inner end of each health bar: one pip per round needed.
static func round_marks(game: Screen) -> void:
	for i in 2:
		for n in Rounds.NEEDED:
			var inset := 12.0 + n * 20.0
			var at := Vector2(510.0 + inset if i == 1 else 390.0 - inset, 9.0)
			# The newest pip swells as it is won.
			var fresh: bool = i == game.rounds.taker and n == game.rounds.wins[i] - 1 and game.rounds.since_ko >= 0
			var grow: float = 1.0 + (maxf(0.0, 1.0 - game.rounds.since_ko / 20.0) if fresh else 0.0)
			game.draw_circle(at, 8.0 * grow, Color(0, 0, 0, 0.6))
			if n < game.rounds.wins[i]:
				game.draw_circle(at, 6.0 * grow, TINTS[i])
				game.draw_circle(at, 2.5 * grow, Color.WHITE)
			else:
				game.draw_arc(at, 5.0, 0.0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	game._text(game.rounds.title(), 0, 70, 14, Color("ffd23f"), 900)


## The big words: the round's number, "FIGHT!", and who took it.
static func announce(game: Screen) -> void:
	var gold := Color("ffd23f")
	# The screen says "Perfect" when the announcer does.
	var flawless: bool = game.rounds.perfect and game.rounds.since_ko >= Announcer.PERFECT_AT
	if game.rounds.locked():
		banner(game, game.rounds.title(), 200, 56, gold)
	elif game.sim.winner == "":
		if game.rounds.age < Rounds.SHOUT:
			banner(game, "FIGHT!", 200, 64, Color.WHITE)
	elif game.rounds.champion >= 0:
		var name: String = ["BLUE", "RED"][game.rounds.champion]
		var score := "%d - %d" % [game.rounds.wins[game.rounds.champion], game.rounds.wins[1 - game.rounds.champion]]
		var again := "MENU to play again" if game.mobile else ("R: rematch" if game.net.online() else "R: rematch     Esc: menu")
		banner(game, "%s WINS THE MATCH" % name, 190, 48, TINTS[game.rounds.champion])
		banner(game, score, 232, 30, gold)
		if flawless:
			banner(game, "PERFECT!  FLAWLESS VICTORY", 140, 30, gold)
		banner(game, again, 264, 18, Color.WHITE)
	else:
		banner(game, "PERFECT!" if flawless else "K.O.", 190, 64, gold)
		if game.rounds.taker >= 0:
			var line := "%s takes round %d" % [["Blue", "Red"][game.rounds.taker], game.rounds.number]
			banner(game, "Flawless victory. " + line if flawless else line, 228, 24, TINTS[game.rounds.taker])
		else:
			banner(game, "Draw. The round is fought again", 228, 24, Color.WHITE)


static func banner(game: Screen, text: String, y: float, size: int, color: Color) -> void:
	slant(game, text, 0, y, size, color, HORIZONTAL_ALIGNMENT_CENTER, 900)
