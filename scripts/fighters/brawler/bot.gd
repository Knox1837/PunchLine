extends RefCounted
## How the CPU spends Ki. Volt does the same.

const Powers := preload("res://scripts/sim/powers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")

static func special(bot, me, foe, _sim, cfg: Dictionary, dist: float, toward: String, away: String, _open: bool):
	if me.ki >= Powers.COST.bomb and dist > bot.POWER_SAFE and randf() < cfg.aggression * 0.3:
		return bot._tap(["jump", "ki"] if randf() < 0.5 else [away, "ki"])
	if dist > bot.POWER_SAFE and me.ki < 30.0 and randf() < cfg.aggression * 0.25:
		return bot._tap(["block", "ki"])
	# An opening: the foe is tied up in a power, or recovering from a miss out of reach.
	var stuck: bool = foe.state == "power" and foe.move != "flash_cut"
	if foe.state == "attack" and dist > 100.0:
		stuck = stuck or foe.t > int(Moves.MOVES[foe.move].startup)
	var odds: float = 0.9 if stuck else (0.6 if dist > bot.RANGED else 0.3)
	if dist > bot.BEAM_NEAR and foe.y < 90.0 and not foe.invulnerable() and randf() < cfg.aggression * odds:
		var roll := randf()
		if roll < 0.35 and me.ki >= me.cost(Powers.COST.kame):
			bot.charge_to = 0.1 if stuck or dist < bot.RANGED else randf_range(0.2, 0.8)
			return bot._tap(["ki"])
		if roll < 0.7 and me.ki >= 25.0:
			return bot._tap(["jump", "ki"])
		if me.ki >= me.cost(Powers.COST.blast):
			# Released at once, so this is a tap and not a Kamehameha.
			bot.charge_to = 0.0
			return bot._tap(["ki"])
	# With Ki to spend and the foe close, backdash now and then to make room for it.
	var roomy: bool = me.x > Sim.LEFT + 150.0 if toward == "right" else me.x < Sim.WIDTH - 150.0
	if me.ki >= me.cost(Powers.COST.kame) and dist < bot.BEAM_NEAR and roomy and randf() < cfg.aggression * 0.2:
		bot.queue = [bot._keys([away]), Sim.no_input(), bot._keys([away])]
		bot.wait = 0
		return Sim.no_input()
	return null
