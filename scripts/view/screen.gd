extends Node2D
## Shared state of the game screen, and the small helpers every layer uses.

const Sim := preload("res://scripts/sim/sim.gd")
const Scenery := preload("res://scripts/view/scenery.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Clash := preload("res://scripts/sim/clash.gd")
const Powers := preload("res://scripts/sim/powers.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const FX := preload("res://scripts/view/fx/fx.gd")
const Voice := preload("res://scripts/audio/voice.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")
const Stage := preload("res://scripts/sim/stage.gd")
const Hazards := preload("res://scripts/sim/hazards.gd")
const Snow := preload("res://scripts/sim/snow.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Volt := preload("res://scripts/fighters/volt/rules.gd")
const VoltFX := preload("res://scripts/fighters/volt/fx.gd")
const CinderFX := preload("res://scripts/fighters/cinder/fx.gd")
const Net := preload("res://scripts/net/net.gd")
const Touch := preload("res://scripts/ui/touch.gd")
const Rounds := preload("res://scripts/sim/rounds.gd")
const Menu := preload("res://scripts/ui/menu.gd")
const Announcer := preload("res://scripts/audio/announcer.gd")
const Controls := preload("res://scripts/game/controls.gd")
const Training := preload("res://scripts/game/training.gd")
const Style := preload("res://scripts/ui/ui_style.gd")

const COLORS := [Color("1d5fd1"), Color("d1321d")]
const TINTS := [Color("4cc9ff"), Color("ff5d73")]
const SHADOW := Color("b06cff")   # the Ninja's gauge, and its clone
const POWER_NAMES := {"kame_fire": "KAMEHAMEHA!", "laser": "LASER EYES!", "volcano": "VOLCANO BEAM!", "bomb_throw": "SPIRIT BOMB!", "eclipse": "ECLIPSE!"}
# item kind: [callout when it is picked up, its color]
const PICKUPS := {"senzu": ["+25 HP", Color("7dff7d")], "orb": ["+40 KI", Color("ffd23f")], "kunai": ["KUNAI!", Color("dfe8f5")]}
const STEEL := Color("c9d3e0")

var sim := Sim.new()
var rounds := Rounds.new()
var on_title := false   # the intro screen is up
var controls := Controls.new()
var overlay := ""   # the menu screen over the game: "", "pause", "controls" or "combos"
var paused: bool:
	get:
		return overlay != ""
var training: Training   # only in the training arena
var before_training: Array = []
var walkin := -1   # ticks into the entrance, -1 when there is none
var menu: Menu
var announcer: Announcer
var bot := AI.new()
var use_ai := false
var anims: Array = [Anim.new(), Anim.new()]
var shades := {}         # owner: the Anim of that player's shadow clone
var puffs: Array = []    # smoke
var petals: Array = []   # sakura shed by a Ninja's kunai
var logs: Array = []     # what a Substitution leaves behind
var streaks: Array = []  # and the path it took
var found: Array = [0, 0]   # ticks left on the arrow over a Ninja that has just reappeared
var sparks: Array = []
var rings: Array = []
var impacts: Array = []
var ghosts: Array = []
var callouts: Array = []
var pop: Array = [0.0, 0.0]
var zoom := 1.0
var zoom_at := Vector2.ZERO
var slowmo := 0
var dim := 0.0
var last_move: Array = ["", ""]
var glow := Node2D.new()
var voice: Voice      # the game makes these three; a demonstration has none
var sfx: Sfx
var net: Net
var mobile: bool = Touch.wanted()
var touch: Touch    # only on phones
var view_offset := Vector2.ZERO
var view_scale := 1.0
var cam_x := 450.0   # stage x in the middle of the screen
var cam_zoom := 1.0  # pulls back as the fighters separate
var last_hp: Array = [100, 100]
var shake := 0.0
var zaps: Array = []   # short-lived lightning: {kind, at, to, life, max}
var volt_seen: Array = [{}, {}]   # last tick's x, move and time, and the foe's health
var flash := 0.0

## Follows the middle of the fight, wide enough to hold both fighters.
func _camera(snap := false) -> void:
	var a: float = sim.fighters[0].x
	var b: float = sim.fighters[1].x
	# A Ricochet outruns the usual easing, so pull back further and keep up.
	var fast: bool = sim.fighters.any(func(p): return p.move in ["rico_back", "ricochet"])
	var want := clampf(900.0 / (absf(b - a) + (450.0 if fast else 300.0)), 0.6, 1.0)
	cam_zoom = want if snap else lerpf(cam_zoom, want, 0.3 if fast else 0.08)
	var half := 450.0 / cam_zoom
	var mid := clampf((a + b) * 0.5, Sim.LEFT + half, Sim.WIDTH - half)
	cam_x = mid if snap else lerpf(cam_x, mid, 0.4 if fast else 0.15)

## Keeps a callout on screen.
func _in_view(x: float) -> float:
	var half := 450.0 / cam_zoom - 150.0
	return clampf(x, cam_x - half, cam_x + half)

func _callout(text: String, at: Vector2, color := Color("ffd23f")) -> void:
	callouts.append({"text": text, "at": at, "life": 40, "color": color})

## Stage x where the Volcano Beam's reach begins.
func _volcano_edge(p) -> float:
	return p.x + p.face * Powers.VOLCANO_SAFE

func _lasering(p) -> bool:
	return p.move == "laser" and p.t >= Powers.LASER_FIRST

func _eyes(p) -> Vector2:
	return Vector2(p.x + p.face * 14.0, Sim.FLOOR - p.y - Powers.EYES)

func _beam_end(p) -> Vector2:
	return Vector2(p.beam_to.x, Sim.FLOOR - p.beam_to.y)

func _hands(p) -> Vector2:
	return Vector2(p.x + p.face * 52, Sim.FLOOR - p.y - 68)

func _beam_length(p) -> float:
	if not sim.clash.is_empty():
		return Clash.reach(sim, sim.idx_of(p))
	return minf(p.t * 25.0, Sim.WIDTH - Sim.LEFT)

## The beam thins out over its last ticks.
func _beam_width(p) -> float:
	return (30 + 30 * p.charge + 5 * sin(sim.tick)) * minf(1.0, (61 - p.t) / 9.0)

## Red's beam turns red in a clash, so it is clear who is pushing whom.
func _beam_color(p) -> Color:
	return Color("ff3b5c") if not sim.clash.is_empty() and sim.idx_of(p) == 1 else FX.KI

func _beams_locked() -> bool:
	return not sim.clash.is_empty() and sim.clash.t >= Clash.MEET

func _clash_at() -> Vector2:
	return Vector2(Clash.point(sim), Sim.FLOOR - 68)

func _clash_size() -> float:
	return 26.0 + minf(16.0, (sim.clash.t - Clash.MEET) * 0.2) + 4.0 * sin(sim.tick * 0.9)

func _text(text: String, x: float, y: float, size: int, color: Color, width: float) -> void:
	draw_string(ThemeDB.fallback_font, Vector2(x, y), text, HORIZONTAL_ALIGNMENT_CENTER, width, size, color)
