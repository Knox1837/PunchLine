extends RefCounted
## How the CPU spends the Kicker's Temper.

static func special(bot, me, _foe, _sim, _cfg: Dictionary, dist: float, toward: String, _away: String, open: bool):
	if open and me.state == "air" and dist < 150.0 and me.ki >= 25.0 and randf() < 0.1:
		return bot._tap(["ki"])
	if not open or me.y > 0.0:
		return null
	if me.ki >= 100.0 and dist < 160.0:
		return bot._tap(["block", "ki"])
	if dist > 150.0 and dist < 380.0 and me.ki >= 40.0 and me.near_back_wall() and randf() < 0.3:
		return bot._tap(["left" if toward == "right" else "right", "ki"])
	if dist > 200.0 and dist < 320.0 and me.leap_cd == 0 and randf() < 0.3:
		return bot._tap(["block", "jump"])
	if dist < 130.0 and me.ki >= 35.0 and randf() < 0.5:
		return bot._tap([toward, "ki"])
	if dist < 200.0 and me.ki >= 30.0 and randf() < 0.3:
		return bot._tap(["ki"])
	return null
