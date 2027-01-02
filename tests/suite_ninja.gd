extends RefCounted
## The Ninja: katana cuts in place of punches, a pouch of kunai on the Ki button,
## a shadow gauge that buys a Shadow Clone, and a Substitution for a combo breaker.

const H := preload("res://tests/helpers.gd")
const Sim := preload("res://scripts/sim/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Roster := preload("res://scripts/sim/roster.gd")
const Ninja := preload("res://scripts/fighters/ninja/rules.gd")
const Weapons := preload("res://scripts/sim/weapons.gd")
const Items := preload("res://scripts/sim/items.gd")
const AI := preload("res://scripts/ai/ai.gd")
const Anim := preload("res://scripts/anim/anim.gd")
const Sfx := preload("res://scripts/audio/sfx.gd")

const NB := ["ninja", "brawler"]

## A match on the plain stage: Blue is the Ninja unless told otherwise.
func _match(x0: float, x1: float, picks: Array = NB):
	var sim = Sim.new("arena", picks)
	sim.fighters[0].x = x0
	sim.fighters[1].x = x1
	return sim

## The same, with Blue's clone already out on the far side of Red.
func _with_clone(x0: float, x1: float, picks: Array = NB):
	var sim = _match(x0, x1, picks)
	Ninja.summon(sim.fighters[0], sim.fighters[1], sim)
	return sim

## Steps the match. Each player's keys are given as {tick: keys}; the keys under
## -1 are held throughout. Returns every event seen.
func _play(sim, ticks: int, blue: Dictionary = {}, red: Dictionary = {}) -> Array:
	var seen := []
	for i in ticks:
		sim.step([H.inp(blue.get(i, []) + blue.get(-1, [])), H.inp(red.get(i, []) + red.get(-1, []))])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	return seen

## Red attacks on the first tick; Blue presses Ki as soon as it is caught.
func _escape(sim, red: Array = ["punch"], ticks: int = 40) -> Array:
	var seen := []
	var pressed := false
	for i in ticks:
		var go: bool = not pressed and sim.fighters[0].state in ["hitstun", "launched"]
		pressed = pressed or go
		sim.step([H.inp(["ki"] if go else []), H.inp(red if i == 0 else [])])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
	return seen

func _of(seen: Array, type: String) -> Array:
	return seen.filter(func(ev): return ev.type == type)

func _item(kind: String, x: float) -> Dictionary:
	return {"kind": kind, "x": x, "y": 0.0, "vy": 0.0, "ttl": 500}

## The moves Blue goes through, in order.
func _moves(sim, ticks: int, blue: Dictionary) -> Array:
	var out := []
	for i in ticks:
		sim.step([H.inp(blue.get(i, [])), H.inp([])])
		var m: String = sim.fighters[0].move
		if m != "" and (out.is_empty() or out[-1] != m):
			out.append(m)
	return out

# --- the character -----------------------------------------------------------

func test_the_roster(r) -> void:
	var sim = Sim.new()
	r.check("a match starts with two Brawlers", sim.fighters.map(func(g): return [g.kit_id, g.hp, g.ki, g.pouch]), [["brawler", 100, 25.0, 0], ["brawler", 100, 25.0, 0]])
	sim = _match(300.0, 600.0)
	var f = sim.fighters[0]
	r.check("the Ninja has less health, no Ki, an empty gauge and a full pouch", [f.kit_id, f.hp, f.max_hp, f.ki, f.shadow, f.pouch], ["ninja", 90, 90, 0.0, 0.0, 1])
	r.check("its opponent is untouched by the pick", [sim.fighters[1].kit_id, sim.fighters[1].hp], ["brawler", 100])
	r.check("only the Ninja has a jump to make in the air", [Roster.KITS.brawler.air_jumps, Roster.KITS.ninja.air_jumps], [0, 1])
	r.check("picking wraps around the roster", [Roster.next_id("brawler"), Roster.next_id("ninja"), Roster.next_id("volt"), Roster.next_id("kicker"), Roster.next_id("cinder")], ["ninja", "volt", "kicker", "cinder", "brawler"])
	sim.reset()
	r.check("a rematch keeps the picks", sim.fighters.map(func(g): return [g.kit_id, g.hp]), [["ninja", 90], ["brawler", 100]])

func test_punches_are_cuts(r) -> void:
	for spec in [[["punch"], "slash"], [["right", "punch"], "draw_cut"], [["left", "punch"], "cleave"],
			[["kick"], "kick"], [["right", "kick"], "knee"], [["left", "kick"], "flip"], [["punch", "kick"], "throw"]]:
		var sim = _match(300.0, 600.0)
		_play(sim, 1, {0: spec[0]})
		r.check("%s is the %s" % ["+".join(spec[0]), spec[1]], [sim.fighters[0].state, sim.fighters[0].move], ["attack", spec[1]])
	r.check("a jump punch is an air slash", _moves(_match(300.0, 600.0), 14, {0: ["jump"], 10: ["punch"]}), ["air_slash"])
	r.check("a dash punch is a dash cut", _moves(_match(300.0, 600.0), 6, {0: ["right"], 2: ["right"], 4: ["punch"]}), ["dash_cut"])
	r.check("punch then kick a tick apart is still a throw", _moves(_match(300.0, 600.0), 3, {0: ["punch"], 1: ["punch", "kick"]}), ["slash", "throw"])

func test_the_katana_string(r) -> void:
	var presses := {0: ["punch"], 4: ["punch"], 8: ["punch"]}
	var sim = _match(400.0, 470.0)
	r.check("three punches: slash, cut, rising cut", _moves(sim, 80, presses), ["slash", "cut", "rising"])
	r.check("it does the damage of all three", sim.fighters[1].hp, 100 - 5 - 6 - 10)
	var fists = _match(400.0, 470.0, ["brawler", "brawler"])
	r.check("the Brawler's string is unchanged", _moves(fists, 80, presses), ["jab", "cross", "uppercut"])
	r.check("and does less", fists.fighters[1].hp, 100 - 4 - 5 - 8)

func test_every_cut_is_slower_longer_and_heavier(r) -> void:
	var odd := []
	var f = _match(300.0, 600.0).fighters[0]
	for fist in f.kit.swap:
		var a: Dictionary = Moves.MOVES[fist]
		var b: Dictionary = Moves.MOVES[f.kit.swap[fist]]
		var fair: bool = b.startup > a.startup and f.total_ticks(b) > f.total_ticks(a) + 2 and b.reach > a.reach and b.dmg > a.dmg
		if not fair or not b.get("sword", false) or b.next != a.next or b.launch != a.launch:
			odd.append(fist)
	r.check("each cut trades speed for reach and damage, and chains like the punch it replaces", odd, [])

# --- the pouch ---------------------------------------------------------------

func test_ki_button_throws_from_the_pouch(r) -> void:
	var sim = _match(300.0, 600.0)
	_play(sim, Weapons.RELEASE - 1, {0: ["ki"]})
	r.check("Ki winds up a throw", [sim.fighters[0].state, sim.fighters[0].move, sim.thrown.size(), sim.fighters[0].pouch], ["power", "kunai_throw", 0, 1])
	_play(sim, 1)
	r.check("the blade leaves the pouch", [sim.thrown.size(), sim.fighters[0].pouch, sim.fighters[0].weapon], [1, 0, ""])
	var hits := _of(_play(sim, 60), "weapon_hit")
	r.check("the whole volley lands as one hit of 16", [hits.size(), sim.fighters[1].hp], [1, 100 - 16])
	r.check("and builds no shadow", sim.fighters[0].shadow, 0.0)
	sim = _match(300.0, 600.0)
	_play(sim, 60, {0: ["ki"]}, {-1: ["block"]})
	r.check("a blocked one chips for 3", sim.fighters[1].hp, 97)

## Throws one kunai and runs until it has landed.
func _land_kunai(sim, red: Array = []) -> void:
	for i in 60:
		sim.step([H.inp(["ki"] if i == 0 else []), H.inp(red)])
		if sim.events.any(func(ev): return ev.type == "weapon_hit"):
			return

func test_a_rasengan_is_formed_with_block_and_ki(r) -> void:
	var sim = _match(300.0, 600.0)
	var blue = sim.fighters[0]
	blue.shadow = 50.0
	_play(sim, Ninja.RASEN_FORM, {0: ["block", "ki"]})
	r.check("block + Ki forms it, for shadow", [blue.rasengan > 0, blue.shadow, blue.pouch], [true, 50.0 - Ninja.RASEN_COST, 1])
	H.idle(sim, Ninja.RASEN_HOLD)
	r.check("it does not last", blue.rasengan, 0)
	sim = _match(300.0, 370.0)
	blue = sim.fighters[0]
	blue.shadow = 50.0
	_play(sim, 40, {0: ["block", "ki"]}, {4: ["punch"]})
	r.check("a hit while forming stops it and keeps the gauge", [blue.rasengan, blue.shadow], [0, 50.0])
	blue.rasengan = 100
	_play(sim, 40, {}, {0: ["punch"]})
	r.check("and a hit scatters one already formed", blue.rasengan, 0)

func test_punch_drives_the_rasengan_in(r) -> void:
	for red in [[], ["block"]]:
		var sim = _match(300.0, 380.0)
		sim.fighters[0].rasengan = 100
		var hits := _of(_play(sim, 30, {0: ["punch"]}, {-1: red}), "hit")
		var dmg: int = int(Moves.MOVES.rasengan.chip if red else Moves.MOVES.rasengan.dmg)
		r.check("%s Rasengan" % ("a blocked" if red else "an unguarded"), [hits.map(func(ev): return ev.move), sim.fighters[1].hp, sim.fighters[0].rasengan], [["rasengan"], 100 - dmg, 0])

func test_the_rasengan_combos_out_of_a_teleport(r) -> void:
	var sim = _match(150.0, 600.0)
	var blue = sim.fighters[0]
	blue.rasengan = Ninja.RASEN_HOLD
	_land_kunai(sim, ["block"])
	r.check("kunai are thrown with it in hand", [sim.fighters[1].hp, blue.rasengan > 0], [97, true])
	var seen := _play(sim, 40, {0: ["ki"], 8: ["punch"]})
	var hits := _of(seen, "hit")
	r.check("guard dropped: teleport, then punch, and it lands", hits.map(func(ev): return [ev.move, ev.blocked]), [["rasengan", false]])

func test_an_unguarded_kunai_with_a_rasengan_in_hand_sets_off_the_ambush(r) -> void:
	for spec in [[100, [], "kunai"], [100, ["block"], ""], [0, [], ""]]:
		var sim = _match(150.0, 600.0)
		sim.fighters[0].rasengan = spec[0]
		_land_kunai(sim, spec[1])
		r.check("cutscene with %d ticks of Rasengan, red holding %s" % [spec[0], spec[1]], sim.cine.get("kind", ""), spec[2])
	for x in [600.0, Sim.LEFT + Sim.MARGIN]:
		var sim = _match(x + 450.0 if x < 0.0 else 150.0, x)
		var blue = sim.fighters[0]
		var red = sim.fighters[1]
		blue.rasengan = Ninja.RASEN_HOLD
		H.idle(sim, 1)   # they turn to face each other
		_land_kunai(sim)
		_play(sim, Ninja.MARK_WARP)
		r.check("foe at %d: the Ninja appears above and behind" % x, [(blue.x - red.x) * red.face, blue.y - red.y, blue.face], [-Ninja.MARK_STEP, Ninja.MARK_HEIGHT, red.face])
		var seen := _play(sim, Ninja.MARK_CUT - Ninja.MARK_WARP)
		var hits := _of(seen, "hit")
		r.check("foe at %d: and the Rasengan lands as the second hit" % x, [hits.map(func(ev): return [ev.move, ev.blocked, ev.combo]), red.hp, blue.rasengan, sim.cine], [[["air_rasengan", false, 2]], 100 - 16 - 16, 0, {}])

func test_ki_teleports_to_a_kunai_that_lands(r) -> void:
	for red in [[], ["block"]]:
		var title: String = "a blocked kunai" if red else "a kunai that hits"
		var sim = _match(150.0, 600.0)
		_land_kunai(sim, red)
		var blue = sim.fighters[0]
		r.check("%s offers a teleport" % title, [blue.can_warp(), blue.x], [true, 150.0])
		var foe = sim.fighters[1]
		var seen := []
		var gap := 0.0
		var facing := 0
		for i in 10:
			seen.append_array(_play(sim, 1, {0: ["ki"]} if i == 0 else {}, {-1: red}))
			if gap == 0.0 and not _of(seen, "warp").is_empty():
				# Blue threw from the left, so behind is the right. A guard turns to follow.
				gap = blue.x - foe.x
				facing = blue.face
		r.check("%s: Ki teleports there instead of throwing" % title, [_of(seen, "warp").size(), _of(seen, "weapon_throw").size(), blue.pouch], [1, 0, 0])
		r.check("%s: the Ninja is behind the foe, facing its back" % title, [absf(gap - Ninja.WARP_STEP) < 8.0, facing], [true, -1])

func test_the_teleport_has_a_window_and_a_cooldown(r) -> void:
	var sim = _match(150.0, 600.0)
	var blue = sim.fighters[0]
	_land_kunai(sim)
	H.idle(sim, sim.freeze + Ninja.WARP_WINDOW)
	blue.pouch = 1
	var seen := _play(sim, 2, {0: ["ki"]})
	r.check("too late, Ki just throws again", [_of(seen, "warp").size(), blue.move, blue.x], [0, "kunai_throw", 150.0])
	sim = _match(150.0, 600.0)
	blue = sim.fighters[0]
	_land_kunai(sim)
	_play(sim, 40, {10: ["ki"]})
	r.check("using it starts the cooldown", blue.warp_cd > 0, true)
	blue.x = 150.0
	blue.pouch = 1
	_land_kunai(sim)
	r.check("so the next kunai offers nothing", [blue.warp, blue.can_warp()], [0, false])

func test_only_the_ninja_teleports(r) -> void:
	var sim = _match(150.0, 600.0, ["brawler", "brawler"])
	sim.fighters[0].weapon = "kunai"
	_play(sim, 40, {0: ["punch"]})
	r.check("a Brawler's kunai offers no teleport", [sim.fighters[1].hp, sim.fighters[0].warp], [90, 0])

func test_the_kunai_returns_after_ten_seconds(r) -> void:
	var sim = _match(100.0, 800.0)
	sim.fighters[1].grace = 900   # the blades fly through, so nothing pauses the clock
	var refill := int(Roster.KITS.ninja.refill)
	_play(sim, Weapons.RELEASE, {0: ["ki"]})
	r.check("one throw empties the pouch", [refill, sim.fighters[0].pouch, sim.fighters[0].refills.size()], [600, 0, 1])
	_play(sim, 30, {20: ["ki"]})
	r.check("an empty pouch throws nothing", [sim.fighters[0].state, sim.fighters[0].refills.size()], ["normal", 1])
	_play(sim, refill - 31)
	r.check("it is not back before its time", sim.fighters[0].pouch, 0)
	_play(sim, 1)
	r.check("and returns 10 s after it was thrown", [sim.fighters[0].pouch, sim.fighters[0].refills], [1, []])

func test_the_volley_is_hard_to_jump(r) -> void:
	var clean := []
	for at in 60:
		var sim = _match(250.0, 600.0)
		_play(sim, 100, {0: ["ki"]}, {at: ["jump"]})
		if sim.fighters[1].hp == 100:
			clean.append(at)
	r.check("only a few jump timings clear it (%s)" % str(clean), clean.size() > 0 and clean.size() <= 8, true)

func test_flash_cut_takes_the_key_from_the_teleport(r) -> void:
	for spec in [["right", "flash_cut", Ninja.FLASH_COST], ["left", "clone_cast", Ninja.FULL]]:
		var sim = _match(150.0, 600.0)
		var blue = sim.fighters[0]
		blue.shadow = spec[2]
		_land_kunai(sim)
		H.idle(sim, sim.freeze)
		var seen := _play(sim, 3, {0: [spec[0], "ki"]})
		r.check("%s + Ki after a hit starts %s, not a teleport" % spec.slice(0, 2), [blue.move, _of(seen, "warp").size(), blue.warp], [spec[1], 0, 0])
	var poor = _match(150.0, 600.0)
	_land_kunai(poor)
	H.idle(poor, poor.freeze)
	r.check("with no gauge for it, the press still teleports", _of(_play(poor, 3, {0: ["right", "ki"]}), "warp").size(), 1)

func test_a_teleport_behind_a_cornered_foe_makes_room(r) -> void:
	var sim = _match(450.0, Sim.LEFT + Sim.MARGIN)
	H.idle(sim, 1)
	_land_kunai(sim)
	H.idle(sim, sim.freeze)
	_play(sim, 2, {0: ["ki"]})
	var blue = sim.fighters[0]
	var red = sim.fighters[1]
	r.check("the Ninja is still behind", (blue.x - red.x) * red.face < 0.0, true)

func test_a_kunai_drop_refills_the_pouch(r) -> void:
	var sim = _match(200.0, 870.0)
	var f = sim.fighters[0]
	sim.items.append(_item("kunai", 200.0))
	H.idle(sim, 1)
	r.check("a full pouch leaves the kunai lying", [sim.items.size(), f.pouch, f.weapon], [1, 1, ""])
	f.pouch = 0
	f.refills = [120, 240]
	H.idle(sim, 1)
	r.check("an empty one is filled at once", [sim.items.size(), f.pouch, f.refills, f.weapon], [0, 1, [], ""])

# --- Petal Rain --------------------------------------------------------------

## Blue double jumps and presses Ki; runs until the kunai bursts.
func _cast_rain(sim, red: Dictionary = {}) -> Array:
	return _play(sim, 24 + Ninja.RAIN_CAST, {0: ["jump"], 16: ["jump"], 24: ["ki"]}, red)

## Long enough for the cutscene, the warning and every blade.
const RAIN_OUT := Ninja.RAIN_CUT + Ninja.RAIN_WARN + Ninja.RAIN_FALL + 40   # and their hit-stop

func test_ki_after_a_double_jump_brings_the_petal_rain(r) -> void:
	var sim = _match(300.0, 420.0)
	var blue = sim.fighters[0]
	_play(sim, 25, {0: ["jump"], 16: ["jump"], 24: ["ki"]})
	var height: float = blue.y
	r.check("Ki above the foe starts it", [blue.move, blue.state], ["petal_rain", "power"])
	_play(sim, Ninja.RAIN_CAST - 2)
	r.check("the Ninja hangs until the kunai bursts", [blue.y, blue.pouch], [height, 1])
	_play(sim, 1)
	r.check("the burst takes the kunai and holds the fight", [blue.pouch, blue.refills.size(), sim.cine.get("kind", ""), sim.rains.size()], [0, 1, "rain", 1])
	sim = _match(300.0, 420.0)
	_play(sim, 17, {0: ["jump"], 16: ["ki"]})
	r.check("a single jump is not enough", sim.fighters[0].move == "petal_rain", false)
	sim = _match(300.0, 420.0)
	sim.fighters[0].pouch = 0
	_cast_rain(sim)
	r.check("nor is an empty pouch", [sim.fighters[0].move == "petal_rain", sim.rains.size()], [false, 0])

func test_the_petal_rain_cannot_be_blocked(r) -> void:
	for red in [[], ["block"]]:
		var title: String = "a guarded rain" if red else "an unguarded rain"
		var sim = _match(300.0, 420.0)
		var blue = sim.fighters[0]
		blue.rasengan = Ninja.RASEN_HOLD
		var seen := _cast_rain(sim, {-1: red})
		seen.append_array(_play(sim, RAIN_OUT, {}, {-1: red}))
		r.check("%s does its full damage" % title, sim.fighters[1].hp, 84)
		r.check("%s offers no teleport and keeps the Rasengan" % title, [blue.warp, blue.rasengan > 0, sim.cine, sim.rains], [0, true, {}, []])
		r.check("%s: Ki afterwards does not teleport" % title, _of(_play(sim, 10, {0: ["ki"]}), "warp").size(), 0)

func test_the_petal_rain_pelts_until_the_last_blade(r) -> void:
	var sim = _match(300.0, 420.0)
	var red = sim.fighters[1]
	_cast_rain(sim)
	var cuts: Array = []   # [tick of the rain, health after, state, the last one]
	for n in RAIN_OUT:
		var t: int = sim.rains[0].t if not sim.rains.is_empty() else -1
		for ev in _play(sim, 1, {}, {-1: ["right"] if not cuts.is_empty() else []}):
			if ev.type == "rain_hit":
				cuts.append([t + 1, red.hp, red.state, ev.final])
	var from: int = Ninja.RAIN_WARN + Ninja.RAIN_LAND
	r.check("it cuts as the blades come down", cuts.map(func(c): return c[0]), [from, from + 6, from + 12, from + 18, Ninja.RAIN_WARN + Ninja.RAIN_LAST])
	r.check("for a little each time, and the rest at the end", cuts.map(func(c): return c[1]), [98, 96, 94, 92, 84])
	r.check("the foe cannot walk out between cuts", cuts.map(func(c): return c[2]), ["hitstun", "hitstun", "hitstun", "hitstun", "launched"])
	r.check("only the last one floors it", cuts.map(func(c): return c[3]), [false, false, false, false, true])
	r.check("and it ends knocked down", [red.knocked_away or red.state in ["down", "getup", "normal"], sim.rains], [true, []])

func test_the_petal_rain_mark_stays_put(r) -> void:
	var sim = _match(300.0, 420.0)
	var red = sim.fighters[1]
	_cast_rain(sim)
	var mark: float = sim.rains[0].x
	_play(sim, RAIN_OUT, {}, {-1: ["right"]})
	r.check("it is laid where the foe stood", mark, 420.0)
	r.check("and walking off it escapes", [red.hp, red.x - mark > Ninja.RAIN_REACH], [100, true])

func test_a_hit_before_the_burst_keeps_the_kunai(r) -> void:
	var sim = _match(300.0, 420.0)
	var blue = sim.fighters[0]
	_play(sim, 27, {0: ["jump"], 16: ["jump"], 24: ["ki"]})
	blue.take_hit(sim.fighters[1], {"stun": 20, "kb": 4.0, "stop": 0}, 5, sim)
	_play(sim, RAIN_OUT)
	r.check("no rain comes", [blue.pouch, sim.rains.size(), sim.fighters[1].hp], [1, 0, 100])

func test_the_petal_rain_hurts_a_clone(r) -> void:
	var sim = _match(400.0, 420.0, ["ninja", "ninja"])
	Ninja.summon(sim.fighters[1], sim.fighters[0], sim)
	var seen := _cast_rain(sim)
	seen.append_array(_play(sim, RAIN_OUT))
	r.check("a clone under it is cut down", [_of(seen, "clone_end").map(func(ev): return ev.struck), sim.clones.size()], [[true], 0])

func test_the_bot_gets_out_of_the_petal_rain(r) -> void:
	for x in [420.0, Sim.WIDTH - Sim.MARGIN, 0.0]:
		var cornered: bool = x == 0.0
		var at: float = Sim.LEFT + Sim.MARGIN if cornered else x
		var sim = _match(at + (120.0 if cornered else -120.0), at)
		var red = sim.fighters[1]
		var bot = AI.new()
		_cast_rain(sim)
		for i in RAIN_OUT:
			sim.step([H.inp([]), bot._mind_rain(red, sim, Sim.no_input())])
			bot.mind_rain = true   # whatever the roll was
		r.check("from %d the CPU walks clear" % at, red.hp, 100)
	var late = _match(300.0, 420.0)
	var caught = AI.new()
	_cast_rain(late)
	_play(late, Ninja.RAIN_CUT + Ninja.RAIN_WARN - 8)
	caught._mind_rain(late.fighters[1], late, Sim.no_input())
	caught.mind_rain = true
	var keys: Dictionary = caught._mind_rain(late.fighters[1], late, Sim.no_input())
	r.check("with no time left it runs all the same", [keys.right, keys.block], [true, false])

# --- the shadow gauge --------------------------------------------------------

func test_shadow_builds_from_sword_hits_only(r) -> void:
	var sim = _match(400.0, 470.0)
	_play(sim, 14, {0: ["punch"]})
	r.check("a slash that lands builds shadow", sim.fighters[0].shadow, Ninja.GAIN)
	r.check("the Ninja never has Ki; the Brawler it hit gains some as before", [sim.fighters[0].ki, sim.fighters[1].ki], [0.0, 29.0])
	r.check("six cuts fill the gauge", ceili(Ninja.FULL / Ninja.GAIN), 6)
	sim = _match(400.0, 470.0)
	_play(sim, 16, {0: ["kick"]})
	r.check("a kick that lands builds none", [sim.fighters[1].hp, sim.fighters[0].shadow], [94, 0.0])
	sim = _match(400.0, 470.0)
	_play(sim, 14, {0: ["punch"]}, {-1: ["block"]})
	r.check("nor does a blocked slash", [sim.fighters[1].hp, sim.fighters[0].shadow], [99, 0.0])
	sim = _match(400.0, 460.0)
	_play(sim, 12, {}, {0: ["punch"]})
	r.check("nor does being hit", [sim.fighters[0].hp, sim.fighters[0].shadow, sim.fighters[0].ki, sim.fighters[1].ki], [86, 0.0, 0.0, 31.0])

func test_pickups_suit_the_ninja(r) -> void:
	var sim = _match(200.0, 870.0)
	var f = sim.fighters[0]
	sim.items.append(_item("orb", 200.0))
	H.idle(sim, 1)
	r.check("an orb fills the shadow gauge instead of Ki", [f.shadow, f.ki], [Items.ORB_KI, 0.0])
	f.hp = 80
	sim.items.append(_item("senzu", 200.0))
	H.idle(sim, 1)
	r.check("a senzu heals no further than the Ninja's own maximum", f.hp, 90)

# --- the Shadow Clone --------------------------------------------------------

func test_casting_the_clone(r) -> void:
	var sim = _match(300.0, 500.0)
	var f = sim.fighters[0]
	f.shadow = Ninja.FULL
	_play(sim, Ninja.CAST - 1, {0: ["left", "ki"]})
	r.check("away + Ki with a full gauge begins the cast", [f.state, f.move, sim.clones.size(), f.shadow], ["power", "clone_cast", 0, Ninja.FULL])
	var seen := _play(sim, 1)
	r.check("the clone steps out beyond the foe and the gauge is spent", [sim.clones.size(), sim.clones[0].body.x, f.shadow], [1, 700.0, 0.0])
	r.check("it is announced", _of(seen, "clone_spawn").map(func(ev): return [ev.i, ev.x]), [[0, 700.0]])
	_play(sim, Ninja.CAST_TICKS - Ninja.CAST)
	r.check("the Ninja is free again when the cast ends", f.state, "normal")

func test_the_cast_needs_a_full_gauge_and_the_away_key(r) -> void:
	for spec in [[Ninja.FULL, ["ki"], "kunai_throw"], [Ninja.FULL - 1.0, ["left", "ki"], "kunai_throw"], [Ninja.FULL, ["left", "ki"], "clone_cast"]]:
		var sim = _match(300.0, 500.0)
		sim.fighters[0].shadow = spec[0]
		_play(sim, 1, {0: spec[1]})
		r.check("shadow %d, %s: %s" % [spec[0], "+".join(spec[1]), spec[2]], sim.fighters[0].move, spec[2])
	var again = _with_clone(300.0, 500.0)
	again.fighters[0].shadow = Ninja.FULL
	_play(again, 30, {0: ["left", "ki"]})
	r.check("there is only ever one clone", [again.clones.size(), again.fighters[0].shadow], [1, Ninja.FULL])

# --- Flash Cut ---------------------------------------------------------------

func test_flash_cut_needs_half_a_gauge_and_the_toward_key(r) -> void:
	for spec in [[Ninja.FLASH_COST, ["right", "ki"], "flash_cut"], [Ninja.FLASH_COST - 1.0, ["right", "ki"], "kunai_throw"], [Ninja.FLASH_COST, ["ki"], "kunai_throw"], [Ninja.FULL, ["left", "ki"], "clone_cast"]]:
		var sim = _match(300.0, 500.0)
		sim.fighters[0].shadow = spec[0]
		_play(sim, 1, {0: spec[1]})
		r.check("shadow %d, %s: %s" % [spec[0], "+".join(spec[1]), spec[2]], sim.fighters[0].move, spec[2])

func test_flash_cut_cuts_through_and_comes_out_behind(r) -> void:
	var sim = _match(300.0, 500.0)
	var f = sim.fighters[0]
	f.shadow = Ninja.FULL
	_play(sim, Ninja.FLASH_END + Ninja.FLASH_CUT + Ninja.FLASH_STOP + 2, {0: ["right", "ki"]})   # the cutscene and the hit each hold everything still
	r.check("it lands for 16", sim.fighters[1].hp, 100 - Ninja.FLASH_DMG)
	r.check("half the gauge is spent and the Ninja is behind the foe, facing it", [f.shadow, f.x > sim.fighters[1].x, f.face], [Ninja.FULL - Ninja.FLASH_COST, true, -1])
	r.check("and free again", f.state, "normal")

func test_flash_cut_slips_what_is_thrown(r) -> void:
	var sim = _match(300.0, 900.0)
	var f = sim.fighters[0]
	f.shadow = Ninja.FULL
	_play(sim, Ninja.FLASH_WIND + Ninja.FLASH_CUT + 2, {0: ["right", "ki"]})
	r.check("untouchable by shots only while it travels", [f.slips(), f.invulnerable()], [true, false])

func test_a_guarded_flash_cut_is_chip_and_leaves_the_ninja_open(r) -> void:
	var sim = _match(300.0, 500.0)
	var f = sim.fighters[0]
	f.shadow = Ninja.FULL
	var held := {-1: ["block"]}
	var reach := 0   # ticks until the cut meets the guard
	var seen := _play(sim, 1, {0: ["right", "ki"]}, held)
	while _of(seen, "flash_hit").is_empty() and reach < Ninja.FLASH_END + Ninja.FLASH_CUT:
		seen = _play(sim, 1, {}, held)
		reach += 1
	r.check("chip only, and the Ninja stays in front of the guard", [sim.fighters[1].hp, f.x < sim.fighters[1].x], [100 - 2, true])
	_play(sim, Ninja.FLASH_BLOCKED - 1, {}, held)
	r.check("it reels there, the blade knocked back", [f.state, f.move], ["power", "flash_blocked"])
	_play(sim, 1, {}, held)
	r.check("and is free again with nothing sheathed", [f.state, reach + Ninja.FLASH_BLOCKED < Ninja.FLASH_END + Ninja.FLASH_CUT], ["normal", true])

func test_a_hit_in_the_wind_up_keeps_the_gauge(r) -> void:
	var sim = _match(400.0, 460.0)
	sim.fighters[0].shadow = Ninja.FULL
	var seen := _play(sim, 40, {0: ["right", "ki"]}, {0: ["punch"]})
	r.check("a jab stops it and nothing is spent", [_of(seen, "flash_cut").size(), sim.fighters[0].shadow], [0, Ninja.FULL])

func test_flash_cut_misses_an_invulnerable_foe(r) -> void:
	var sim = _match(300.0, 500.0)
	sim.fighters[0].shadow = Ninja.FULL
	sim.fighters[1].grace = 100
	var seen := _play(sim, Ninja.FLASH_END + Ninja.FLASH_CUT + 2, {0: ["right", "ki"]})
	r.check("no damage and no hit event", [sim.fighters[1].hp, _of(seen, "flash_hit").size()], [100, 0])

# How many ticks a bot takes to start `move`, over many tries, or -1 if it never does.
func _bot_starts(move: String, picks: Array, setup: Callable) -> bool:
	seed(7)
	for attempt in 40:
		var sim = _match(150.0, 600.0 if move != "flash_cut" else 350.0, picks)
		setup.call(sim)
		var bot = AI.new()
		for n in 120:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), Sim.no_input()])
			if sim.fighters[0].move == move:
				return true
	return false

