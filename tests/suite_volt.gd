extends RefCounted

const Sim := preload("res://scripts/sim.gd")
const H := preload("res://tests/helpers.gd")

static func volt_at(x0: float, x1: float):
	var sim = Sim.new("arena", ["volt", "brawler"])
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	return sim

func test_static_meter(r) -> void:
	var sim = volt_at(300.0, 360.0)
	var v = sim.fighters[0]
	r.check("Volt has 85 health", v.hp, 85)
	H.tap(sim, 0, "punch")
	H.idle(sim, 20)
	r.check("a landed punch adds 12 Static", v.ki, 37.0)
	H.idle(sim, 240)
	r.check("Static drains once Volt stops hitting", v.ki < 37.0, true)
