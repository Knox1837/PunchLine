extends RefCounted
## The training arena: Red is a dummy that feels every hit and loses nothing,
## there is no clock or round, and what you just did is written down.

const Sim := preload("res://scripts/sim/sim.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const AI := preload("res://scripts/ai/ai.gd")

const MODES := ["stand", "block", "jump", "escape"]
const MODE_NAMES := {"stand": "Stands still", "block": "Blocks", "jump": "Hops", "escape": "Escapes repeats"}
const HOP_EVERY := 70
const LOG_LENGTH := 6
const AFTER_KO := 150   # ticks a CPU fight lingers on the winner

var mode := "stand"
var full_meter := true
var hits := 0      # of the combo in progress, or the last one
var damage := 0
var best := 0      # most damage in one combo
var moves: Array[String] = []   # the latest moves, newest last
var fresh := true  # the dummy has recovered, so the next hit starts a new combo
var doing := ""
var doing_t := 0

var watch := false      # two CPUs fight for real while you look on
var wins := [0, 0]      # of the CPU rounds
var bots: Array = []
var over := 0           # ticks since a CPU round ended

## Starts or stops a CPU fight, with the score at nothing.
func set_watch(on: bool) -> void:
	watch = on
	wins = [0, 0]
	over = 0
	bots = [AI.new(), AI.new()] if on else []

## What the two CPUs press.
func watch_inputs(sim) -> Array:
	return [bots[0].read(sim.fighters[0], sim.fighters[1], sim), bots[1].read(sim.fighters[1], sim.fighters[0], sim)]

## One tick of a CPU fight after the rules. True when a new round is due.
func referee(sim) -> bool:
	if sim.winner == "":
		return false
	if over == 0:
		for i in 2:
			if sim.fighters[i].hp > 0:
				wins[i] += 1
	over += 1
	if over < AFTER_KO:
		return false
	over = 0
	bots = [AI.new(), AI.new()]
	return true

func next_mode() -> void:
	mode = MODES[(MODES.find(mode) + 1) % MODES.size()]

func dummy_input(sim) -> Dictionary:
	var out := Sim.no_input()
	match mode:
		"block":
			out.block = true
		"jump":
			out.jump = sim.tick % HOP_EVERY == 0
		"escape":
			out.jump = sim.fighters[1].stale_ttl > 0
	return out

## Called after each tick of the rules.
func after(sim) -> void:
	var me = sim.fighters[0]
	var foe = sim.fighters[1]
	var lost: int = foe.max_hp - foe.hp
	if lost > 0:
		if fresh:
			hits = 0
			damage = 0
			fresh = false
		hits += 1
		damage += lost
		best = maxi(best, damage)
	elif foe.state == "normal" and foe.y <= 0.0:
		fresh = true
	for p in [me, foe]:
		p.hp = p.max_hp
		# A dummy full of Heat would burn, and count as hits nobody made.
		if p == foe and p.kit.get("heat", false):
			p.ki = 0.0
		if full_meter:
			if not (p == foe and p.kit.get("heat", false)):
				p.ki = 100.0
			p.shadow = Ninja.FULL
			p.sub_cd = 0
			p.leap_cd = 0
	_note(me)

func _note(p) -> void:
	if not p.state in ["attack", "power"] or p.move == "":
		doing = ""
		return
	# The same move again starts its clock over.
	if p.move != doing or p.t < doing_t:
		moves.append(p.move.capitalize())
		if moves.size() > LOG_LENGTH:
			moves.pop_front()
	doing = p.move
	doing_t = p.t