func test_the_bot_uses_the_big_moves(r) -> void:
	r.check("Flash Cut", _bot_starts("flash_cut", ["ninja", "brawler"], func(sim): sim.fighters[0].shadow = 60.0), true)
	for spec in [["blast", 30.0], ["kame_fire", 40.0], ["laser", 60.0], ["powerup", 10.0], ["volcano", 100.0], ["bomb_throw", 100.0]]:
		r.check(spec[0], _bot_starts(spec[0], ["brawler", "ninja"], func(sim): sim.fighters[0].ki = spec[1]), true)

func test_the_cast_can_be_stopped(r) -> void:
	var sim = _match(400.0, 460.0)
	sim.fighters[0].shadow = Ninja.FULL
	var seen := _play(sim, 40, {0: ["left", "ki"]}, {0: ["punch"]})
	r.check("a jab during the cast stops it", [sim.clones.size(), _of(seen, "clone_spawn").size(), sim.fighters[0].hp], [0, 0, 86])
	r.check("and the gauge is kept for another try", sim.fighters[0].shadow, Ninja.FULL)

func test_the_clone_repeats_a_cut(r) -> void:
	var sim = _with_clone(400.0, 470.0)
	_play(sim, Ninja.DELAY, {0: ["punch"]})
	r.check("the clone waits", sim.clones[0].body.state, "normal")
	_play(sim, 1)
	r.check("then starts the same cut", [sim.clones[0].body.state, sim.clones[0].body.move], ["attack", "slash"])
	sim = _with_clone(400.0, 470.0)
	var hits := _of(_play(sim, 50, {0: ["punch"]}), "hit")
	r.check("both cuts land, the clone's from behind", hits.map(func(ev): return [ev.move, ev.clone, ev.dir, ev.combo]), [["slash", false, 1, 1], ["slash", true, -1, 2]])
	r.check("the clone's does half the damage", sim.fighters[1].hp, 100 - 5 - 3)
	r.check("its hit joins the string", sim.fighters[1].chain_hits, 2)
	r.check("nothing builds shadow while a clone is out", sim.fighters[0].shadow, 0.0)

