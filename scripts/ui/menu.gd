extends CanvasLayer
## The character select screen. The stage and the two fighters behind it are the
## real ones, drawn by main.gd, so each choice shows at once.

const Roster := preload("res://scripts/sim/roster.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Style := preload("res://scripts/ui/ui_style.gd")
const Card := preload("res://scripts/ui/fighter_card.gd")

const BLURBS := {
	"brawler": "Fists and Ki powers",
	"ninja": "Katana, kunai and double jump",
	"volt": "Fast hits charge lightning",
	"kicker": "All legs, spins under shots",
	"cinder": "Fire dashes and air speed",
}
const STATS := ["SPEED", "POWER", "REACH", "AIR"]
const RATINGS := {   # out of 5, in the order of STATS
	"brawler": [3, 4, 3, 2],
	"ninja": [3, 3, 4, 4],
	"volt": [4, 3, 3, 3],
	"kicker": [3, 4, 4, 3],
	"cinder": [5, 2, 3, 5],
}

var game: Node2D   # main.gd
var root: Control
var side := 0      # whose fighter a click on a card chooses
var fighter_names: Array = []
var blurbs: Array = []
var pips: Array = []       # per side, per stat, the five blocks
var side_buttons: Array = []
var cards := {}
var stage_buttons := {}
var opponent: Button
var tip: Label

func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Style.panel(root, Rect2(270, 8, 360, 46), Style.RED, Style.BONE, 0.5)
	Style.label(root, Rect2(270, 6, 360, 48), "PUNCHLINE", 42, Style.BONE)
	Style.label(root, Rect2(0, 56, 900, 20), "CHOOSE YOUR FIGHTERS", 14, Style.GOLD)
	for i in 2:
		_side(i, 22.0 + i * 610.0)
	for n in Roster.ORDER.size():
		var id: String = Roster.ORDER[n]
		var card := Card.new()
		card.id = id
		card.tints = game.TINTS
		card.pressed.connect(func(): _choose(id))
		root.add_child(card)
		# Three on top, the rest centred under them.
		var across := 3 if n < 3 else Roster.ORDER.size() - 3
		var col := n if n < 3 else n - 3
		card.position = Vector2(450.0 - across * 51.0 + col * 102.0 + 3.0, 82.0 + (0 if n < 3 else 104))
		card.size = Vector2(96, 98)
		cards[id] = card
	var fight := Style.button(root, Rect2(320, 292, 260, 50), "FIGHT", 32, func(): game.start_fight())
	Style.style(fight, Style.RED, Color.WHITE, Style.BONE)
	Style.button(root, Rect2(292, 350, 154, 34), "Training", 18, func(): game.start_training())
	Style.button(root, Rect2(454, 350, 154, 34), "CPU vs CPU", 18, func(): game.start_watch())
	var extras: Array = [["Combos", func(): game.overlay = "combos"]]
	if not game.mobile:
		extras.append(["Controls", func(): game.overlay = "controls"])
	extras.append(["Online", func(): game.command(KEY_M)])
	for n in extras.size():
		Style.button(root, Rect2(450.0 - extras.size() * 53.0 + n * 106.0 + 3.0, 390, 100, 30), extras[n][0], 14, extras[n][1])
	tip = Style.label(root, Rect2(0, 424, 900, 18), "", 13, Style.BONE)
	for n in Stage.ORDER.size():
		var id: String = Stage.ORDER[n]
		stage_buttons[id] = Style.button(root, Rect2(95 + n * 180, 448, 170, 38), Stage.get_stage(id).name, 16, func(): game.choose_stage(id))
	if not game.mobile:
		Style.label(root, Rect2(0, 494, 900, 20), "Move keys: fighter     N: stage     P: CPU or player 2     Enter: fight     M: online", 12, Style.DIM)
	refresh()

## One side's column: who it is, its fighter and how that fighter rates. The
## fighter itself stands underneath.
func _side(i: int, x: float) -> void:
	Style.panel(root, Rect2(x, 78, 248, 134), Style.NIGHT, game.TINTS[i])
	var tab := Style.button(root, Rect2(x + 8, 82, 232, 22), "", 13, func():
		side = i
		refresh())
	side_buttons.append(tab)
	fighter_names.append(Style.label(root, Rect2(x, 106, 248, 30), "", 27, Style.BONE))
	blurbs.append(Style.label(root, Rect2(x, 135, 248, 16), "", 12, Style.DIM))
	var rows: Array = []
	for s in STATS.size():
		var y := 155.0 + s * 13.0
		Style.label(root, Rect2(x + 24, y - 2, 70, 13), STATS[s], 10, Style.DIM, HORIZONTAL_ALIGNMENT_LEFT)
		var blocks: Array = []
		for n in 5:
			var block := ColorRect.new()
			block.mouse_filter = Control.MOUSE_FILTER_IGNORE
			root.add_child(block)
			block.position = Vector2(x + 96 + n * 26, y)
			block.size = Vector2(22, 8)
			blocks.append(block)
		rows.append(blocks)
	pips.append(rows)
	var who := Rect2(x + 54, 216, 140, 24)
	if i == 1 and not game.mobile:
		opponent = Style.button(root, who, "", 13, func(): game.command(KEY_P))
	else:
		Style.label(root, who, "CPU" if i == 1 else "Player 1", 13, Style.DIM)

func _choose(id: String) -> void:
	var order: Array = Roster.ORDER
	game.cycle_fighter(side, order.find(id) - order.find(game.sim.picks[side]))

## Shows what is currently chosen.
func refresh() -> void:
	for i in 2:
		var id: String = game.sim.picks[i]
		fighter_names[i].text = Roster.get_kit(id).name.to_upper()
		blurbs[i].text = BLURBS.get(id, "")
		for s in STATS.size():
			for n in 5:
				pips[i][s][n].color = game.TINTS[i] if n < RATINGS[id][s] else Color(1, 1, 1, 0.12)
		var mine: bool = side == i
		side_buttons[i].text = "%s  %s" % [["BLUE", "RED"][i], "- PICKING" if mine else "- click to pick"]
		Style.style(side_buttons[i], game.TINTS[i].darkened(0.45) if mine else Style.NIGHT, Style.BONE, game.TINTS[i])
	for id in cards:
		cards[id].picked = [game.sim.picks[0] == id, game.sim.picks[1] == id]
		cards[id].queue_redraw()
	for id in stage_buttons:
		var chosen: bool = id == game.sim.stage_id
		var accent: Color = Stage.get_stage(id).line
		Style.style(stage_buttons[id], Style.NIGHT.lerp(accent, 0.35) if chosen else Style.NIGHT, Style.BONE, Style.GOLD if chosen else Color(accent, 0.4))
	tip.text = game.sim.stage.tip
	if opponent != null:
		opponent.text = "CPU" if game.use_ai else "Player 2"

func _process(_delta: float) -> void:
	# The online panel takes the screen over while it is open.
	visible = game.on_title and not game.net.panel_open()
