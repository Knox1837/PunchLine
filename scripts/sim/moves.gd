extends RefCounted
## Move data for the combat sim: pure data, timings in ticks (60 per second).
## startup = wind-up ticks before the hit lands, hold = active ticks, recovery = ticks after.
## launch: null = no launch, else Vector2(x, y) applied to the foe on hit (y > 0 is up).

const CHAIN_LATE := 8   # a chain press is accepted this many ticks into recovery
const BUFFER := 8       # ticks a press made while not actionable stays buffered

const MOVES := {
	"jab": {
		"startup": 6, "hold": 4, "recovery": 9,
		"reach": 80.0, "dmg": 4, "kb": 3.3, "lunge": 3.2, "stop": 4, "stun": 18,
		"launch": null, "next": {"punch": "cross", "kick": "sweep"}, "limb": "h1", "low": false, "max_h": 80.0, "name": "",
	},
	"cross": {
		"startup": 6, "hold": 4, "recovery": 10,
		"reach": 86.0, "dmg": 5, "kb": 4.0, "lunge": 3.9, "stop": 5, "stun": 18,
		"launch": null, "next": {"punch": "uppercut", "kick": "roundhouse"}, "limb": "h2", "low": false, "max_h": 80.0, "name": "",
	},
	"uppercut": {
		"startup": 7, "hold": 5, "recovery": 9,
		"reach": 112.0, "dmg": 8, "kb": 0.0, "lunge": 2.0, "stop": 8, "stun": 0,
		"launch": Vector2(0.6, 12.0), "next": {}, "limb": "h2", "low": false, "max_h": 110.0, "name": "UPPERCUT!",
	},
	"roundhouse": {
		"startup": 8, "hold": 6, "recovery": 13,
		"reach": 99.0, "dmg": 10, "kb": 0.0, "lunge": 2.0, "stop": 9, "stun": 0,
		"launch": Vector2(10.0, 5.0), "next": {}, "limb": "f1", "low": false, "max_h": 80.0, "name": "ROUNDHOUSE!",
	},
	"sweep": {
		"startup": 8, "hold": 5, "recovery": 13,
		"reach": 101.0, "dmg": 7, "kb": 0.0, "lunge": 1.3, "stop": 7, "stun": 0,
		"launch": Vector2(1.4, 4.5), "next": {}, "limb": "f1", "low": true, "max_h": 0.0, "name": "SWEEP!",
	},
	"kick": {
		"startup": 9, "hold": 5, "recovery": 14,
		"reach": 96.0, "dmg": 6, "kb": 4.5, "lunge": 2.0, "stop": 6, "stun": 18,
		"launch": null, "next": {"punch": "cross", "kick": "spin"}, "limb": "f1", "low": false, "max_h": 80.0, "name": "",
	},
	"spin": {
		"startup": 8, "hold": 6, "recovery": 13,
		"reach": 99.0, "dmg": 7, "kb": 5.2, "lunge": 2.6, "stop": 7, "stun": 20,
		"launch": null, "next": {"kick": "axe"}, "limb": "f2", "low": false, "max_h": 80.0, "name": "",
	},
	"axe": {
		"startup": 11, "hold": 7, "recovery": 13,
		"reach": 130.0, "dmg": 11, "kb": 0.0, "lunge": 1.3, "stop": 10, "stun": 0,
		"launch": Vector2(1.5, -1.0), "next": {}, "limb": "f1", "low": false, "max_h": 80.0, "name": "AXE KICK!",
	},
	"throw": {
		"startup": 5, "hold": 4, "recovery": 18,
		"reach": 64.0, "dmg": 12, "kb": 0.0, "lunge": 0.0, "stop": 10, "stun": 0,
		"launch": Vector2(5.0, 9.0), "next": {}, "limb": "h1", "low": false, "max_h": 1.0, "name": "THROW!",
		"throw": true,
	},
	"air_kick": {
		"startup": 5, "hold": 8, "recovery": 6,
		"reach": 84.0, "dmg": 6, "kb": 4.0, "lunge": 0.0, "stop": 5, "stun": 16,
		"launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "",
	},
}

static func combo_scale(combo: int) -> float:
	if combo <= 3:
		return 1.0
	return max(0.5, pow(0.8, combo - 3))
