extends RefCounted
## How the CPU uses the Ninja's shadow.

const Ninja := preload("res://scripts/fighters/ninja/rules.gd")

static func special(bot, me, foe, _sim, cfg: Dictionary, dist: float, toward: String, _away: String, open: bool):
	# Cut a foe that is busy with a power, or one standing unguarded at range.
	var busy: bool = foe.state == "power"
	if me.rasengan > 0:
		return null
	if me.shadow >= Ninja.RASEN_COST and me.shadow < Ninja.FULL and dist > bot.POWER_SAFE and randf() < cfg.aggression * 0.2:
		return bot._tap(["block", "ki"])
	if me.shadow >= Ninja.FLASH_COST and open and not foe.blocking and dist < bot.FLASH_FAR \
			and (dist > bot.FLASH_NEAR or busy) and randf() < cfg.aggression * (0.6 if busy else 0.12):
		return bot._tap([toward, "ki"])
	return null