func test_the_clone_strikes_behind_a_guard(r) -> void:
	var sim = _with_clone(400.0, 470.0)
	var hits := _of(_play(sim, 50, {0: ["punch"]}, {-1: ["block"]}), "hit")
	r.check("the guard stops the Ninja but not the clone", hits.map(func(ev): return [ev.clone, ev.blocked]), [[false, true], [true, false]])
	r.check("chip, then the clone's cut", sim.fighters[1].hp, 100 - 1 - 3)

func test_the_clone_copies_ground_strikes_only(r) -> void:
	var sim = _with_clone(400.0, 450.0)
	var swung := false
	for i in 40:
		sim.step([H.inp(["punch", "kick"] if i == 0 else []), H.inp([])])
		swung = swung or (not sim.clones.is_empty() and sim.clones[0].body.state == "attack")
	r.check("the throw lands", sim.fighters[1].hp, 100 - 12)
	r.check("the clone does not repeat a throw", swung, false)
	sim = _with_clone(400.0, 700.0)
	for i in 50:
		sim.step([H.inp(["jump"] if i == 0 else (["punch"] if i == 10 else [])), H.inp([])])
		swung = swung or sim.clones[0].body.state == "attack"
	r.check("nor an air attack", swung, false)

func test_the_clone_has_health_of_its_own(r) -> void:
	var sim = _with_clone(400.0, 470.0)
	var shade = sim.clones[0].body
	r.check("a clone has health of its own", [shade.hp, shade.max_hp], [Ninja.HP, Ninja.HP])
	var seen := _play(sim, 20, {}, {0: ["right", "punch"]})
	r.check("holding the way to the clone turns Red on it; an elbow hurts it, and it stays", [sim.clones.size(), _of(seen, "clone_hit").map(func(ev): return ev.hp)], [1, [Ninja.HP - 6]])
	r.check("it reels, shoved back", [shade.state, shade.x > 540.0], ["hitstun", true])
	r.check("neither the Ninja nor its gauge feels it", [sim.fighters[0].hp, sim.fighters[0].shadow, sim.fighters[1].ki], [90, 0.0, 25.0])
	_play(sim, Ninja.STAGGER)
	r.check("and it is soon on its feet again", shade.state, "normal")

