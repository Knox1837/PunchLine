extends RefCounted
## Item drops: schedule, pickup effects, expiry, and that the default stage has none.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Items := preload("res://scripts/sim/items.gd")

## A moon match with both fighters parked in the corners, away from every drop spot.
func _quiet(id: String = "moon"):
	var sim = Sim.new(id)
	sim.fighters[0].x = 30.0
	sim.fighters[1].x = 870.0
	return sim

func _until_drop(sim) -> void:
	for i in 1200:
		H.idle(sim, 1)
		if not sim.items.is_empty():
			return

## A quiet moon match run until its next drop, which is of the given kind.
func _dropped(kind: String):
	var sim = _quiet()
	sim.item_count = Items.KINDS.find(kind)
	_until_drop(sim)
	return sim

func test_arena_has_no_items(r) -> void:
	var sim = _quiet("arena")
	H.idle(sim, 2000)
	r.check("arena never drops items", sim.items.size(), 0)

func test_first_drop_comes_on_schedule_at_the_first_spot(r) -> void:
	var sim = _quiet()
	_until_drop(sim)
	r.check("first drop kind", sim.items[0].kind, Items.KINDS[0])
	r.check("first drop x", sim.items[0].x, Items.SPOTS[0])
	r.check("drop arrives on schedule", sim.tick, 900)

func test_item_falls_to_the_floor(r) -> void:
	var sim = _quiet()
	_until_drop(sim)
	H.idle(sim, 200)
	r.check("item rests on the floor", sim.items[0].y, 0.0)

func test_drops_take_turns(r) -> void:
	var sim = _quiet()
	var kinds := []
	for n in Items.KINDS.size() + 1:
		_until_drop(sim)
		kinds.append(sim.items[0].kind)
		H.idle(sim, Items.TTL + 1)
	r.check("kinds come in order and start over", kinds, Items.KINDS + [Items.KINDS[0]])
	r.check("every other drop is a weapon", range(Items.KINDS.size()).all(func(n): return (Items.KINDS[n] in Items.WEAPONS) == (n % 2 == 0)), true)

func test_senzu_heals_and_caps(r) -> void:
	var sim = _dropped("senzu")
	sim.fighters[0].hp = 60
	sim.fighters[1].hp = 90
	sim.items[0].y = 0.0
	sim.fighters[0].x = sim.items[0].x
	H.idle(sim, 1)
	r.check("senzu heals", sim.fighters[0].hp, 85)
	r.check("item is consumed", sim.items.size(), 0)
	r.check("other fighter untouched", sim.fighters[1].hp, 90)

func test_senzu_never_exceeds_full(r) -> void:
	var sim = _dropped("senzu")
	sim.fighters[1].hp = 95
	sim.items[0].y = 0.0
	sim.fighters[1].x = sim.items[0].x
	H.idle(sim, 1)
	r.check("hp capped at 100", sim.fighters[1].hp, 100)

func test_orb_restores_ki(r) -> void:
	var sim = _dropped("orb")
	r.check("the drop is an orb", sim.items[0].kind, "orb")
	sim.items[0].y = 0.0
	sim.fighters[0].ki = 10.0
	sim.fighters[0].x = sim.items[0].x
	H.idle(sim, 1)
	r.check("orb restores ki", sim.fighters[0].ki, 50.0)

func test_airborne_fighter_misses_a_floor_item(r) -> void:
	var sim = _quiet()
	_until_drop(sim)
	sim.items[0].y = 0.0
	sim.fighters[0].x = sim.items[0].x
	sim.fighters[0].y = 200.0
	sim.fighters[0].state = "air"
	sim.fighters[0].vy = 0.0
	H.idle(sim, 1)
	r.check("item still there", sim.items.size(), 1)

func test_unclaimed_item_expires_then_next_drop_comes(r) -> void:
	var sim = _quiet()
	_until_drop(sim)
	H.idle(sim, Items.TTL + 1)
	r.check("item expired", sim.items.size(), 0)
	_until_drop(sim)
	r.check("next drop is the next kind", sim.items[0].kind, Items.KINDS[1])

func test_floored_fighter_cannot_pick_up(r) -> void:
	var sim = _dropped("senzu")
	sim.items[0].y = 0.0
	sim.fighters[0].hp = 60
	sim.fighters[0].x = sim.items[0].x
	sim.fighters[0].state = "down"
	sim.fighters[0].t = 0
	H.idle(sim, 1)
	r.check("a knocked-down fighter leaves the item", [sim.items.size(), sim.fighters[0].hp], [1, 60])
	H.idle(sim, 80)
	r.check("and takes it once back on its feet", [sim.items.size(), sim.fighters[0].hp], [0, 85])

func test_reset_clears_items(r) -> void:
	var sim = _quiet()
	_until_drop(sim)
	sim.reset()
	r.check("no items after reset", sim.items.size(), 0)
	r.check("schedule restarts", sim.item_timer, 0)

func test_bot_walks_to_a_useful_item(r) -> void:
	var AI := preload("res://scripts/ai/ai.gd")
	var sim = Sim.new("moon")
	sim.fighters[0].x = 100.0
	sim.fighters[1].x = 800.0
	sim.fighters[0].hp = 40
	sim.items.append({"kind": "senzu", "x": 300.0, "y": 0.0, "vy": 0.0, "ttl": 500})
	var bot = AI.new()
	var moved := 0
	for i in 60:
		var inp: Dictionary = bot.read(sim.fighters[0], sim.fighters[1], sim)
		moved += 1 if inp.right else 0
	r.check("a hurt bot heads right for the senzu", moved > 40, true)

func test_bot_ignores_an_item_it_does_not_need(r) -> void:
	var AI := preload("res://scripts/ai/ai.gd")
	var sim = Sim.new("moon")
	sim.fighters[0].x = 100.0
	sim.fighters[1].x = 800.0
	sim.items.append({"kind": "senzu", "x": 300.0, "y": 0.0, "vy": 0.0, "ttl": 500})
	r.check("a healthy bot does not want a senzu", AI.new()._wanted_item(sim.fighters[0], sim.fighters[1], sim), null)
