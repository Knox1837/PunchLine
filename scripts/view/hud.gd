extends "res://scripts/view/powers.gd"
## Health bars, prompts, round marks and banners.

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
func _ki_key(i: int) -> String:
	if mobile:
		return "KI"
	return controls.key_name(0 if net.online() else i, "ki")

## Over a juggled fighter's head on a repeated move: the tap that flips out of it.
func _escape_prompt(i: int) -> bool:
	var p = sim.fighters[i]
	if p.stale_ttl == 0 or p.hp <= 0 or (i == 1 and (use_ai or training != null)):
		return false
	var key := "UP" if mobile else controls.key_name(0 if net.online() else i, "jump")
	var at := Vector2(clampf(p.x, Sim.LEFT + 60.0, Sim.WIDTH - 60.0), Sim.FLOOR - p.y - 142.0)
	var lit: float = 0.4 if p.stale_shut else 1.0
	_keycap(at, key, "LOCKED" if p.stale_shut else "JUMP!", lit, 1.0, 14.0 * key.length())
	return true

## Over a Ninja's head: the key that gets it out of a combo or teleports it to
## its kunai while that is on offer, how long until a Substitution when it is
## not, and an arrow once it has substituted.
func _prompts() -> void:
	if training != null and training.watch:
		return
	for i in 2:
		var p = sim.fighters[i]
		if _escape_prompt(i) or p.kit.ki or p.hp <= 0:
			continue
		var at := Vector2(clampf(p.x, Sim.LEFT + 60.0, Sim.WIDTH - 60.0), Sim.FLOOR - p.y - 142.0)
		if p.can_warp() and not (i == 1 and use_ai):
			_keycap(at, _ki_key(i), "TELEPORT!", 1.0, 1.0 + 0.12 * sin(sim.tick * 0.6))
		elif found[i] > 0:
			var k: float = minf(1.0, found[i] / 15.0)
			var point := at + Vector2(0, 16.0 + 3.0 * sin(found[i] * 0.4))
			draw_colored_polygon(PackedVector2Array([point + Vector2(-10, -15), point + Vector2(10, -15), point]), Color(TINTS[i], k))
		elif i == 1 and use_ai:
			continue
		elif p.can_burst():
			_keycap(at, _ki_key(i), "SUBSTITUTE!", 1.0, 1.0 + 0.12 * sin(sim.tick * 0.6))
		elif p.state in ["hitstun", "launched"] and p.sub_cd > 0:
			_keycap(at, _ki_key(i), "%d s" % ceili(p.sub_cd / 60.0), 0.4, 0.8)

## A key to press, with what it does written over it.
func _keycap(at: Vector2, key: String, label: String, lit: float, grow: float, width := 24.0) -> void:
	var size := Vector2(maxf(24.0, width), 24.0)
	var box := Rect2(at - size * 0.5 * grow, size * grow)
	draw_rect(box.grow(2.5), Color(Color("0a0814"), lit))
	draw_rect(box, Color(1, 1, 1, lit))
	_text(key, at.x - 40.0, at.y + 7.0 * grow, int(19 * grow), Color(Color("0a0814"), lit), 80)
	_text(label, at.x - 100.0, at.y - 20.0, 14, Color(1, 1, 1, lit), 200)