func test_enough_hits_end_the_clone(r) -> void:
	var sim = _with_clone(400.0, 470.0)
	var seen := _play(sim, 45, {}, {0: ["right", "punch"], 4: ["punch"], 8: ["punch"]})
	r.check("elbow and cross wear it down", _of(seen, "clone_hit").map(func(ev): return ev.hp), [Ninja.HP - 6, Ninja.HP - 11])
	r.check("and the uppercut ends it", [sim.clones.size(), _of(seen, "clone_end").map(func(ev): return ev.struck)], [0, [true]])
	var heavy: Array = Moves.MOVES.keys().filter(func(m): return int(Moves.MOVES[m].dmg) >= Ninja.HP)
	r.check("only the Guillotine, the Supernova, the cleave or the Rasengan does it at once", heavy, ["guillotine", "supernova", "cleave", "rasengan", "air_rasengan"])

func test_a_hit_stops_the_clone_repeating(r) -> void:
	# Red's elbow reaches the clone on the tick it starts to repeat the Ninja's cut.
	var sim = _with_clone(400.0, 470.0)
	var seen := _play(sim, 50, {0: ["punch"]}, {0: ["right", "punch"]})
	r.check("struck as it starts its cut, the clone drops it", [_of(seen, "clone_hit").size(), _of(seen, "hit").filter(func(ev): return ev.clone).size()], [1, 0])
	# And while it reels it does not hear the Ninja's next one.
	sim = _with_clone(400.0, 470.0)
	_play(sim, 9, {}, {0: ["right", "punch"]})
	var shade = sim.clones[0].body
	r.check("the clone is reeling", shade.state, "hitstun")
	var repeats := func() -> bool:
		var swung := false
		for i in 40:
			sim.step([H.inp(["punch"] if i == 0 else []), H.inp([])])
			swung = swung or shade.state == "attack"
		return swung
	r.check("a cut made while it reels is not repeated", repeats.call(), false)
	r.check("the next one is", repeats.call(), true)

