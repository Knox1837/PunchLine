extends RefCounted
## Where a fighter's rules differ from everyone's. The sim calls these on the
## rules of whoever is acting; a fighter overrides only what it does its own way.
## Rules only, and deterministic: online play depends on it.

# What on_ki_first answers.
enum {NOT_MINE, TAKEN, TAKEN_AND_DONE}

const Powers := preload("res://scripts/sim/powers.gd")
const Damage := preload("res://scripts/sim/damage.gd")

## Multiplies the walking and dashing speed.
static func on_speed(_f) -> float:
	return 1.0

## Extra damage on each hit it lands.
static func on_damage_bonus(_f) -> int:
	return 0

## Once a tick, before it acts.
static func on_tick(_f) -> void:
	pass

## A fresh Ki press, in any state, before the usual rules get it.
static func on_ki_first(_f, _inp: Dictionary, _foe, _sim) -> int:
	return NOT_MINE

## A fresh Ki press while free to act. Returns true if that ends its tick.
static func on_ki(f, inp: Dictionary, _foe, sim) -> bool:
	Powers.press(f, inp, sim)
	return false

## Whether it can pay for a combo breaker.
static func can_pay_burst(f) -> bool:
	return f.ki >= f.cost(f.BURST_COST)

## Ki pressed while being hit, once can_burst allows it.
static func on_burst(f, foe, sim) -> void:
	Damage.burst(f, foe, sim)

static func pay_burst(f) -> void:
	f.ki -= f.cost(f.BURST_COST)

## Jump pressed while guarding. Returns true if it made a move of it.
static func on_guard_jump(_f) -> bool:
	return false

## Punch or kick pressed while guarding. Returns true if it made a move of it.
static func on_guard_attack(_f, _punch: bool, _kick: bool, _foe) -> bool:
	return false

## A tick in the air while its flare count is running.
static func on_flare(f, _foe) -> void:
	f._pull()

## A tick of one of its powers.
static func on_power(f, inp: Dictionary, foe, sim, _kick: bool) -> void:
	Powers.tick(f, inp, foe, sim)

## What one of its own hits builds.
static func on_build_meter(att, mv: Dictionary, _sim) -> void:
	att.ki = minf(100.0, att.ki + float(mv.get("temper", att.kit.get("gain", 6.0))))

## What its blocked strike builds.
static func on_blocked_strike(_att, _mv: Dictionary) -> void:
	pass

## What being hit builds.
static func on_hurt(f) -> void:
	if f.kit.ki:
		f.ki = minf(100.0, f.ki + 4.0)

## Empties a meter that must not sit full on a training dummy. Returns true if
## it did, so that a full-meter drill leaves it empty.
static func on_idle_drain(_f) -> bool:
	return false

## Jump pressed: true if it was spent following up a move.
static func on_chase(_f, _foe, _sim) -> bool:
	return false

## One of its hits landed unblocked.
static func on_hit_landed(_att, _foe, _mv: Dictionary) -> void:
	pass