func _hud() -> void:
	for i in 2:
		var p = sim.fighters[i]
		var x := 510.0 if i == 1 else 20.0
		var color: Color = TINTS[i]
		# Both bars lean toward the middle, like blades drawn against each other.
		var lean := 9.0 if i == 0 else -9.0
		_slab(x - 7, 15, 384, 44, lean, Color(Style.NIGHT, 0.75))
		_slab(x, 20, 3.7 * p.max_hp, 20, lean, Color(color, 0.16))
		_slab(x, 20, 3.7 * p.hp, 20, lean, color)
		_slab(x, 20, 3.7 * p.hp, 6, lean * 0.3, Color(1, 1, 1, 0.25))
		_slant("%s  %s" % [p.title, p.kit.name.to_upper()], x, 13, 13, Style.BONE, HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT, 370)
		var clone = sim.clone_of(i)
		var can_cast: bool = not p.kit.ki and p.shadow >= Ninja.FULL and clone == null
		if p.kit.ki:
			_slab(x, 44, 3.7 * p.ki, 9, lean * 0.45, Color("7df9ff") if p.kit.get("static", false) else (CinderFX.palette(color).mid if p.kit.get("heat", false) else Color("ffd23f")))
		else:
			# The shadow gauge: it flashes once it can buy a clone, and drains
			# with the clone's time while one is out. Under it, the pouch.
			var fill: float = p.shadow if clone == null else Ninja.FULL * clone.life / Ninja.LIFE
			var lit: float = 0.35 + 0.35 * sin(sim.tick * 0.3) if can_cast else 0.0
			_slab(x, 44, 3.7 * fill, 9, lean * 0.45, SHADOW.lightened(lit))
			for n in p.pouch:
				_kunai(Vector2(x + 20.0 + n * 34.0, 69.0), Vector2.RIGHT, 0.9)
		# The training dummy presses nothing, so it is told nothing.
		var told: bool = training == null or (i == 0 and not training.watch)
		var urgent: bool = p.can_burst() or p.can_warp()
		var ready: bool = told and not urgent
		if ready and p.kit.ki and not p.kit.get("static", false) and not p.kit.get("kicker", false) and not p.kit.get("heat", false) and p.ki >= 100.0:
			_text("VOLCANO BEAM READY:  JUMP + KI", x, 74, 13, Color("ff8c1a"), 370)
		if ready and p.kit.get("heat", false) and p.ki >= 100.0:
			_text("BURNING!  SUPERNOVA:  AWAY + KI", x, 74, 13, CinderFX.palette(color).mid, 370)
		if ready and p.kit.get("kicker", false) and p.ki >= 100.0:
			_text("ECLIPSE READY:  BLOCK + KI", x, 74, 13, Color("c79bff"), 370)
		if ready and Volt.is_volt(p) and p.ki >= Volt.DROP_COST:
			_text("THUNDER DROP READY:  AWAY + KI", x, 74, 13, Color("7df9ff"), 370)
		if Volt.overloaded(p):
			_text("OVERLOAD  %d s" % ceili(p.overload / 60.0), x, 146, 16, Color("7df9ff"), 370)
		if p.overdrive > 0:
			_text("OVERDRIVE  %d" % ceili(p.overdrive / 60.0), x, 146, 16, Color("ff8c1a"), 370)
		var comboing: bool = p.combo > 1 and sim.fighters[1 - i].state in ["hitstun", "launched"]
		# The key by name, unless the CPU is the one holding it.
		var key: String = "KI" if i == 1 and use_ai else _ki_key(i)
		if not told:
			pass
		elif p.can_burst():
			_text("PRESS KI TO BREAK FREE" if p.kit.ki else "PRESS %s NOW TO SUBSTITUTE" % key, x, 74, 15, Color.WHITE, 370)
		elif p.can_warp():
			_text("PRESS %s TO TELEPORT" % key, x, 74, 15, Color.WHITE, 370)
		elif p.rasengan > 0:
			_text("RASENGAN:  PUNCH TO STRIKE", x, 74, 13, Color("8fd4ff"), 370)
		elif p.weapon != "":
			_text("KUNAI:  PUNCH TO THROW", x, 74, 13, STEEL, 370)
		elif can_cast:
			_text("SHADOW CLONE:  AWAY + KI", x, 74, 13, SHADOW.lightened(0.4), 370)
		elif not p.kit.ki and not comboing:
			# Substitution: when it can be used, or a bar filling until it can.
			var lit: float = 0.9 if p.sub_cd == 0 else 0.5
			var wait: String = "READY:  %s WHILE BEING HIT" % key if p.sub_cd == 0 else "%d s" % ceili(p.sub_cd / 60.0)
			_text("SUBSTITUTION  " + wait, x + 85, 74, 12, Color(1, 1, 1, lit), 285)
			draw_rect(Rect2(x + 167, 79, 120, 3), Color(1, 1, 1, 0.16))
			draw_rect(Rect2(x + 167, 79, 120.0 * (1.0 - p.sub_cd / float(Ninja.SUB_COOLDOWN)), 3), Color(1, 1, 1, lit))
		var notes: Array[String] = []
		if told and not p.kit.ki and p.rasengan == 0 and p.shadow >= Ninja.RASEN_COST:
			notes.append("RASENGAN:  BLOCK + KI")
		if p.warp_cd > 0:
			notes.append("TELEPORT  %d s" % ceili(p.warp_cd / 60.0))
		if not comboing and not notes.is_empty():
			_text("     ".join(notes), x, 94, 12, Color(1, 1, 1, 0.7), 370)
		if comboing:
			_style_rank(i, p.combo)
	if not mobile:
		_slant("Esc: menu", 0, 508, 13, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	if training != null:
		_training_panel()
		return
	_slant(sim.stage.name.to_upper(), 0, 92, 14, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	# The stage's rule is only worth reading as a round begins.
	if sim.stage.tip != "" and rounds.age < 360:
		_text(sim.stage.tip, 0, 110, 13, Color(1, 1, 1, 0.8), 900)
	_round_marks()
	_announce()

## The combo counter, with a letter that climbs as the string does.
func _style_rank(i: int, combo: int) -> void:
	var rank: Array = RANKS[0]
	for step in RANKS:
		if combo >= step[0]:
			rank = step
	var x := 24.0 if i == 0 else 506.0
	var align := HORIZONTAL_ALIGNMENT_LEFT if i == 0 else HORIZONTAL_ALIGNMENT_RIGHT
	var swell := int(16 * pop[i])
	_slant(rank[1], x, 164, 58 + swell, rank[3], align, 370)
	_slant(rank[2], x, 186, 19, Style.BONE, align, 370)
	_slant("%d HITS" % combo, x, 212, 24 + swell / 2, Style.GOLD, align, 370)

## The training arena's readout, down the left side.
func _training_panel() -> void:
	if training.watch:
		_slant("CPU vs CPU", 0, 94, 22, Style.RED, HORIZONTAL_ALIGNMENT_CENTER, 900)
		_slant("BLUE  %d  -  %d  RED" % training.wins, 0, 118, 18, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 900)
		if sim.winner != "":
			_banner(sim.winner.to_upper(), 210, 46, Style.BONE)
		return
	_slant("TRAINING", 0, 94, 22, Style.RED, HORIZONTAL_ALIGNMENT_CENTER, 900)
	_slant("Dummy %s" % Training.MODE_NAMES[training.mode].to_lower(), 0, 112, 13, Style.DIM, HORIZONTAL_ALIGNMENT_CENTER, 900)
	_slant("COMBO  %d hits   %d damage" % [training.hits, training.damage], 0, 132, 16, Style.GOLD, HORIZONTAL_ALIGNMENT_CENTER, 900)
	_slant("BEST  %d damage" % training.best, 0, 150, 13, Style.BONE, HORIZONTAL_ALIGNMENT_CENTER, 900)
	for n in training.moves.size():
		var newest: float = 1.0 - (training.moves.size() - 1 - n) * 0.12
		_slant(training.moves[n], 24, 240 + n * 20, 15, Color(Style.BONE, newest), HORIZONTAL_ALIGNMENT_LEFT, 200)

## A grid on the floor, so distances can be read.
func _training_floor() -> void:
	var x := Sim.LEFT
	while x <= Sim.WIDTH:
		draw_line(Vector2(x, Sim.FLOOR), Vector2(x + (x - cam_x) * 0.35, Sim.FLOOR + 80.0), Color(Style.RED, 0.4), 2.0)
		x += 60.0
	for y in [14.0, 38.0, 70.0]:
		draw_line(Vector2(Sim.LEFT - 100.0, Sim.FLOOR + y), Vector2(Sim.WIDTH + 100.0, Sim.FLOOR + y), Color(Style.RED, 0.25), 2.0)

## A parallelogram whose top is pushed sideways by lean.
func _slab(x: float, y: float, width: float, height: float, lean: float, color: Color) -> void:
	if width < 1.0:
		return
	draw_colored_polygon(PackedVector2Array([Vector2(x + lean, y), Vector2(x + width + lean, y), Vector2(x + width, y + height), Vector2(x, y + height)]), color)

func _slant(text: String, x: float, y: float, size: int, color: Color, align: HorizontalAlignment, width: float) -> void:
	var font := Style.font()
	draw_string_outline(font, Vector2(x, y), text, align, width, size, maxi(4, size / 5), Color(0.04, 0.01, 0.02, 0.85 * color.a))
	draw_string(font, Vector2(x, y), text, align, width, size, color)

## Rounds won, at the inner end of each health bar: one pip per round needed.
func _round_marks() -> void:
	for i in 2:
		for n in Rounds.NEEDED:
			var inset := 12.0 + n * 20.0
			var at := Vector2(510.0 + inset if i == 1 else 390.0 - inset, 9.0)
			# The newest pip swells as it is won.
			var fresh: bool = i == rounds.taker and n == rounds.wins[i] - 1 and rounds.since_ko >= 0
			var grow: float = 1.0 + (maxf(0.0, 1.0 - rounds.since_ko / 20.0) if fresh else 0.0)
			draw_circle(at, 8.0 * grow, Color(0, 0, 0, 0.6))
			if n < rounds.wins[i]:
				draw_circle(at, 6.0 * grow, TINTS[i])
				draw_circle(at, 2.5 * grow, Color.WHITE)
			else:
				draw_arc(at, 5.0, 0.0, TAU, 16, Color(1, 1, 1, 0.6), 1.5)
	_text(rounds.title(), 0, 70, 14, Color("ffd23f"), 900)

## The big words: the round's number, "FIGHT!", and who took it.
func _announce() -> void:
	var gold := Color("ffd23f")
	# The screen says "Perfect" when the announcer does.
	var flawless: bool = rounds.perfect and rounds.since_ko >= Announcer.PERFECT_AT
	if rounds.locked():
		_banner(rounds.title(), 200, 56, gold)
	elif sim.winner == "":
		if rounds.age < Rounds.SHOUT:
			_banner("FIGHT!", 200, 64, Color.WHITE)
	elif rounds.champion >= 0:
		var name: String = ["BLUE", "RED"][rounds.champion]
		var score := "%d - %d" % [rounds.wins[rounds.champion], rounds.wins[1 - rounds.champion]]
		var again := "MENU to play again" if mobile else ("R: rematch" if net.online() else "R: rematch     Esc: menu")
		_banner("%s WINS THE MATCH" % name, 190, 48, TINTS[rounds.champion])
		_banner(score, 232, 30, gold)
		if flawless:
			_banner("PERFECT!  FLAWLESS VICTORY", 140, 30, gold)
		_banner(again, 264, 18, Color.WHITE)
	else:
		_banner("PERFECT!" if flawless else "K.O.", 190, 64, gold)
		if rounds.taker >= 0:
			var line := "%s takes round %d" % [["Blue", "Red"][rounds.taker], rounds.number]
			_banner("Flawless victory. " + line if flawless else line, 228, 24, TINTS[rounds.taker])
		else:
			_banner("Draw. The round is fought again", 228, 24, Color.WHITE)

func _banner(text: String, y: float, size: int, color: Color) -> void:
	_slant(text, 0, y, size, color, HORIZONTAL_ALIGNMENT_CENTER, 900)