func test_the_clone_can_be_guarded_by_facing_it(r) -> void:
	# Blue's own cut falls short; its clone is pinned against the wall behind Red.
	var sim = _with_clone(950.0, 1100.0)
	r.check("the clone stands at the wall", sim.clones[0].body.x, Sim.WIDTH - Sim.MARGIN)
	var guard := {-1: ["right"]}
	for i in range(2, 40):
		guard[i] = ["block"]
	var hits := _of(_play(sim, 40, {0: ["punch"]}, guard), "hit")
	r.check("turned to face it, Red blocks the clone's cut", hits.map(func(ev): return [ev.clone, ev.blocked, ev.get("parried", false)]), [[true, true, false]])
	r.check("for chip only, and the clone stays", [sim.fighters[1].hp, sim.clones.size()], [99, 1])

func test_a_parry_dispels_the_clone(r) -> void:
	var sim = _with_clone(950.0, 1100.0)
	var land := 1 + Ninja.DELAY + int(Moves.MOVES.slash.startup)   # the step the clone's cut lands on
	var seen := _play(sim, 40, {0: ["punch"]}, {-1: ["right"], land - 3: ["block"], land - 2: ["block"], land - 1: ["block"]})
	r.check("a parried clone is gone", [sim.clones.size(), _of(seen, "clone_end").map(func(ev): return ev.struck)], [0, [true]])
	r.check("the parry is reported as the clone's", _of(seen, "hit").map(func(ev): return [ev.clone, ev.get("parried", false)]), [[true, true]])
	r.check("Red earns its Ki, and the Ninja is not stunned by it", [sim.fighters[1].ki, sim.fighters[1].hp, sim.fighters[0].state], [55.0, 100, "normal"])

