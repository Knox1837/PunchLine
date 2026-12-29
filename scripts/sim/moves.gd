extends RefCounted
## Move data for the combat sim: pure data, timings in ticks (60 per second).
## startup = wind-up ticks before the hit lands, hold = active ticks, recovery = ticks after.

const CHAIN_LATE := 8   # a chain press is accepted this many ticks into recovery
const BUFFER := 8       # ticks a press made while not actionable stays buffered

const MOVES := {
	"jab": {
		"startup": 6, "hold": 4, "recovery": 9,
		"reach": 80.0, "dmg": 4, "kb": 3.3, "lunge": 3.2, "stop": 4, "stun": 18,
		"launch": null, "next": {}, "limb": "h1", "low": false, "max_h": 80.0, "name": "",
	},
	"kick": {
		"startup": 9, "hold": 5, "recovery": 14,
		"reach": 96.0, "dmg": 6, "kb": 4.5, "lunge": 2.0, "stop": 6, "stun": 18,
		"launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 80.0, "name": "",
	},
}
