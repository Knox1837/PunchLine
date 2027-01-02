extends RefCounted
## Stages: parameters reach the sim, and the default stage keeps the original rules.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Stage := preload("res://scripts/sim/stage.gd")

## Highest point a jump reaches on the given stage.
func _apex(id: String) -> float:
	var sim = Sim.new(id)
	sim.fighters[0].x = 200.0
	sim.fighters[1].x = 700.0
	var top := 0.0
	H.tap(sim, 0, "jump")
	for i in 120:
		sim.step([H.inp([]), H.inp([])])
		top = maxf(top, sim.fighters[0].y)
	return top

## Horizontal distance covered in the 30 ticks after releasing a walk.
func _glide(id: String) -> float:
	var sim = Sim.new(id)
	sim.fighters[0].x = 200.0
	sim.fighters[1].x = 800.0
	H.run(sim, ["right"], [], 30)
	var x0: float = sim.fighters[0].x
	H.idle(sim, 30)
	return sim.fighters[0].x - x0

## A match on the given stage with the fighters placed at these x positions.
func _on(id: String, x0: float, x1: float):
	var sim = Sim.new(id)
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	return sim

## How far Blue slides on in the 40 ticks after a forward dash ends.
func _dash_slide(id: String) -> float:
	var sim = _on(id, 200.0, 800.0)
	var blue = sim.fighters[0]
	H.tap(sim, 0, "right")
	H.tap(sim, 0, "right")
	while blue.state == "dash":
		H.idle(sim, 1)
	var x0: float = blue.x
	H.idle(sim, 40)
	return blue.x - x0

## How far Red is pushed by one jab.
func _jab_push(id: String) -> float:
	var sim = _on(id, 400.0, 460.0)
	H.tap(sim, 0, "punch")
	H.idle(sim, 50)
	return sim.fighters[1].x - 460.0

func test_default_stage_is_original_rules(r) -> void:
	var sim = Sim.new()
	r.check("default stage id", sim.stage_id, "arena")
	r.check("default gravity", sim.fighters[0].gravity, 0.7)
	r.check("default grip", sim.fighters[0].grip, 1.0)

func test_unknown_stage_falls_back(r) -> void:
	r.check("unknown id uses default", Stage.get_stage("nope"), Stage.get_stage(Stage.DEFAULT))

func test_stage_cycle_wraps(r) -> void:
	var id: String = Stage.DEFAULT
	for i in Stage.ORDER.size():
		id = Stage.next_id(id)
	r.check("cycling through every stage returns to the start", id, Stage.DEFAULT)

func test_every_stage_has_required_fields(r) -> void:
	for id in Stage.ORDER:
		var st: Dictionary = Stage.get_stage(id)
		for key in ["name", "tip", "gravity", "grip", "snowballs", "item_interval", "hazard_interval", "hazard_step", "hazard_min", "scene", "sky_top", "sky_bottom", "orb", "hills", "ground", "line"]:
			r.check("%s has %s" % [id, key], st.has(key), true)

func test_stage_survives_reset(r) -> void:
	var sim = Sim.new("moon")
	sim.reset()
	r.check("fighters keep moon gravity after reset", sim.fighters[1].gravity, 0.3)

func test_moon_jumps_higher(r) -> void:
	r.check("moon jump is higher than arena", _apex("moon") > _apex("arena") * 1.5, true)

func test_arena_stops_instantly(r) -> void:
	r.check("no glide on the arena", _glide("arena"), 0.0)

func test_ice_slides(r) -> void:
	r.check("fighter glides a long way after releasing on ice", _glide("ice") > 45.0, true)

func test_dash_slides_on_ice(r) -> void:
	r.check("a dash stops dead on the arena", _dash_slide("arena"), 0.0)
	r.check("a dash slides on across the ice", _dash_slide("ice") > 50.0, true)

func test_block_does_not_stop_a_slide(r) -> void:
	for spec in [["arena", false], ["ice", true]]:
		var sim = _on(spec[0], 200.0, 800.0)
		H.run(sim, ["right"], [], 30)
		H.run(sim, ["block"], [], 5)
		r.check("%s: still moving 5 ticks into a block" % spec[0], sim.fighters[0].vx > 2.0, spec[1])

func test_landing_slides_on_ice(r) -> void:
	for spec in [["arena", false], ["ice", true]]:
		var sim = _on(spec[0], 200.0, 800.0)
		var blue = sim.fighters[0]
		H.run(sim, ["right", "jump"], [], 6)
		while blue.y > 0.0:
			H.run(sim, ["right"], [], 1)
		var x0: float = blue.x
		H.idle(sim, 20)
		r.check("%s: slides on after landing a jump" % spec[0], blue.x - x0 > 20.0, spec[1])

func test_hits_push_further_on_ice(r) -> void:
	r.check("a jab sends its target sliding on ice", _jab_push("ice") > _jab_push("arena") * 1.5, true)

func test_attacks_carry_momentum_on_ice(r) -> void:
	for spec in [["arena", false], ["ice", true]]:
		var sim = _on(spec[0], 200.0, 800.0)
		var blue = sim.fighters[0]
		H.run(sim, ["right"], [], 30)
		var x0: float = blue.x
		H.tap(sim, 0, "punch")
		H.idle(sim, 10)
		r.check("%s: a walking jab keeps sliding forward" % spec[0], blue.x - x0 > 20.0, spec[1])

func test_skid_only_on_ice(r) -> void:
	for spec in [["arena", false], ["ice", true]]:
		var sim = _on(spec[0], 200.0, 800.0)
		H.run(sim, ["right"], [], 30)
		r.check("%s: walking is not a skid" % spec[0], sim.fighters[0].skid, false)
		H.idle(sim, 5)
		r.check("%s: coasting after a walk is a skid" % spec[0], sim.fighters[0].skid, spec[1])

func test_ice_still_reaches_full_speed(r) -> void:
	var sim = Sim.new("ice")
	sim.fighters[0].x = 200.0
	sim.fighters[1].x = 800.0
	H.run(sim, ["right"], [], 40)
	r.check("ice walk reaches full speed", sim.fighters[0].vx, 4.5)

func test_idle_fighters_stay_put_on_every_stage(r) -> void:
	for id in Stage.ORDER:
		var sim = Sim.new(id)
		H.idle(sim, 300)
		r.check("%s: idle fighters do not drift" % id, [sim.fighters[0].x, sim.fighters[1].x], [300.0, 600.0])
