extends RefCounted
## Opponent: keeps spacing, reacts to incoming attacks, punishes whiffs and varies attacks.

const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Hazards := preload("res://scripts/sim/hazards.gd")
const Items := preload("res://scripts/sim/items.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Powers := preload("res://scripts/sim/powers.gd")

# Difficulty presets: reaction frames to an incoming attack, chance to block it,
# chance to attack when able, and the delay between ordinary decisions.
# In the air: chance to flip out of a repeated move, and to pick a fresh one.
const LEVELS := {
	"easy": {"react": [7, 11], "block": 0.4, "aggression": 0.4, "think": [8, 16], "escape": 0.15, "vary": 0.35},
	"normal": {"react": [4, 7], "block": 0.7, "aggression": 0.6, "think": [4, 9], "escape": 0.45, "vary": 0.7},
	"hard": {"react": [2, 4], "block": 0.9, "aggression": 0.8, "think": [2, 5], "escape": 0.75, "vary": 0.95},
}

const STALL_LIMIT := 150  # ticks (2.5 s) without any damage
const GEYSER_LEAD := 50   # ticks before an eruption that the bot starts to mind it
const GEYSER_MARGIN := 20.0  # how far past the column's edge counts as clear
const GEYSER_DASH := 150.0   # a dash from closer than this could end in the column
const SNOW_NEAR := 170.0   # closer than this the foe can punish a snowball's wind-up
const SNOW_FAR := 400.0    # a snowball lands before it travels further than this
const GUARD_LEAD := 11     # ticks before something thrown lands that the bot starts to guard
const KUNAI_NEAR := 110.0  # closer than this a jab beats the kunai's wind-up
const CLONE_SAFE := 150.0  # further than this the foe cannot stop a Shadow Clone being cast
const RANGED := 220.0      # from here out the Brawler shoots more freely
const BEAM_NEAR := 130.0   # closer than this a beam's wind-up is easy to punish
const POWER_SAFE := 260.0  # far enough to wind up something slow
const FLASH_NEAR := 100.0  # closer than this the foe can jab the Flash Cut's wind-up
const FLASH_FAR := 290.0   # further than this the dash falls short
const BOLT_GUARD := 12     # ticks before a Ki blast lands that the bot reacts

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
var seen_ball = null       # incoming snowball or blade we've already rolled a block decision for
var guard_ball := false
var charge_to := 0.6      # how full to charge a Kamehameha before letting go
var seen_power := ""      # foe's power we've already rolled a defence for
var guard_power := false
var rolled_warp := false   # already decided whether to take the teleport on offer
var rolled_stale := false  # already decided whether to flip out of this repeat

func read(me, foe, sim = null) -> Dictionary:
	return _mind_hazard(me, sim, _decide(me, foe, sim))

## Keeps the bot out of a geyser that is about to erupt: it leaves if it is
## inside, and does not walk or dash into it from outside.
func _mind_hazard(me, sim, inp: Dictionary) -> Dictionary:
	if sim == null or sim.hazard.is_empty() or sim.hazard.t < Hazards.WARN - GEYSER_LEAD:
		return inp
	var off: float = me.x - sim.hazard.x
	var clear: float = Hazards.REACH + GEYSER_MARGIN
	var out_dir := "right" if off >= 0.0 else "left"
	var in_dir := "left" if off >= 0.0 else "right"
	if absf(off) <= clear:
		return _keys([out_dir])
	var would_dash: bool = me.tap_ttl > 0 and me.tap_dir == (1 if in_dir == "right" else -1)
	if absf(off) <= clear + me.WALK or (would_dash and absf(off) <= clear + GEYSER_DASH):
		inp = inp.duplicate()
		inp[in_dir] = false
	return inp

func _decide(me, foe, sim) -> Dictionary:
	var cfg: Dictionary = LEVELS[level]
	var dist: float = absf(foe.x - me.x)
	var toward := "right" if foe.x > me.x else "left"
	var away := "left" if foe.x > me.x else "right"

	# A repeated move offers a way out of the juggle: one roll each time.
	if me.stale_ttl == 0:
		rolled_stale = false
	elif not rolled_stale and not me.stale_shut:
		rolled_stale = true
		if randf() < cfg.escape:
			queue = []
			plan = _keys(["jump"])
			return plan

	if not queue.is_empty():
		plan = queue.pop_front()
		return plan

	if me.state == "power" and me.move == "leap":
		plan = _keys(["kick"] if me.vy < 0.0 and dist < 120.0 else [])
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

	# A Rasengan in hand: drive it in once the foe is within reach, or on arriving beside it.
	if me.rasengan > 0 and not foe.invulnerable() and not plan.punch \
			and (me.state in ["normal", "air"] or me.move == "warp") \
			and absf(foe.x - me.x) < 100.0 and absf(foe.y - me.y) < 80.0 and randf() < cfg.aggression:
		plan = _keys(["punch"])
		return plan

	# A kunai landed: follow it in some of the time, one roll each.
	if me.warp == 0:
		rolled_warp = false
	elif not rolled_warp and me.can_warp():
		rolled_warp = true
		if not foe.invulnerable() and randf() < cfg.aggression:
			plan = _tap(["ki"])
			return plan

	# Keep holding the keys of a power that needs them held.
	if me.state == "power":
		plan = _hold(me, foe, sim, dist)
		return plan

	# Follow up a hit that landed, or a jump after a launcher
	var comboing: bool = (me.state == "attack" and me.connected) or (me.state == "air" and me.chasing)
	if comboing:
		plan = _follow_up(me, foe, cfg, plan)
		return plan

	# Flip out of a launch some of the time
	if me.state == "launched" and not me.air_combo and me.t < me.RECOVER_TO and not plan.jump and randf() < cfg.block * 0.08:
		plan = _keys(["jump"])
		return plan

	if me.state == "air":
		plan = _airborne(me, foe, sim, cfg, dist, toward)
		return plan

	# Can't act while stunned, mid-attack, jumping, knocked down or using a power
	if not me.can_act():
		plan = Sim.no_input()
		return plan

	var guard = _against_power(me, foe, sim, cfg, dist)
	if guard != null:
		plan = guard
		return plan

	# A Volcano Beam is coming: get in under it if that is near, else guard.
	if foe.move == "volcano":
		var ahead: float = (me.x - foe.x) * foe.face
		if ahead > 80.0:
			plan = _keys([toward] if ahead < 190.0 else ["block"])
			return plan

	# Something thrown is about to land: guard it if we noticed (one roll each)
	var ball = _incoming(me, sim)
	if ball != null:
		if not is_same(ball, seen_ball):
			seen_ball = ball
			guard_ball = randf() < cfg.block
		if guard_ball:
			plan = _keys(["block"])
			return plan

	var jab: Dictionary = Moves.MOVES[me.kit.swap.get("jab", "jab")]
	var kick: Dictionary = Moves.MOVES["kick"]
	var reach: float = maxf(jab.reach, kick.reach)   # the longer of its two openers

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
				plan["jump" if a.get("unblockable", false) else "block"] = true
			elif foe.t < react_at:
				wait = 0
				plan[away] = true   # back off until we've reacted
			return plan
		# Foe is in recovery: punish if reachable
		if foe.t > int(a.startup) and dist < reach and randf() < cfg.aggression + 0.2:
			return _attack(me, dist)

	if wait > 0:
		wait -= 1
		return plan
	wait = randi_range(cfg.think[0], cfg.think[1])
	plan = Sim.no_input()

	var punch_reach: float = jab.reach
	var cornered: bool = me.x < Sim.LEFT + 80.0 or me.x > Sim.WIDTH - 80.0
	# With its own clone out, the Ninja has the foe between two blades.
	var pincer: bool = sim != null and sim.clone_of(sim.idx_of(me)) != null

	# A clone within reach: turn and strike it, so it reels through the next string or is gone.
	var shade = sim.shade_against(me) if sim != null else null
	if shade != null and absf(shade.x - me.x) < punch_reach - 5.0 and randf() < cfg.aggression:
		plan = _keys(["right" if shade.x > me.x else "left", "punch"])
		return plan

	var special = _special(me, foe, sim, cfg, dist, toward, away)
	if special != null:
		plan = special
		return plan

	# Head for a pickup that helps, unless the foe is close enough to punish the detour.
	var item = _wanted_item(me, foe, sim)
	if item != null and dist > 120.0:
		plan["right" if item.x > me.x else "left"] = true
		return plan

	# On snow, lob a ball now and then from where the wind-up is safe.
	if sim != null and sim.stage.snowballs and dist > SNOW_NEAR and dist < SNOW_FAR and not _throwing(me, foe, sim) and randf() < cfg.aggression * 0.15:
		plan = _keys(["block", "punch"])
		return plan

	# Armed: throw from where the wind-up is safe, while the foe is on the floor to be hit.
	if me.weapon != "" and dist > KUNAI_NEAR and foe.y <= 0.0 and not foe.invulnerable() and randf() < cfg.aggression * 0.5:
		plan = _keys(["punch"])
		return plan

	# The Ninja's pouch is thrown the same way, with the Ki button.
	if me.pouch > 0 and dist > KUNAI_NEAR and foe.y <= 0.0 and not foe.invulnerable() and randf() < cfg.aggression * 0.25:
		plan = _keys(["ki"])
		return plan

	# A full shadow gauge: cast the clone from out of reach, or while the foe is off its feet.
	if me.shadow >= Ninja.FULL and me.rasengan == 0 and not pincer and (dist > CLONE_SAFE or foe.state in ["launched", "down"]):
		plan = _keys([away, "ki"])
		return plan

	# Jump in now and then; the attack is chosen once airborne.
	if dist > 110.0 and dist < 210.0 and randf() < cfg.aggression * 0.08:
		plan = _keys([toward, "jump"])
		return plan

	if foe.y > 40.0 and dist < 100.0 and randf() < cfg.aggression * 0.5:
		plan = _keys([away, "kick"])  # flip kick as an anti-air
	elif dist > 250.0 and not _armed(foe, sim) and randf() < cfg.aggression * 0.3:
		# Dash in, but not at an armed foe: a dash cannot block a thrown blade.
		queue = [Sim.no_input(), _keys([toward])]
		plan = _keys([toward])
	elif desperate:
		if dist > punch_reach:
			plan[toward] = true
		else:
			plan = _attack(me, dist)
	elif dist > reach + 5.0:
		# Sometimes wait just outside range for the player to commit
		if not pincer and dist < reach + 50.0 and randf() < 0.25:
			return plan
		plan[toward] = true
	elif pincer:
		# The clone strikes from behind a guard, so there is no reason to hold back.
		plan = _attack(me, dist)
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
		plan = _attack(me, dist)
	elif dist < punch_reach - 15.0 and not cornered:
		plan[away] = true
	return plan

## A fresh press: nothing for one tick, so the keys register, then the keys.
func _tap(keys: Array) -> Dictionary:
	queue = [_keys(keys)]
	wait = 0
	return Sim.no_input()

## Ki powers for the Brawler and Flash Cut for the Ninja, or null for neither.
func _special(me, foe, sim, cfg: Dictionary, dist: float, toward: String, away: String):
	# Nothing new while something is coming: the bot needs its hands to guard.
	if _throwing(me, foe, sim):
		return null
	# A picked-up blade flies faster than a power can be put away.
	if foe.weapon != "" and me.kit.ki:
		return null
	# A pickup it needs comes first.
	if dist > 120.0 and _wanted_item(me, foe, sim) != null:
		return null
	var open: bool = foe.y < 40.0 and not foe.invulnerable()
	if me.kit.get("heat", false):
		if me.state == "air":
			# Dash in, or off the line of a fall.
			if dist > 110.0 and me.flares < 2 and me.flare == 0 and randf() < 0.15:
				return _tap(["ki"])
			if open and dist < 130.0 and me.ki >= 25.0 and foe.y < me.y and randf() < 0.05:
				return _tap(["block", "ki"])
			return null
		if not open or me.y > 0.0:
			return null
		if me.ki >= 100.0 and dist < 150.0:
			return _tap([away, "ki"])
		if dist < 95.0 and me.ki >= 30.0 and randf() < 0.3:
			return _tap(["block", "ki"])
		if dist > 100.0 and dist < 175.0 and not foe.blocking and randf() < cfg.aggression * 0.3:
			return _tap(["ki"])
		if dist > 240.0 and randf() < cfg.aggression * 0.3:
			return _tap([toward, "ki"])
		return null
	if me.kit.get("kicker", false):
		if open and me.state == "air" and dist < 150.0 and me.ki >= 25.0 and randf() < 0.1:
			return _tap(["ki"])
		if not open or me.y > 0.0:
			return null
		if me.ki >= 100.0 and dist < 160.0:
			return _tap(["block", "ki"])
		if dist > 150.0 and dist < 380.0 and me.ki >= 40.0 and me.near_back_wall() and randf() < 0.3:
			return _tap(["left" if toward == "right" else "right", "ki"])
		if dist > 200.0 and dist < 320.0 and me.leap_cd == 0 and randf() < 0.3:
			return _tap(["block", "jump"])
		if dist < 130.0 and me.ki >= 35.0 and randf() < 0.5:
			return _tap([toward, "ki"])
		if dist < 200.0 and me.ki >= 30.0 and randf() < 0.3:
			return _tap(["ki"])
		return null
	if me.kit.sword:
		# Cut a foe that is busy with a power, or one standing unguarded at range.
		var busy: bool = foe.state == "power"
		if me.rasengan > 0:
			return null
		if me.shadow >= Ninja.RASEN_COST and me.shadow < Ninja.FULL and dist > POWER_SAFE and randf() < cfg.aggression * 0.2:
			return _tap(["block", "ki"])
		if me.shadow >= Ninja.FLASH_COST and open and not foe.blocking and dist < FLASH_FAR \
				and (dist > FLASH_NEAR or busy) and randf() < cfg.aggression * (0.6 if busy else 0.12):
			return _tap([toward, "ki"])
		return null
	if not me.kit.ki:
		return null
	if me.ki >= Powers.COST.bomb and dist > POWER_SAFE and randf() < cfg.aggression * 0.3:
		return _tap(["jump", "ki"] if randf() < 0.5 else [away, "ki"])
	if dist > POWER_SAFE and me.ki < 30.0 and randf() < cfg.aggression * 0.25:
		return _tap(["block", "ki"])
	# An opening: the foe is tied up in a power, or recovering from a miss out of reach.
	var stuck: bool = foe.state == "power" and foe.move != "flash_cut"
	if foe.state == "attack" and dist > 100.0:
		stuck = stuck or foe.t > int(Moves.MOVES[foe.move].startup)
	var odds: float = 0.9 if stuck else (0.6 if dist > RANGED else 0.3)
	if dist > BEAM_NEAR and foe.y < 90.0 and not foe.invulnerable() and randf() < cfg.aggression * odds:
		var roll := randf()
		if roll < 0.35 and me.ki >= me.cost(Powers.COST.kame):
			charge_to = 0.1 if stuck or dist < RANGED else randf_range(0.2, 0.8)
			return _tap(["ki"])
		if roll < 0.7 and me.ki >= 25.0:
			return _tap(["jump", "ki"])
		if me.ki >= me.cost(Powers.COST.blast):
			# Released at once, so this is a tap and not a Kamehameha.
			charge_to = 0.0
			return _tap(["ki"])
	# With Ki to spend and the foe close, backdash now and then to make room for it.
	var roomy: bool = me.x > Sim.LEFT + 150.0 if toward == "right" else me.x < Sim.WIDTH - 150.0
	if me.ki >= me.cost(Powers.COST.kame) and dist < BEAM_NEAR and roomy and randf() < cfg.aggression * 0.2:
		queue = [_keys([away]), Sim.no_input(), _keys([away])]
		wait = 0
		return Sim.no_input()
	return null

## True while the foe is winding up a throw, or has something in the air.
func _throwing(me, foe, sim) -> bool:
	if foe.move in ["snowball", "kunai_throw"]:
		return true
	return sim != null and (sim.snowballs + sim.thrown).any(func(b): return sim.fighters[b.owner] != me)

## The keys to keep down while a power is running.
func _hold(me, foe, sim, dist: float) -> Dictionary:
	var pressed_in: bool = dist < 130.0 or foe.state == "attack" or _throwing(me, foe, sim)
	match me.move:
		"powerup":
			if me.ki < 80.0 and not pressed_in:
				return _keys(["block", "ki"])
		"blast":
			if charge_to > 0.0:
				return _keys(["ki"])
		"kame_charge":
			if me.charge < charge_to and dist > 130.0:
				return _keys(["ki"])
		"laser":
			if foe.y < 90.0 and dist > 90.0:
				return _keys(["ki", "jump"])
		"bomb_charge":
			if me.t < 60:
				return _keys(["ki"])
	return Sim.no_input()

## In the air: strike when close, and the Ninja may jump again to close in or get clear.
func _airborne(me, foe, sim, cfg: Dictionary, dist: float, toward: String) -> Dictionary:
	var out := Sim.no_input()
	var last: Dictionary = plan
	if dist < 85.0 and absf(foe.y - me.y) < 90.0 and not last.punch and not last.kick and randf() < cfg.aggression * 0.5:
		out["punch" if randf() < 0.6 else "kick"] = true
		return out
	if me.kit.air_jumps > 0 and me.vy < 0.0 and not last.jump:
		var shot: bool = sim != null and _incoming(me, sim) != null
		if shot or (dist > 140.0 and randf() < cfg.aggression * 0.08):
			out.jump = true
	out[toward] = dist > 50.0
	return out

## Guard or jump a beam, a Ki blast or a Flash Cut: one roll for each.
func _against_power(me, foe, sim, cfg: Dictionary, dist: float):
	var threat := ""
	if foe.state == "power" and foe.move in ["kame_fire", "laser"]:
		threat = foe.move
	elif foe.state == "power" and foe.move == "flash_cut" and dist < FLASH_FAR + 40.0:
		threat = foe.move
	elif sim != null:
		for b in sim.projectiles:
			var ahead: float = (me.x - b.x) * signf(b.vx)
			if sim.fighters[b.owner] != me and ahead > 0.0 and ahead < absf(b.vx) * BOLT_GUARD:
				threat = "bolt"
	if threat == "":
		seen_power = ""
		return null
	if threat != seen_power:
		seen_power = threat
		guard_power = randf() < cfg.block
	if not guard_power:
		return null
	# Hop some Ki blasts; guard everything else.
	if threat == "bolt" and randf() < 0.2:
		return _keys(["jump"])
	return _keys(["block"])

## A pickup worth walking to: it fills a need and the bot is the nearer fighter.
func _wanted_item(me, foe, sim):
	if sim == null:
		return null
	for it in sim.items:
		if _needs(me, it.kind) and absf(it.x - me.x) < absf(it.x - foe.x):
			return it
	return null

## True while the foe has a weapon to throw, or one in the air.
func _armed(foe, sim) -> bool:
	return foe.weapon != "" or foe.pouch > 0 or (sim != null and sim.thrown.any(func(b): return sim.fighters[b.owner] == foe))

func _needs(me, kind: String) -> bool:
	if kind in Items.WEAPONS:
		return me.wants_weapon()
	if kind == "senzu":
		return me.hp < me.max_hp - 15
	# The orb fills Ki, or the Ninja's shadow gauge.
	return me.ki < 60.0 if me.kit.ki else me.shadow < 60.0

## The foe's snowball or thrown weapon that is about to reach the bot, if there is one.
func _incoming(me, sim):
	if sim == null:
		return null
	for b in sim.snowballs + sim.thrown:
		var ahead: float = (me.x - b.x) * signf(b.vx)
		if sim.fighters[b.owner] != me and ahead > 0.0 and ahead < absf(b.vx) * GUARD_LEAD:
			return b
	return null

func _keys(keys: Array) -> Dictionary:
	var out := Sim.no_input()
	for k in keys:
		out[k] = true
	return out

## One button at a time, released in between so each press registers.
func _follow_up(me, foe, cfg: Dictionary, last: Dictionary) -> Dictionary:
	if me.state == "air" or Moves.is_air(me.move):
		return _air_follow(me, foe, cfg, last)
	if last.punch or last.kick or last.jump or randf() > cfg.aggression * 0.6:
		return Sim.no_input()
	var mv: Dictionary = Moves.MOVES[me.move]
	if mv.get("jump_cancel", false):
		return _keys(["jump"])
	if mv.next.is_empty():
		return Sim.no_input()
	return _keys([mv.next.keys().pick_random()])

## Keep a juggle going: a fresh move when it is sharp enough to pick one, and a
## slam once it has had a good run.
func _air_follow(me, foe, cfg: Dictionary, last: Dictionary) -> Dictionary:
	var ready: bool = (me.state == "air" and not me.air_used) or (me.state == "attack" and me.connected and me.air_next == "")
	var near: bool = absf(foe.x - me.x) < 110.0 and absf(foe.y - me.y) < 100.0
	if not ready or not near or last.punch or last.kick or randf() > cfg.aggression * 0.6:
		return Sim.no_input()
	var toward := "right" if foe.x >= me.x else "left"
	var away := "left" if foe.x >= me.x else "right"
	var keys := {
		"air_punch": ["punch"], "air_kick": ["kick"], "air_rush": [toward, "punch"],
		"air_spin": [toward, "kick"], "air_flip": [away, "kick"],
	}
	if foe.air_n >= 6 and randf() < 0.3:
		return _keys([away, "punch"])
	var picks: Array = Moves.AIR
	var fresh: Array = picks.filter(func(m): return not me.kit.swap.get(m, m) in foe.air_recent)
	if not fresh.is_empty() and randf() < cfg.vary:
		picks = fresh
	return _keys(keys[picks.pick_random()])

func _attack(me, dist: float) -> Dictionary:
	var jab: Dictionary = Moves.MOVES[me.kit.swap.get("jab", "jab")]
	var move := "jab"
	if dist > minf(float(jab.reach) + 10.0, float(Moves.MOVES["kick"].reach) - 6.0):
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
