extends RefCounted

const Sim := preload("res://scripts/sim/sim.gd")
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

func test_mark_and_spark(r) -> void:
	var sim = volt_at(300.0, 360.0)
	H.tap(sim, 0, "kick")
	H.idle(sim, 30)
	r.check("a landed kick Marks", sim.fighters[1].mark > 0, true)
	H.idle(sim, 180)
	r.check("the Mark runs out", sim.fighters[1].mark, 0)

	sim = volt_at(300.0, 700.0)
	H.tap(sim, 0, "ki")
	r.check("Spark Shot costs 15", sim.fighters[0].ki, 10.0)
	H.idle(sim, 60)
	r.check("Spark Shot does 4", sim.fighters[1].hp, 96)
	r.check("Spark Shot Marks", sim.fighters[1].mark > 0, true)
	r.check("and pays no Static back", sim.fighters[0].ki, 10.0)

	sim = volt_at(300.0, 700.0)
	H.run(sim, [], ["block"], 2)
	H.run(sim, ["ki"], ["block"], 2)
	H.run(sim, [], ["block"], 60)
	r.check("a blocked Spark Shot does not Mark", sim.fighters[1].mark, 0)

func test_flash_step(r) -> void:
	var sim = volt_at(300.0, 700.0)
	H.run(sim, ["right", "ki"], [], 1)
	H.idle(sim, 20)
	r.check("Flash Step arrives in front", sim.fighters[0].x, 645.0)
	r.check("and costs 20", sim.fighters[0].ki, 5.0)

	sim = volt_at(300.0, 700.0)
	sim.fighters[1].mark = 100
	H.run(sim, ["right", "ki"], [], 1)
	H.idle(sim, 20)
	r.check("on a Marked foe it passes behind", sim.fighters[0].x, 755.0)
	r.check("and spends the Mark", sim.fighters[1].mark, 0)

	sim = volt_at(900.0, 1170.0)
	sim.fighters[1].mark = 100
	H.run(sim, ["right", "ki"], [], 1)
	H.idle(sim, 20)
	r.check("at the wall it stays in front", sim.fighters[0].x, 1115.0)

func test_rising_arc(r) -> void:
	var sim = volt_at(300.0, 360.0)
	sim.fighters[0].ki = 50.0
	H.run(sim, ["block", "ki"], [], 1)
	H.idle(sim, 12)
	r.check("Rising Arc does 10", sim.fighters[1].hp, 90)
	r.check("and launches", sim.fighters[1].state, "launched")

	sim = volt_at(300.0, 700.0)
	sim.fighters[0].ki = 50.0
	H.run(sim, ["block", "ki"], [], 1)
	H.idle(sim, 30)
	r.check("a missed Arc leaves Volt open", sim.fighters[0].move, "rising_arc")

func test_chain_rush(r) -> void:
	var sim = volt_at(300.0, 360.0)
	sim.fighters[0].ki = 80.0
	H.tap(sim, 0, "kick")
	H.idle(sim, 16)
	var before: int = sim.fighters[1].hp
	H.tap(sim, 0, "ki")
	r.check("Ki in a combo on a Marked foe starts Chain Rush", sim.fighters[0].move, "chain_rush")
	H.idle(sim, 60)
	r.check("three hits do 18", before - sim.fighters[1].hp, 18)
	r.check("the Mark is spent", sim.fighters[1].mark, 0)

static func drop(sim) -> void:
	sim.fighters[0].ki = 100.0
	H.run(sim, ["left", "ki"], [], 1)

func test_thunder_drop(r) -> void:
	var sim = volt_at(300.0, 700.0)
	drop(sim)
	H.idle(sim, 80)
	r.check("Thunder Drop does 28", sim.fighters[1].hp, 72)

	sim = volt_at(300.0, 700.0)
	drop(sim)
	H.idle(sim, 12)
	H.run(sim, [], ["right"], 30)
	H.idle(sim, 30)
	r.check("walking out of it avoids it", sim.fighters[1].hp, 100)

	sim = volt_at(300.0, 700.0)
	drop(sim)
	H.run(sim, [], ["block"], 80)
	r.check("blocked, only 6 gets through", sim.fighters[1].hp, 94)

func test_discharge(r) -> void:
	var sim = volt_at(300.0, 360.0)
	var v = sim.fighters[0]
	v.ki = 100.0
	H.tap(sim, 1, "punch")
	H.idle(sim, 8)
	H.tap(sim, 0, "ki")
	r.check("Discharge costs 45", v.ki, 55.0)
	r.check("and waits 10 s to be ready again", v.sub_cd > 590, true)