func test_what_is_thrown_hurts_the_clone(r) -> void:
	var sim = _with_clone(300.0, 430.0)
	sim.fighters[1].weapon = "kunai"
	var seen := _play(sim, 30, {}, {0: ["right", "punch"]})
	r.check("Red turns and throws its kunai at the clone", _of(seen, "weapon_throw").size(), 1)
	r.check("which is used up on it, for the damage a kunai does", [sim.thrown.size(), sim.clones.size(), _of(seen, "clone_hit").map(func(ev): return ev.hp)], [0, 1, [Ninja.HP - Weapons.DMG]])
	r.check("the Ninja is not hurt", sim.fighters[0].hp, 90)
	sim = _with_clone(300.0, 430.0)
	var blast := {"x": 500.0, "y": 70.0, "vx": 12.0, "owner": 1}
	sim.projectiles.append(blast.duplicate())
	seen = _play(sim, 20)
	r.check("a Ki blast is used up on it too, for less", [sim.projectiles.size(), _of(seen, "clone_hit").map(func(ev): return ev.hp)], [0, [Ninja.HP - Ninja.SHOT]])
	sim.clones[0].body.hp = Ninja.SHOT
	sim.projectiles.append(blast.duplicate())
	seen = _play(sim, 20)
	r.check("and the last of its health ends it", [sim.clones.size(), _of(seen, "clone_end").map(func(ev): return ev.struck)], [0, [true]])
	sim = _with_clone(300.0, 430.0)
	var red = sim.fighters[1]
	red.face = 1
	red.state = "power"
	red.move = "kame_fire"
	red.t = 0
	seen = _play(sim, 20)
	r.check("a Kamehameha ends a fresh clone at once", [sim.clones.size(), _of(seen, "clone_hit").size(), _of(seen, "clone_end").map(func(ev): return ev.struck)], [0, 0, [true]])

func test_the_clone_fades(r) -> void:
	var sim = _with_clone(300.0, 600.0)
	_play(sim, Ninja.LIFE - 1)
	r.check("it lasts its 5 s", sim.clones.size(), 1)
	var seen := _play(sim, 1)
	r.check("then fades without being struck", [sim.clones.size(), _of(seen, "clone_end").map(func(ev): return ev.struck)], [0, [false]])
	sim = _with_clone(400.0, 450.0)
	_play(sim, 20, {}, {0: ["punch", "kick"]})
	r.check("it fades when the Ninja is thrown", [sim.fighters[0].state, sim.clones.size()], ["launched", 0])
	sim = _with_clone(400.0, 470.0)
	sim.fighters[1].hp = 1
	_play(sim, 20, {0: ["punch"]})
	r.check("and when the match is won", [sim.winner, sim.clones.size()], ["Blue wins", 0])
	sim = _with_clone(300.0, 600.0)
	sim.reset()
	r.check("a rematch starts with none", sim.clones.size(), 0)

func test_two_ninjas_two_clones(r) -> void:
	var sim = _match(300.0, 600.0, ["ninja", "ninja"])
	Ninja.summon(sim.fighters[0], sim.fighters[1], sim)
	Ninja.summon(sim.fighters[1], sim.fighters[0], sim)
	H.idle(sim, 30)
	r.check("each Ninja keeps its own clone", [sim.clones.size(), sim.clone_of(0).owner, sim.clone_of(1).owner], [2, 0, 1])
	r.check("each stands behind the other Ninja", [sim.clone_of(0).body.x > 600.0, sim.clone_of(1).body.x < 300.0], [true, true])
	r.check("each fighter is up against the other's", [sim.shade_against(sim.fighters[0]) == sim.clone_of(1).body, sim.shade_against(sim.fighters[1]) == sim.clone_of(0).body], [true, true])

# --- the double jump ---------------------------------------------------------

## The highest Blue's feet get while it plays these keys.
func _apex(sim, ticks: int, blue: Dictionary) -> float:
	var top := 0.0
	for i in ticks:
		sim.step([H.inp(blue.get(i, [])), H.inp([])])
		top = maxf(top, sim.fighters[0].y)
	return top

