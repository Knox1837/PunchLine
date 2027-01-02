extends RefCounted
## Shared helpers for driving a Sim headlessly from the test suites.

const Sim := preload("res://scripts/sim/sim.gd")

## A fresh match with the two fighters placed at the given x positions.
static func sim_at(x0: float, x1: float):
	var sim = Sim.new()
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	return sim

## An input dictionary with the given keys held.
static func inp(keys: Array) -> Dictionary:
	var d: Dictionary = Sim.no_input()
	for k in keys:
		d[k] = true
	return d

## Hold the given keys for both players for n ticks.
static func run(sim, p0: Array, p1: Array, n: int) -> void:
	var a := inp(p0)
	var b := inp(p1)
	for i in n:
		sim.step([a, b])

## Press and release one key for player i (2 ticks).
static func tap(sim, i: int, key: String) -> void:
	var a: Dictionary = Sim.no_input()
	var b: Dictionary = Sim.no_input()
	if i == 0:
		a[key] = true
	else:
		b[key] = true
	sim.step([a, b])
	sim.step([Sim.no_input(), Sim.no_input()])

## Step the match with no input for n ticks.
static func idle(sim, n: int) -> void:
	run(sim, [], [], n)
