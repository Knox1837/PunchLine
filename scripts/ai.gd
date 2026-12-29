extends RefCounted
## Opponent: keeps spacing, reacts to incoming attacks, punishes whiffs and varies attacks.

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")

# Difficulty presets: reaction frames to an incoming attack, chance to block it,
# chance to attack when able, and the delay between ordinary decisions.
const LEVELS := {
	"easy": {"react": [7, 11], "block": 0.4, "aggression": 0.4, "think": [8, 16]},
	"normal": {"react": [4, 7], "block": 0.7, "aggression": 0.6, "think": [4, 9]},
	"hard": {"react": [2, 4], "block": 0.9, "aggression": 0.8, "think": [2, 5]},
}

const STALL_LIMIT := 150  # ticks (2.5 s) without any damage

var level := "normal"
var stall := 0
var last_hp := -1
var last_foe_hp := -1
var plan: Dictionary = Sim.no_input()
var wait := 0
var history: Array[String] = []
var seen_attack := ""      # foe's attack we've already rolled a block decision for
var seen_t := 99
var react_at := 0
var will_block := false
var queue: Array = []      # inputs still to send, one per tick (for double taps)

func read(me, foe, sim = null) -> Dictionary:
	var cfg: Dictionary = LEVELS[level]
	var dist: float = absf(foe.x - me.x)
	var toward := "right" if foe.x > me.x else "left"
	var away := "left" if foe.x > me.x else "right"

	if not queue.is_empty():
		plan = queue.pop_front()
		return plan

	# Anti-stall: if nobody has been hurt for a while, stop waiting and force the fight
	if me.hp != last_hp or foe.hp != last_foe_hp:
		last_hp = me.hp
		last_foe_hp = foe.hp
		stall = 0
	else:
		stall += 1
	var desperate: bool = stall > STALL_LIMIT

	# Break out of a long combo now and then
	if me.can_burst() and me.chain_hits >= 3 and randf() < cfg.block * 0.15:
		plan = _keys(["ki"])
		return plan

	# Follow up a hit that landed, or a jump after a launcher
	var comboing: bool = (me.state == "attack" and me.connected) or (me.state == "air" and me.chasing)
	if comboing:
		plan = _follow_up(me, cfg, plan)
		return plan

	# Can't act while stunned, mid-attack, jumping, knocked down or using a power
	if not me.can_act():
		plan = Sim.no_input()
		return plan

	var jab: Dictionary = Moves.MOVES["jab"]
	var kick: Dictionary = Moves.MOVES["kick"]

	# New foe attack: roll reaction time and whether we notice it in time
	var foe_attacking: bool = foe.state == "attack"
	var new_attack: bool = foe_attacking and (seen_attack == "" or foe.t < seen_t)
	if new_attack:
		react_at = randi_range(cfg.react[0], cfg.react[1])
		will_block = randf() < cfg.block
	seen_attack = foe.move if foe_attacking else ""
	seen_t = foe.t if foe_attacking else 99

	if foe_attacking:
		var a: Dictionary = Moves.MOVES[foe.move]
		var in_danger: bool = dist < float(a.reach) + 20.0
		if in_danger and foe.t <= int(a.startup) + 1:
			plan = Sim.no_input()
			if foe.t >= react_at and will_block:
				plan.block = true
			elif foe.t < react_at:
				wait = 0
				plan[away] = true   # back off until we've reacted
			return plan
		# Foe is in recovery: punish if reachable
		if foe.t > int(a.startup) and dist < float(kick.reach) and randf() < cfg.aggression + 0.2:
			return _attack(dist)

	if wait > 0:
		wait -= 1
		return plan
	wait = randi_range(cfg.think[0], cfg.think[1])
	plan = Sim.no_input()

	var punch_reach: float = jab.reach
	var kick_reach: float = kick.reach
	var cornered: bool = me.x < 80.0 or me.x > Sim.WIDTH - 80.0

	if foe.y > 40.0 and dist < 100.0 and randf() < cfg.aggression * 0.5:
		plan = _keys([away, "kick"])  # flip kick as an anti-air
	elif dist > 250.0 and randf() < cfg.aggression * 0.3:
		queue = [Sim.no_input(), _keys([toward])]
		plan = _keys([toward])
	elif desperate:
		if dist > punch_reach:
			plan[toward] = true
		else:
			plan = _attack(dist)
	elif dist > kick_reach + 5.0:
		# Sometimes wait just outside range for the player to commit
		if dist < kick_reach + 50.0 and randf() < 0.25:
			return plan
		plan[toward] = true
	elif foe.blocking and randf() < cfg.aggression:
		# Guarded foe: get in close and grab
		if dist < float(Moves.MOVES["throw"].reach) - 4.0:
			plan = _keys(["punch", "kick"])
		else:
			plan[toward] = true
	elif foe.blocking and randf() < 0.6:
		# Guarded foe: back off or wait instead of hitting the block
		if randf() < 0.5 and not cornered:
			plan[away] = true
	elif me.hp < 30 and foe.hp > me.hp and dist < punch_reach and randf() < 0.3 and not cornered:
		plan[away] = true  # low health: create space
	elif randf() < cfg.aggression:
		plan = _attack(dist)
	elif dist < punch_reach - 15.0 and not cornered:
		plan[away] = true
	return plan

func _keys(keys: Array) -> Dictionary:
	var out := Sim.no_input()
	for k in keys:
		out[k] = true
	return out

## One button at a time, released in between so each press registers.
func _follow_up(me, cfg: Dictionary, last: Dictionary) -> Dictionary:
	if last.punch or last.kick or last.jump or randf() > cfg.aggression * 0.6:
		return Sim.no_input()
	if me.state == "air":
		return _keys(["punch" if randf() < 0.7 else "kick"])
	var mv: Dictionary = Moves.MOVES[me.move]
	if mv.get("jump_cancel", false):
		return _keys(["jump"])
	if mv.next.is_empty():
		return Sim.no_input()
	return _keys([mv.next.keys().pick_random()])

func _attack(dist: float) -> Dictionary:
	var jab: Dictionary = Moves.MOVES["jab"]
	var move := "jab"
	if dist > float(jab.reach) + 10.0:
		move = "kick"  # only the kick reaches
	elif randf() < 0.4:
		move = "kick"
	# Avoid repeating the same move three times in a row
	if history.size() >= 2 and history[-1] == move and history[-2] == move:
		move = "kick" if move == "jab" else "jab"
	history.append(move)
	if history.size() > 4:
		history.pop_front()
	var p := Sim.no_input()
	p["punch" if move == "jab" else "kick"] = true
	plan = p
	wait = 0
	return p
