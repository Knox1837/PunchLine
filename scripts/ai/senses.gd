extends RefCounted
## What the CPU notices: pickups, weapons and what is flying at it.

const Sim := preload("res://scripts/sim/sim.gd")
const Items := preload("res://scripts/sim/items.gd")

const GUARD_LEAD := 11     # ticks before something thrown lands that the bot starts to guard

## True while the foe is winding up a throw, or has something in the air.
func _throwing(me, foe, sim) -> bool:
	if foe.move in ["snowball", "kunai_throw"]:
		return true
	return sim != null and (sim.snowballs + sim.thrown).any(func(b): return sim.fighters[b.owner] != me)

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