func test_the_ninja_jumps_twice(r) -> void:
	var sim = _match(300.0, 700.0)
	var seen := _play(sim, 70, {0: ["jump"], 15: ["jump"], 25: ["jump"]})
	r.check("a second press in the air is a second jump, and a third is nothing", _of(seen, "jump").map(func(ev): return ev.get("air", false)), [false, true])
	r.check("it is down again", sim.fighters[0].y, 0.0)
	seen = _play(sim, 20, {0: ["jump"], 15: ["jump"]})
	r.check("and landing gives the second jump back", _of(seen, "jump").map(func(ev): return ev.get("air", false)), [false, true])
	var once := _apex(_match(300.0, 700.0), 60, {0: ["jump"]})
	var twice := _apex(_match(300.0, 700.0), 60, {0: ["jump"], 22: ["jump"]})
	r.check("two jumps go about half as high again as one", [once < 125.0, twice > 180.0, twice < 210.0], [true, true, true])
	sim = _match(300.0, 700.0, ["brawler", "ninja"])
	seen = _play(sim, 30, {0: ["jump"], 15: ["jump"]})
	r.check("the Brawler has no second jump", _of(seen, "jump").size(), 1)

func test_the_second_jump_turns_and_allows_another_air_string(r) -> void:
	# Blue jumps over Red, then jumps again on the far side.
	var sim = _match(380.0, 400.0)
	_play(sim, 26, {-1: ["right"], 0: ["jump"]})
	var p = sim.fighters[0]
	r.check("past Red, the Ninja still faces the way it jumped", [p.x > 400.0, p.y > 0.0, p.face], [true, true, 1])
	_play(sim, 1, {0: ["jump"]})
	r.check("the second jump turns it to face Red", p.face, -1)
	var starts := func(keys: Dictionary) -> int:
		var duel = _match(300.0, 700.0)
		var n := 0
		for i in 45:
			duel.step([H.inp(keys.get(i, [])), H.inp([])])
			n += 1 if duel.fighters[0].move == "air_slash" and duel.fighters[0].t == 0 else 0
		return n
	r.check("one jump allows one air string", starts.call({0: ["jump"], 6: ["punch"], 34: ["punch"]}), 1)
	r.check("a second jump allows a second", starts.call({0: ["jump"], 6: ["punch"], 32: ["jump"], 34: ["punch"]}), 2)

func test_the_second_jump_stays_on_screen(r) -> void:
	var sim = Sim.new("moon", NB)
	var top := _apex(sim, 200, {0: ["jump"], 20: ["jump"]})
	r.check("on the Moon it stops short of the top of the screen", [top > 250.0, top <= sim.fighters[0].AIR_TOP], [true, true])
	sim = Sim.new("moon", NB)
	_play(sim, 70, {0: ["jump"]})
	var falling: float = sim.fighters[0].vy
	_play(sim, 1, {0: ["jump"]})
	r.check("but late in a fall it still lifts the Ninja", [falling < 0.0, sim.fighters[0].vy > 0.0], [true, true])

# --- the Substitution --------------------------------------------------------

func test_substitution_escapes_a_string(r) -> void:
	var sim = _match(400.0, 460.0)
	var blue = sim.fighters[0]
	var red = sim.fighters[1]
	var seen := []
	for i in 40:
		sim.step([H.inp(["ki"] if blue.state == "hitstun" else []), H.inp(["punch"] if i == 0 else [])])
		seen.append_array(sim.events.map(func(ev): return ev.duplicate()))
		if not _of(seen, "substitute").is_empty():
			break
	r.check("Ki while being hit is a Substitution", _of(seen, "substitute").map(func(ev): return ev.i), [0])
	r.check("the Ninja lands a step behind its attacker, facing it", [blue.x > red.x, absf(blue.x - red.x - Ninja.SUB_STEP) < 12.0, blue.face], [true, true, -1])
	r.check("untouchable while it lands", [blue.state, blue.move, blue.invulnerable()], ["power", "substitute", true])
	r.check("Red is not knocked back, as a Ki burst would", red.state != "hitstun", true)
	r.check("the fight holds still long enough to see where it went", sim.freeze, Ninja.SUB_STOP)
	H.idle(sim, sim.freeze + Ninja.SUB_TICKS)
	r.check("it can act again after the landing", [blue.state, blue.hp], ["normal", 86])

func test_substitution_has_a_cooldown(r) -> void:
	var sim = _match(400.0, 460.0)
	var blue = sim.fighters[0]
	_escape(sim)
	r.check("it is on cooldown once used", blue.sub_cd > 0, true)
	sim.fighters[0].x = 400.0
	sim.fighters[1].x = 460.0
	var seen := _escape(sim, ["punch"], 30)
	r.check("so the next string cannot be escaped", [_of(seen, "substitute").size(), blue.hp < 86], [0, true])
	blue.state = "hitstun"
	blue.sub_cd = 1
	r.check("not ready", blue.can_burst(), false)
	blue.sub_cd = 0
	r.check("ready when the cooldown has run out", blue.can_burst(), true)
	sim = _match(400.0, 460.0)
	_escape(sim)
	var left: int = sim.fighters[0].sub_cd
	H.idle(sim, left)
	r.check("which takes 12 s in all", [Ninja.SUB_COOLDOWN, sim.fighters[0].sub_cd], [720, 0])

func test_substitution_with_no_room_behind(r) -> void:
	var sim = _match(1100.0, 1160.0)
	_escape(sim)
	var blue = sim.fighters[0]
	var red = sim.fighters[1]
	r.check("with a wall behind the attacker, the Ninja lands out in front instead", [blue.x < red.x, absf(red.x - blue.x - Ninja.SUB_AWAY) < 12.0, blue.face], [true, true, 1])

func test_substitution_out_of_a_launch(r) -> void:
	var sim = _match(400.0, 450.0)
	var seen := _escape(sim, ["punch", "kick"], 40)
	var blue = sim.fighters[0]
	r.check("thrown into the air, the Ninja substitutes to the floor", [_of(seen, "substitute").size(), blue.y, blue.state], [1, 0.0, "normal"])
	r.check("having taken the throw's damage", blue.hp, 90 - 12)

func test_ki_does_nothing_else_for_the_ninja(r) -> void:
	var sim = _match(300.0, 600.0)
	sim.fighters[0].pouch = 0
	for keys in [["ki"], ["block", "ki"], ["left", "ki"], ["jump", "ki"]]:
		_play(sim, 3, {0: keys})
		r.check("%s with an empty pouch and gauge starts no power" % "+".join(keys), sim.fighters[0].state == "power", false)
		sim.reset()
		sim.fighters[0].pouch = 0

# --- how it looks and sounds -------------------------------------------------

