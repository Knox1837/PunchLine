extends CanvasLayer
## The intro screen: pick both fighters and the stage. The stage and fighters
## behind it are the real ones, drawn by main.gd, so each choice shows at once.

const Roster := preload("res://scripts/sim/roster.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Style := preload("res://scripts/ui_style.gd")

const BLURBS := {
	"brawler": "Fists and Ki powers",
	"ninja": "Katana, kunai and double jump",
	"volt": "Fast hits charge lightning",
	"kicker": "All legs, spins under shots",
	"cinder": "Fire dashes and air speed",
}

var game: Node2D   # main.gd
var root: Control
var fighter_names: Array = []
var blurbs: Array = []
var stage_buttons := {}
var opponent: Button
var tip: Label

func _ready() -> void:
	root = Control.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	Style.panel(root, Rect2(190, 18, 520, 72), Style.RED, Style.BONE, 0.5)
	Style.label(root, Rect2(190, 16, 520, 72), "PUNCHLINE", 66, Style.BONE)
	Style.label(root, Rect2(0, 94, 900, 22), "BEST OF 3 ROUNDS", 15, Style.GOLD)
	for i in 2:
		_side(i, 70.0 + i * 520.0)
	var fight := Style.button(root, Rect2(355, 140, 190, 60), "FIGHT", 34, func(): game.start_fight())
	Style.style(fight, Style.RED, Color.WHITE, Style.BONE)
	Style.button(root, Rect2(355, 210, 190, 38), "Training", 20, func(): game.start_training())
	Style.button(root, Rect2(362, 256, 176, 32), "Combo list", 16, func(): game.overlay = "combos")
	var y := 296.0
	if not game.mobile:
		Style.button(root, Rect2(362, y, 176, 32), "Controls", 16, func(): game.overlay = "controls")
		y += 40.0
	Style.button(root, Rect2(362, y, 176, 32), "Play online", 16, func(): game.command(KEY_M))
	tip = Style.label(root, Rect2(0, 424, 900, 18), "", 13, Style.BONE)
	for n in Stage.ORDER.size():
		var id: String = Stage.ORDER[n]
		stage_buttons[id] = Style.button(root, Rect2(95 + n * 180, 446, 170, 42), Stage.get_stage(id).name, 16, func(): game.choose_stage(id))
	if not game.mobile:
		Style.label(root, Rect2(0, 494, 900, 20), "Move keys: fighter     N: stage     P: CPU or player 2     Enter: fight     M: online", 12, Style.DIM)
	refresh()

## One side's plate: who it is, its fighter, and for Red who is playing it.
func _side(i: int, x: float) -> void:
	Style.panel(root, Rect2(x, 132, 240, 140), Style.NIGHT, game.TINTS[i])
	Style.label(root, Rect2(x, 140, 240, 22), ["BLUE", "RED"][i], 17, game.TINTS[i])
	Style.button(root, Rect2(x + 10, 170, 40, 40), "<", 20, func(): game.cycle_fighter(i, -1))
	Style.button(root, Rect2(x + 190, 170, 40, 40), ">", 20, func(): game.cycle_fighter(i, 1))
	fighter_names.append(Style.label(root, Rect2(x + 50, 172, 140, 36), "", 27, Style.BONE))
	blurbs.append(Style.label(root, Rect2(x, 214, 240, 18), "", 13, Style.DIM))
	if i == 0:
		Style.label(root, Rect2(x, 240, 240, 20), "Player 1", 13, Style.DIM)
	elif game.mobile:
		Style.label(root, Rect2(x, 240, 240, 20), "CPU", 13, Style.DIM)
	else:
		opponent = Style.button(root, Rect2(x + 50, 236, 140, 28), "", 14, func(): game.command(KEY_P))

## Shows what is currently chosen.
func refresh() -> void:
	for i in 2:
		var id: String = game.sim.picks[i]
		fighter_names[i].text = Roster.get_kit(id).name
		blurbs[i].text = BLURBS.get(id, "")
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
