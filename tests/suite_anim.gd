extends RefCounted
## Animation layer: attack clips stay in step with the sim's move timings.

const H := preload("res://tests/helpers.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")

func test_every_strike_is_extended_on_contact(r) -> void:
	for move in Moves.MOVES:
		var mv: Dictionary = Moves.MOVES[move]
		var j: int = Anim.LIMB[mv.limb]
		var idle: Array = Anim.POSES.idle
		var before: Array = Anim.attack_pose(move, mv.startup * 0.5, idle)
		var contact: Array = Anim.attack_pose(move, mv.startup, idle)
		var hip := Vector2(contact[2], contact[3])
		var reach := hip.distance_to(Vector2(contact[j], contact[j + 1]))
		var wound := Vector2(before[2], before[3]).distance_to(Vector2(before[j], before[j + 1]))
		if Anim.BLADES.has(move):
			# A cut is wound up overhead or behind, the arms at full stretch: what
			# has to come forward is the blade's point.
			var rest := Vector2(Anim.GUARD, 0.0)
			var b0: Vector2 = Anim.blade_at(move, mv.startup * 0.5, rest)
			var b1: Vector2 = Anim.blade_at(move, mv.startup, rest)
			reach = Anim.point(contact, b1.x, b1.y).x
			wound = Anim.point(before, b0.x, b0.y).x
		r.check("anim: %s extends from wind-up to contact" % move, contact[j] > 25.0 and reach > wound, true)

func test_chain_blends_from_current_pose(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var anim = Anim.new()
	var p = sim.fighters[0]
	p.start_move("jab")
	p.t = 6
	anim.update(p, sim)
	var hand: float = anim.pose[4]
	p.start_move("cross")
	anim.update(p, sim)
	r.check("anim: chained move starts from the previous pose", is_equal_approx(anim.pose[4], hand), true)

func test_ko_leaves_loser_lying_down(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var anim = Anim.new()
	sim.fighters[1].hp = 1
	H.tap(sim, 0, "punch")
	for i in 120:
		H.idle(sim, 1)
		anim.update(sim.fighters[1], sim)
	r.check("anim: KO'd fighter ends flat", absf(anim.rot - Anim.LYING) < 0.05, true)

# Where the katana's point is, ahead of the Ninja's feet, `at` ticks along a Flash Cut's timeline.
func _flash_point(at: float) -> float:
	var b: Vector2 = Anim.power_blade("flash_cut", at, Vector2(Anim.GUARD, 0.0))
	return Anim.point(Anim.sample(Anim.POWERS.flash_cut, at, Anim.POSES.ready, true), b.x, b.y).x

func test_flash_cut_keeps_the_cut_for_the_stage(r) -> void:
	# The cutscene sits between the wind-up and the dash (see Anim._flash_at).
	var shown := []
	for at in range(Ninja.FLASH_WIND, Ninja.FLASH_WIND + Ninja.FLASH_CUT + 1):
		if _flash_point(at) > 0.0:
			shown.append(at)
	r.check("anim: the cutscene only draws the blade, its point still behind the Ninja", shown, [])
	r.check("anim: the dash swings it through", _flash_point(Ninja.FLASH_WIND + Ninja.FLASH_CUT + Ninja.FLASH_TRAVEL) > 60.0, true)
	var home: float = wrapf(Anim.POWER_BLADES.flash_cut[-1][1] - Anim.SHEATHED, -180.0, 180.0)
	r.check("anim: the clip ends with the move, the blade back in its scabbard", [Anim.POWERS.flash_cut[-1][0], home], [float(Ninja.FLASH_CUT + Ninja.FLASH_END), 0.0])

func test_a_guarded_flash_cut_is_not_sheathed(r) -> void:
	var sim = H.sim_at(400.0, 460.0)
	var anim = Anim.new()
	var p = sim.fighters[0]
	p.start_move("flash_blocked")
	p.state = "power"
	var nearest := 180.0   # degrees between the blade and its scabbard
	for t in Ninja.FLASH_BLOCKED + 1:
		p.t = t
		anim.update(p, sim)
		nearest = minf(nearest, absf(wrapf(anim.blade - Anim.SHEATHED, -180.0, 180.0)))
	r.check("anim: a guarded cut never lays the blade back along the scabbard", nearest > 45.0, true)
	r.check("anim: its clip ends with the move, the blade out at guard", [Anim.POWERS.flash_blocked[-1][0], anim.blade], [float(Ninja.FLASH_BLOCKED), Anim.GUARD])
