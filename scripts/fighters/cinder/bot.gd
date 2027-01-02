extends RefCounted
## How the CPU uses Cinder's Heat.

static func special(bot, me, foe, _sim, cfg: Dictionary, dist: float, toward: String, away: String, open: bool):
	if me.state == "air":
		# Dash in, or off the line of a fall.
		if dist > 110.0 and me.flares < 2 and me.flare == 0 and randf() < 0.15:
			return bot._tap(["ki"])
		if open and dist < 130.0 and me.ki >= 25.0 and foe.y < me.y and randf() < 0.05:
			return bot._tap(["block", "ki"])
		return null
	if not open or me.y > 0.0:
		return null
	if me.ki >= 100.0 and dist < 150.0:
		return bot._tap([away, "ki"])
	if dist < 95.0 and me.ki >= 30.0 and randf() < 0.3:
		return bot._tap(["block", "ki"])
	if dist > 100.0 and dist < 175.0 and not foe.blocking and randf() < cfg.aggression * 0.3:
		return bot._tap(["ki"])
	if dist > 240.0 and randf() < cfg.aggression * 0.3:
		return bot._tap([toward, "ki"])
	return null