func test_the_ninja_is_animated(r) -> void:
	var cuts: Array = Roster.KITS.ninja.swap.values()
	r.check("anim: every cut has a clip and a blade track", cuts.filter(func(m): return not (Anim.ATTACKS.has(m) and Anim.BLADES.has(m))), [])
	var cast: Array = Anim.POWERS.clone_cast
	r.check("anim: the cast is keyed on the tick the clone appears and ends with the cast", [cast.any(func(k): return k[0] == float(Ninja.CAST)), cast[-1][0]], [true, float(Ninja.CAST_TICKS)])
	r.check("anim: the landing lasts as long as the Substitution", Anim.POWERS.substitute[-1][0], float(Ninja.SUB_TICKS))
	var off := []
	for spec in [["slash", ["punch"]], ["draw_cut", ["right", "punch"]], ["cleave", ["left", "punch"]]]:
		var sim = _match(300.0, 700.0)
		var anim = Anim.new()
		var p = sim.fighters[0]
		for i in 30:
			sim.step([H.inp(spec[1] if i == 0 else []), H.inp([])])
			anim.update(p, sim)
			if p.move == spec[0] and p.t == int(Moves.MOVES[spec[0]].startup):
				var out: float = anim.tip(p).x - p.x
				if absf(out - float(Moves.MOVES[spec[0]].reach)) > 30.0:
					off.append([spec[0], out])
	r.check("anim: at contact the blade's point is about as far out as the cut reaches", off, [])
	# A cut is a swing, not a thrust: the blade turns a long way into contact.
	var rest := Vector2(Anim.GUARD, 0.0)
	var stabs := cuts.filter(func(m): return absf(Anim.blade_at(m, Moves.MOVES[m].startup, rest).x - Anim.blade_at(m, Moves.MOVES[m].startup * 0.5, rest).x) < 90.0)
	r.check("anim: every cut swings the blade a quarter turn or more into contact", stabs, [])
	var duel = _match(300.0, 700.0)
	var held = Anim.new()
	for i in 20:
		duel.step([H.inp([]), H.inp([])])
		held.update(duel.fighters[0], duel)
	var hands := Vector2(held.pose[4], held.pose[5]).distance_to(Vector2(held.pose[6], held.pose[7]))
	r.check("anim: at rest both hands are on the hilt", absf(hands - Anim.HILT) < 1.0, true)
	for i in int(Moves.MOVES.slash.startup) + 1:
		duel.step([H.inp(["punch"] if i == 0 else []), H.inp([])])
		held.update(duel.fighters[0], duel)
	r.check("anim: a cut trails a crescent, from the blade's point to nearer the hilt", [held.trail.is_empty(), held.trail.all(func(q): return q.has("inner"))], [false, true])
	H.idle(duel, 30)
	for i in 8:
		duel.step([H.inp(["kick"] if i == 0 else []), H.inp([])])
		held.update(duel.fighters[0], duel)
	r.check("anim: a kick takes the second hand off the hilt", [duel.fighters[0].move, held.grip < 0.1], ["kick", true])
	var flier = _match(300.0, 700.0)
	var spun = Anim.new()
	var most := 0.0
	for i in 42:
		flier.step([H.inp(["jump"] if i in [0, 15] else []), H.inp([])])
		if flier.events.any(func(ev): return ev.type == "jump" and ev.get("air", false)):
			spun.on_air_jump()
		spun.update(flier.fighters[0], flier)
		most = maxf(most, absf(spun.rot))
	r.check("anim: the second jump turns a somersault and comes out of it upright", [most > 3.0, absf(spun.rot) < 0.2, flier.fighters[0].y > 0.0], [true, true, true])

func test_the_ninja_is_heard(r) -> void:
	var heard := []
	var sfx = Sfx.new()
	var sim = _match(400.0, 470.0)
	sim.step([H.inp([]), H.inp([])])
	r.check("sfx: starting on 90 health is not heard as damage", sfx.cues(sim), [])
	for i in 60:
		sim.step([H.inp(["punch"] if i in [0, 4, 8] else []), H.inp([])])
		heard.append_array(sfx.cues(sim))
	r.check("sfx: cuts are heard as slashes, the launcher as a heavy hit", heard.filter(func(c): return c in ["slash", "heavy", "punch"]), ["slash", "slash", "heavy"])
	r.check("sfx: a blade is heard cutting the air, not a fist", [heard.count("blade"), heard.count("swish")], [3, 0])
	heard = []
	sim = _match(400.0, 460.0)
	sim.fighters[0].shadow = Ninja.FULL
	sfx.cues(sim)
	for i in 60:
		var caught: bool = sim.fighters[0].state == "hitstun"
		sim.step([H.inp(["ki"] if caught else []), H.inp(["punch"] if i == 0 else [])])
		heard.append_array(sfx.cues(sim))
	r.check("sfx: a Substitution is heard", heard.has("substitute"), true)
	heard = []
	sim = _match(300.0, 600.0)
	sim.fighters[0].shadow = Ninja.FULL
	sfx.cues(sim)
	for i in Ninja.CAST + Ninja.LIFE:
		sim.step([H.inp(["left", "ki"] if i == 0 else []), H.inp([])])
		heard.append_array(sfx.cues(sim))
	r.check("sfx: the clone is heard arriving and leaving", heard.filter(func(c): return c.begins_with("clone")), ["clone_spawn", "clone_end"])
	heard = []
	sim = _with_clone(400.0, 470.0)
	sfx.cues(sim)
	for i in 12:
		sim.step([H.inp([]), H.inp(["right", "punch"] if i == 0 else [])])
		heard.append_array(sfx.cues(sim))
	sfx.free()
	r.check("sfx: a hit on the clone is heard", heard.filter(func(c): return c.begins_with("clone")), ["clone_hit"])

# --- the CPU -----------------------------------------------------------------

func test_bot_knows_what_a_ninja_needs(r) -> void:
	var sim = _match(100.0, 800.0)
	var f = sim.fighters[0]
	var wants := func(kind: String) -> bool:
		sim.items = [_item(kind, 300.0)]
		return AI.new()._wanted_item(f, sim.fighters[1], sim) != null
	r.check("a full pouch needs no kunai", wants.call("kunai"), false)
	f.pouch = 0
	r.check("an empty pouch does", wants.call("kunai"), true)
	r.check("an empty gauge wants the orb", wants.call("orb"), true)
	f.shadow = 60.0
	r.check("a well-filled one does not", wants.call("orb"), false)
	r.check("a healthy Ninja leaves the senzu", wants.call("senzu"), false)
	f.hp = 70
	r.check("a hurt one fetches it", wants.call("senzu"), true)

func test_bot_plays_the_ninja(r) -> void:
	var threw := 0
	var cast := 0
	for n in 6:
		seed(700 + n)
		var sim = _match(150.0, 750.0)
		var bot = AI.new()
		var seen := 0
		for i in 300:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
			seen += sim.events.filter(func(ev): return ev.type == "weapon_throw").size()
		threw += 1 if seen >= 1 else 0
		seed(800 + n)
		sim = _match(150.0, 750.0)
		sim.fighters[0].shadow = Ninja.FULL
		bot = AI.new()
		seen = 0
		for i in 120:
			sim.step([bot.read(sim.fighters[0], sim.fighters[1], sim), H.inp([])])
			seen += sim.events.filter(func(ev): return ev.type == "clone_spawn").size()
		cast += 1 if seen == 1 else 0
	r.check("a Ninja bot throws from its pouch in most matches", threw >= 5, true)
	r.check("and casts its clone once the gauge is full", cast >= 5, true)

func test_bot_turns_on_a_clone(r) -> void:
	var cut := 0
	for n in 6:
		seed(900 + n)
		var sim = _with_clone(400.0, 470.0)
		var bot = AI.new()
		var struck := false
		for i in 120:
			sim.step([H.inp([]), bot.read(sim.fighters[1], sim.fighters[0], sim)])
			struck = struck or sim.events.any(func(ev): return ev.type == "clone_hit")
		cut += 1 if struck else 0
	r.check("a bot with a clone at its back turns and strikes it", cut >= 5, true)

func test_bot_escapes_with_a_substitution(r) -> void:
	var escaped := 0
	for n in 6:
		seed(1000 + n)
		var sim = _match(400.0, 460.0, ["brawler", "ninja"])
		var bot = AI.new()
		bot.level = "hard"
		var red = sim.fighters[1]
		var seen := false
		# Blue mashes a string into a Ninja that only wakes up three hits in.
		for i in 90:
			sim.step([H.inp(["punch"] if i % 2 == 0 else []), bot.read(red, sim.fighters[0], sim) if red.chain_hits >= 3 else H.inp([])])
			seen = seen or sim.events.any(func(ev): return ev.type == "substitute")
		escaped += 1 if seen else 0
	r.check("three hits into a string, a Ninja bot substitutes out", escaped >= 5, true)