func test_thunderclap(r) -> void:
	var sim = volt_at(300.0, 360.0)
	sim.fighters[0].ki = 50.0
	H.run(sim, ["block", "kick"], [], 1)
	H.idle(sim, 14)
	r.check("Thunderclap does 12 to a foe close by", sim.fighters[1].hp, 88)
	r.check("and costs 35 Static", sim.fighters[0].ki < 16.0, true)

	sim = volt_at(300.0, 700.0)
	sim.fighters[0].ki = 50.0
	H.run(sim, ["block", "kick"], [], 1)
	H.idle(sim, 14)
	r.check("Thunderclap misses a foe far away", sim.fighters[1].hp, 100)

func test_overload(r) -> void:
	var sim = volt_at(300.0, 700.0)
	sim.fighters[0].ki = 100.0
	H.idle(sim, 1)
	r.check("a full meter starts Electrical Overload", sim.fighters[0].overload > 0, true)
	H.idle(sim, 302)
	r.check("the surge ends and the meter empties", sim.fighters[0].ki, 0.0)

	sim = volt_at(300.0, 360.0)
	sim.fighters[0].ki = 100.0
	H.idle(sim, 1)
	H.tap(sim, 0, "punch")
	H.idle(sim, 20)
	r.check("Overload adds 3 to a punch", sim.fighters[1].hp, 93)

func test_volt_strikes(r) -> void:
	var sim = volt_at(300.0, 370.0)
	H.run(sim, ["right", "punch"], [], 1)
	H.idle(sim, 25)
	r.check("toward + punch is a Thunder Fist for 8", sim.fighters[1].hp, 92)

	sim = volt_at(300.0, 360.0)
	sim.fighters[0].start_move("uppercut")
	r.check("Volt's uppercut is the Lightning Uppercut", sim.fighters[0].move, "volt_upper")

func test_barrage(r) -> void:
	var sim = volt_at(300.0, 360.0)
	sim.fighters[0].ki = 100.0
	H.idle(sim, 1)
	H.tap(sim, 0, "kick")
	H.idle(sim, 16)
	var before: int = sim.fighters[1].hp
	H.tap(sim, 0, "ki")
	r.check("overloaded, Chain Rush becomes Lightning Barrage", sim.fighters[0].move, "barrage")
	H.idle(sim, 90)
	r.check("Lightning Barrage does 23", before - sim.fighters[1].hp, 23)

func test_volt_sounds(r) -> void:
	var sfx = load("res://scripts/audio/sfx.gd").new()
	var sim = volt_at(300.0, 700.0)
	var heard: Array = []
	for n in 20:
		sim.step([H.inp(["ki"] if n == 0 else []), H.inp([])])
		heard.append_array(sfx.cues(sim))
	sfx.free()
	r.check("Spark Shot zaps once", heard.count("zap"), 1)

func test_cyclone(r) -> void:
	var sim = volt_at(300.0, 340.0)
	var v = sim.fighters[0]
	v.ki = 50.0
	v.state = "air"
	v.y = 40.0
	H.tap(sim, 0, "ki")
	r.check("Ki in the air is Volt Cyclone", v.move, "volt_cyclone")
	r.check("Volt Cyclone costs 30", v.ki, 20.0)
	H.idle(sim, 60)
	r.check("its three hits do 14", sim.fighters[1].hp, 86)

func test_cage(r) -> void:
	var sim = volt_at(300.0, 600.0)
	var v = sim.fighters[0]
	v.ki = 60.0
	H.run(sim, [], [], 1)
	H.run(sim, ["block"], [], 2)
	H.run(sim, ["block", "punch"], [], 1)
	r.check("block + punch casts Electric Cage", v.move, "electric_cage")
	r.check("Electric Cage costs 40", v.ki, 20.0)
	H.idle(sim, 30)
	r.check("it does 6", sim.fighters[1].hp, 94)
	r.check("and holds the foe", sim.fighters[1].state, "hitstun")
	H.idle(sim, 90)
	r.check("then lets go", sim.fighters[1].caged, 0)

func test_spear(r) -> void:
	var sim = volt_at(300.0, 700.0)
	var v = sim.fighters[0]
	v.ki = 50.0
	H.run(sim, ["ki"], [], 70)
	H.idle(sim, 40)
	r.check("a held Ki throws a fully charged spear", sim.fighters[1].hp, 82)
	r.check("Thunder Spear costs 30 in all", v.ki, 20.0)
	r.check("and Marks", sim.fighters[1].mark > 0, true)

func test_dragon(r) -> void:
	var sim = volt_at(300.0, 700.0)
	var v = sim.fighters[0]
	v.ki = 80.0
	H.run(sim, ["block"], [], 2)
	H.run(sim, ["block", "left", "ki"], [], 1)
	r.check("block + away + Ki is Thunder Dragon", v.move, "thunder_dragon")
	r.check("Thunder Dragon costs 60", v.ki, 20.0)
	H.idle(sim, 90)
	r.check("it does 22", sim.fighters[1].hp, 78)
