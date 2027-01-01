extends RefCounted
## Move data for the combat sim: pure data, timings in ticks (60 per second).
## startup = wind-up ticks before the hit lands, hold = active ticks, recovery = ticks after.
## launch: null = no launch, else Vector2(x, y) applied to the foe on hit (y > 0 is up).

const CHAIN_LATE := 8   # a chain press is accepted this many ticks into recovery
const BUFFER := 8       # ticks a press made while not actionable stays buffered
# The air moves that flow into each other; the slam ends the flight instead.
const AIR := ["air_punch", "air_kick", "air_rush", "air_spin", "air_flip"]

const MOVES := {
	"ricochet": {"signature": true, "startup": 2, "hold": 18, "recovery": 30, "reach": 80.0, "dmg": 11, "chip": 6, "blast": true, "kb": 26.0, "lunge": 0.0, "stop": 10, "stun": 14, "launch": Vector2(8.0, 7.0), "next": {}, "limb": "f1", "low": false, "max_h": 110.0, "name": "RICOCHET!", "air": true, "linger": true, "flat": true, "drift": 16.0},
	"heel_drop": {"startup": 6, "hold": 60, "recovery": 0, "reach": 90.0, "dmg": 12, "kb": 0.0, "lunge": 0.0, "stop": 10, "stun": 0, "launch": Vector2(2.5, -3.0), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "HEEL DROP!", "air": true, "linger": true, "drift": 4.0, "rehit": [7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60]},
	"barrage": {"signature": true, "temper": 3.0, "startup": 8, "hold": 28, "recovery": 0, "reach": 108.0, "dmg": 3, "kb": 0.8, "lunge": 1.5, "stop": 4, "stun": 22, "launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 100.0, "name": "", "rehit": [15, 22, 29], "into": "barrage_end", "drift": 0.9},
	"barrage_end": {"signature": true, "temper": 3.0, "startup": 6, "hold": 6, "recovery": 20, "reach": 108.0, "dmg": 6, "kb": 0.0, "lunge": 1.5, "stop": 4, "stun": 0, "launch": Vector2(9.0, 6.0), "next": {}, "limb": "f1", "low": false, "max_h": 100.0, "name": "BARRAGE!"},
	"snap": {"startup": 8, "hold": 4, "recovery": 11, "reach": 96.0, "dmg": 4, "kb": 3.3, "lunge": 2.0, "stop": 6, "stun": 18, "launch": null, "next": {"punch": "cross", "kick": "sweep"}, "limb": "f1", "low": false, "max_h": 100.0, "name": ""},
	"high_snap": {"startup": 8, "hold": 4, "recovery": 12, "reach": 98.0, "dmg": 5, "kb": 4.0, "lunge": 2.0, "stop": 6, "stun": 19, "launch": null, "next": {"punch": "uppercut", "kick": "roundhouse"}, "limb": "f1", "low": false, "max_h": 100.0, "name": ""},
	"side_kick": {"startup": 9, "hold": 5, "recovery": 13, "reach": 104.0, "dmg": 6, "kb": 4.8, "lunge": 2.0, "stop": 6, "stun": 19, "launch": null, "next": {"punch": "cross", "kick": "spin"}, "limb": "f1", "low": false, "max_h": 100.0, "name": ""},
	"rising_heel": {"startup": 10, "hold": 5, "recovery": 15, "reach": 108.0, "dmg": 9, "kb": 0.0, "lunge": 2.0, "stop": 6, "stun": 0, "launch": Vector2(0.6, 12.0), "next": {}, "limb": "f1", "low": false, "max_h": 100.0, "name": "RISING HEEL!", "jump_cancel": true},
	"turning_kick": {"startup": 9, "hold": 6, "recovery": 13, "reach": 102.0, "dmg": 7, "kb": 5.2, "lunge": 2.6, "stop": 7, "stun": 20, "launch": null, "next": {"punch": "hammer", "kick": "axe"}, "limb": "f2", "low": false, "max_h": 100.0, "name": ""},
	"skip_knee": {"startup": 8, "hold": 4, "recovery": 11, "reach": 84.0, "dmg": 6, "kb": 3.5, "lunge": 1.0, "stop": 6, "stun": 20, "launch": null, "next": {"punch": "cross", "kick": "knee"}, "limb": "f1", "low": false, "max_h": 100.0, "name": "", "advance": 4.0},
	"wheel_kick": {"startup": 10, "hold": 5, "recovery": 13, "reach": 100.0, "dmg": 8, "kb": 3.5, "lunge": 1.0, "stop": 6, "stun": 20, "launch": null, "next": {"punch": "hammer", "kick": "axe"}, "limb": "f2", "low": false, "max_h": 100.0, "name": "", "advance": 4.5},
	"scorpion": {"startup": 11, "hold": 5, "recovery": 14, "reach": 90.0, "dmg": 9, "kb": 0.0, "lunge": 2.0, "stop": 10, "stun": 0, "launch": Vector2(1.0, 9.0), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "SCORPION!", "advance": 1.5},
	"handspring": {"startup": 8, "hold": 6, "recovery": 16, "reach": 92.0, "dmg": 8, "kb": 0.0, "lunge": 0.0, "stop": 8, "stun": 0, "launch": Vector2(1.2, 11.5), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "HANDSPRING HEEL!", "jump_cancel": true},
	"scissor": {"startup": 7, "hold": 6, "recovery": 14, "reach": 92.0, "dmg": 7, "kb": 4.0, "lunge": 1.0, "stop": 6, "stun": 20, "launch": null, "next": {"punch": "uppercut", "kick": "knee"}, "limb": "f1", "low": false, "max_h": 100.0, "name": "", "advance": 6.0},
	"grinder_slide": {"startup": 7, "hold": 10, "recovery": 15, "reach": 100.0, "dmg": 7, "kb": 0.0, "lunge": 4.0, "stop": 7, "stun": 0, "launch": Vector2(2.0, 6.0), "next": {}, "limb": "f1", "low": true, "max_h": 0.0, "name": "GRINDER SLIDE!", "advance": 8.0},
	"axe_kick": {"startup": 11, "hold": 7, "recovery": 13, "reach": 130.0, "dmg": 11, "kb": 0.0, "lunge": 1.3, "stop": 10, "stun": 0, "launch": Vector2(1.5, -1.0), "next": {}, "limb": "f1", "low": false, "max_h": 80.0, "name": "AXE KICK!"},
	"spin_hook": {"startup": 8, "hold": 6, "recovery": 13, "reach": 99.0, "dmg": 10, "kb": 0.0, "lunge": 2.0, "stop": 9, "stun": 0, "launch": Vector2(10.0, 5.0), "next": {}, "limb": "f1", "low": false, "max_h": 100.0, "name": "SPINNING HOOK!"},
	"grinder": {"startup": 8, "hold": 5, "recovery": 13, "reach": 101.0, "dmg": 7, "kb": 0.0, "lunge": 1.3, "stop": 7, "stun": 0, "launch": Vector2(1.4, 4.5), "next": {}, "limb": "f1", "low": true, "max_h": 0.0, "name": "COFFEE GRINDER!"},
	"bicycle": {"startup": 5, "hold": 5, "recovery": 7, "reach": 84.0, "dmg": 4, "kb": 3.0, "lunge": 0.0, "stop": 4, "stun": 16, "launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "", "air": true},
	"knee_drive": {"startup": 6, "hold": 6, "recovery": 8, "reach": 96.0, "dmg": 6, "kb": 5.0, "lunge": 0.0, "stop": 5, "stun": 16, "launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "", "air": true, "advance": 9.0, "juggle": Vector2(7.0, 2.0)},
	"pinwheel": {"startup": 6, "hold": 9, "recovery": 8, "reach": 86.0, "dmg": 6, "kb": 4.0, "lunge": 0.0, "stop": 5, "stun": 16, "launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "", "air": true},
	"air_heel": {"startup": 7, "hold": 6, "recovery": 8, "reach": 90.0, "dmg": 9, "kb": 0.0, "lunge": 0.0, "stop": 9, "stun": 0, "launch": Vector2(3.0, -12.0), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "HEEL DROP!", "air": true},
	"guillotine": {"signature": true, "startup": 14, "hold": 60, "recovery": 0, "reach": 100.0, "dmg": 14, "kb": 0.0, "lunge": 0.0, "stop": 14, "stun": 0, "launch": Vector2(2.0, -12.0), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "GUILLOTINE!", "air": true, "linger": true, "drift": 4.0, "rehit": [15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46,47,48,49,50,51,52,53,54,55,56,57,58,59,60,61,62,63,64,65,66,67,68,69,70,71,72,73,74]},
	"eclipse": {"signature": true, "startup": 24, "hold": 5, "recovery": 34, "reach": 110.0, "dmg": 6, "unblockable": true, "kb": 6.0, "lunge": 2.0, "stop": 12, "stun": 0, "launch": Vector2(1.0, 12.0), "next": {}, "limb": "f1", "low": false, "max_h": 40.0, "name": "", "advance": 4.0, "cine": true},
	"eclipse_punch": {"startup": 1, "hold": 34, "recovery": 14, "reach": 60.0, "dmg": 0, "kb": 0.0, "lunge": 0.0, "stop": 0, "stun": 0, "launch": null, "next": {}, "limb": "h1", "low": false, "max_h": 100.0, "name": ""},
	"cyclone": {"signature": true, "temper": 3.0, "startup": 8, "hold": 34, "recovery": 0, "reach": 100.0, "dmg": 5, "kb": 1.2, "lunge": 2.0, "stop": 6, "stun": 24, "launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 100.0, "name": "", "drift": 3.6, "rehit": [22, 34], "into": "cyclone_rise"},
	"cyclone_rise": {"signature": true, "temper": 3.0, "startup": 3, "hold": 12, "recovery": 18, "reach": 104.0, "dmg": 4, "kb": 0.0, "lunge": 2.0, "stop": 6, "stun": 0, "launch": Vector2(3.0, 10.0), "next": {}, "limb": "f2", "low": false, "max_h": 100.0, "name": "CYCLONE!", "drift": 1.5},
	# Cinder's fire powers (see cinder.gd). "temper" 0: they are paid for in Heat
	# and give none back.
	"scarf_whip": {"startup": 13, "hold": 5, "recovery": 22, "reach": 170.0, "dmg": 4, "kb": 0.0, "lunge": 0.0, "stop": 8, "stun": 0, "launch": Vector2(-5.0, 11.0), "next": {}, "limb": "h1", "low": false, "max_h": 130.0, "name": "SCARF WHIP!", "jump_cancel": true},
	"fire_pillar": {"temper": 0.0, "startup": 6, "hold": 8, "recovery": 18, "reach": 105.0, "dmg": 11, "chip": 3, "kb": 0.0, "lunge": 1.0, "stop": 11, "stun": 0, "launch": Vector2(0.6, 13.0), "next": {}, "limb": "h1", "low": false, "max_h": 170.0, "name": "FIRE PILLAR!", "jump_cancel": true},
	"comet": {"temper": 0.0, "startup": 5, "hold": 40, "recovery": 0, "reach": 85.0, "dmg": 10, "chip": 3, "kb": 0.0, "lunge": 0.0, "stop": 10, "stun": 0, "launch": Vector2(3.0, -12.0), "next": {}, "limb": "f1", "low": false, "max_h": 160.0, "name": "COMET!", "air": true, "linger": true, "drift": 11.0, "rehit": [6,7,8,9,10,11,12,13,14,15,16,17,18,19,20,21,22,23,24,25,26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45]},
	"supernova": {"temper": 0.0, "startup": 14, "hold": 8, "recovery": 24, "reach": 160.0, "dmg": 22, "chip": 6, "kb": 0.0, "lunge": 0.0, "stop": 16, "stun": 0, "launch": Vector2(9.0, 9.0), "next": {}, "limb": "h1", "low": false, "max_h": 220.0, "name": "SUPERNOVA!"},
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
		"jump_cancel": true,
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
		"launch": null, "next": {"punch": "hammer", "kick": "axe"}, "limb": "f2", "low": false, "max_h": 80.0, "name": "",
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
		"air": true,
	},
	"air_punch": {
		"startup": 4, "hold": 5, "recovery": 6,
		"reach": 82.0, "dmg": 4, "kb": 3.0, "lunge": 0.0, "stop": 4, "stun": 16,
		"launch": null, "next": {}, "limb": "h1", "low": false,
		"max_h": 140.0, "name": "", "air": true,
	},
	"air_slam": {
		"startup": 7, "hold": 6, "recovery": 8,
		"reach": 90.0, "dmg": 9, "kb": 0.0, "lunge": 0.0, "stop": 9, "stun": 0,
		"launch": Vector2(3.0, -12.0), "next": {}, "limb": "h1", "low": false, "max_h": 140.0, "name": "SLAM!",
		"air": true,
	},
	# Toward or away + punch / kick in the air. "juggle" is what it does to a foe
	# already being juggled; without it the hit just holds the pair up.
	"air_rush": {
		"startup": 6, "hold": 6, "recovery": 8,
		"reach": 96.0, "dmg": 6, "kb": 5.0, "lunge": 0.0, "stop": 5, "stun": 16,
		"launch": null, "next": {}, "limb": "h1", "low": false, "max_h": 140.0, "name": "",
		"air": true, "advance": 9.0, "juggle": Vector2(7.0, 2.0),
	},
	"air_spin": {
		"startup": 7, "hold": 6, "recovery": 8,
		"reach": 90.0, "dmg": 5, "kb": 4.0, "lunge": 0.0, "stop": 5, "stun": 16,
		"launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "",
		"air": true,
	},
	"air_flip": {
		"startup": 6, "hold": 6, "recovery": 9,
		"reach": 86.0, "dmg": 5, "kb": 2.0, "lunge": 0.0, "stop": 6, "stun": 16,
		"launch": null, "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "",
		"air": true, "juggle": Vector2(1.0, 8.0),
	},
	# The Ninja's air rush, with the blade.
	"air_lunge": {
		"startup": 8, "hold": 6, "recovery": 11,
		"reach": 100.0, "dmg": 7, "kb": 5.0, "lunge": 0.0, "stop": 6, "stun": 16,
		"launch": null, "next": {}, "limb": "h1", "low": false, "max_h": 140.0, "name": "",
		"air": true, "advance": 9.0, "juggle": Vector2(7.0, 2.0), "sword": true,
	},
	# Toward the foe + punch / kick. "advance" is the step-in speed during the wind-up.
	"elbow": {
		"startup": 8, "hold": 4, "recovery": 11,
		"reach": 86.0, "dmg": 6, "kb": 3.5, "lunge": 1.0, "stop": 6, "stun": 20,
		"launch": null, "next": {"punch": "cross", "kick": "knee"}, "limb": "h1", "low": false, "max_h": 90.0,
		"name": "", "advance": 4.0,
	},
	"knee": {
		"startup": 8, "hold": 4, "recovery": 12,
		"reach": 84.0, "dmg": 7, "kb": 3.5, "lunge": 1.0, "stop": 6, "stun": 20,
		"launch": null, "next": {"punch": "hammer", "kick": "axe"}, "limb": "f1", "low": false, "max_h": 80.0,
		"name": "", "advance": 4.5,
	},
	# Away from the foe + punch / kick.
	"hammer": {
		"startup": 13, "hold": 5, "recovery": 14,
		"reach": 100.0, "dmg": 11, "kb": 0.0, "lunge": 2.0, "stop": 10, "stun": 0,
		"launch": Vector2(1.5, -9.0), "next": {}, "limb": "h1", "low": false, "max_h": 110.0, "name": "HAMMER!",
		"advance": 1.5,
	},
	"flip": {
		"startup": 7, "hold": 6, "recovery": 16,
		"reach": 92.0, "dmg": 8, "kb": 0.0, "lunge": 0.0, "stop": 8, "stun": 0,
		"launch": Vector2(1.2, 11.5), "next": {}, "limb": "f1", "low": false, "max_h": 140.0, "name": "FLIP KICK!",
		"jump_cancel": true,
	},
	# Punch / kick out of a forward dash.
	"rush": {
		"startup": 6, "hold": 6, "recovery": 13,
		"reach": 86.0, "dmg": 7, "kb": 4.0, "lunge": 1.0, "stop": 6, "stun": 20,
		"launch": null, "next": {"punch": "uppercut", "kick": "knee"}, "limb": "h1", "low": false, "max_h": 80.0,
		"name": "", "advance": 6.0,
	},
	"slide": {
		"startup": 6, "hold": 10, "recovery": 14,
		"reach": 100.0, "dmg": 7, "kb": 0.0, "lunge": 4.0, "stop": 7, "stun": 0,
		"launch": Vector2(2.0, 6.0), "next": {}, "limb": "f1", "low": true, "max_h": 0.0, "name": "SLIDE!",
		"advance": 8.0,
	},
	# Volt's own strikes, swung in place of the elbow and the uppercut (see roster.gd).
	"thunder_fist": {
		"startup": 7, "hold": 5, "recovery": 14,
		"reach": 104.0, "dmg": 8, "kb": 9.0, "lunge": 2.0, "stop": 10, "stun": 22,
		"launch": null, "next": {"punch": "cross", "kick": "knee"}, "limb": "h1", "low": false, "max_h": 90.0,
		"name": "THUNDER FIST!", "advance": 8.0,
	},
	"volt_upper": {
		"startup": 7, "hold": 5, "recovery": 10,
		"reach": 112.0, "dmg": 10, "kb": 0.0, "lunge": 2.0, "stop": 11, "stun": 0,
		"launch": Vector2(0.6, 13.0), "next": {}, "limb": "h2", "low": false, "max_h": 110.0, "name": "LIGHTNING UPPERCUT!",
		"jump_cancel": true,
	},
	# The Ninja's katana, swung in place of each punch (see roster.gd): longer and
	# heavier than a fist, slower to come out and slower to recover. "next" names
	# the shared moves; the roster turns those into cuts too.
	"slash": {
		"startup": 8, "hold": 4, "recovery": 12,
		"reach": 86.0, "dmg": 5, "kb": 3.3, "lunge": 3.2, "stop": 5, "stun": 18,
		"launch": null, "next": {"punch": "cross", "kick": "sweep"}, "limb": "h1", "low": false, "max_h": 80.0, "name": "",
		"sword": true,
	},
	"cut": {
		"startup": 8, "hold": 4, "recovery": 13,
		"reach": 92.0, "dmg": 6, "kb": 4.0, "lunge": 3.9, "stop": 6, "stun": 18,
		"launch": null, "next": {"punch": "uppercut", "kick": "roundhouse"}, "limb": "h1", "low": false, "max_h": 80.0, "name": "",
		"sword": true,
	},
	"rising": {
		"startup": 9, "hold": 5, "recovery": 12,
		"reach": 118.0, "dmg": 10, "kb": 0.0, "lunge": 2.0, "stop": 9, "stun": 0,
		"launch": Vector2(0.6, 12.0), "next": {}, "limb": "h1", "low": false, "max_h": 110.0, "name": "RISING CUT!",
		"jump_cancel": true, "sword": true,
	},
	"draw_cut": {
		"startup": 10, "hold": 4, "recovery": 14,
		"reach": 92.0, "dmg": 8, "kb": 3.5, "lunge": 1.0, "stop": 7, "stun": 20,
		"launch": null, "next": {"punch": "cross", "kick": "knee"}, "limb": "h1", "low": false, "max_h": 90.0,
		"name": "", "advance": 4.0, "sword": true,
	},
	"cleave": {
		"startup": 15, "hold": 5, "recovery": 17,
		"reach": 106.0, "dmg": 14, "kb": 0.0, "lunge": 2.0, "stop": 11, "stun": 0,
		"launch": Vector2(1.5, -9.0), "next": {}, "limb": "h1", "low": false, "max_h": 110.0, "name": "CLEAVE!",
		"advance": 1.5, "sword": true,
	},
	"dash_cut": {
		"startup": 8, "hold": 6, "recovery": 16,
		"reach": 92.0, "dmg": 9, "kb": 4.0, "lunge": 1.0, "stop": 7, "stun": 20,
		"launch": null, "next": {"punch": "uppercut", "kick": "knee"}, "limb": "h1", "low": false, "max_h": 80.0,
		"name": "", "advance": 6.0, "sword": true,
	},
	"air_slash": {
		"startup": 6, "hold": 5, "recovery": 8,
		"reach": 88.0, "dmg": 5, "kb": 3.0, "lunge": 0.0, "stop": 5, "stun": 16,
		"launch": null, "next": {}, "limb": "h1", "low": false,
		"max_h": 140.0, "name": "", "air": true, "sword": true,
	},
	"air_cleave": {
		"startup": 9, "hold": 6, "recovery": 10,
		"reach": 96.0, "dmg": 11, "kb": 0.0, "lunge": 0.0, "stop": 10, "stun": 0,
		"launch": Vector2(3.0, -12.0), "next": {}, "limb": "h1", "low": false, "max_h": 140.0, "name": "DIVE CUT!",
		"air": true, "sword": true,
	},
	# The Ninja's Rasengan, formed beforehand and driven in with the free hand
	# (see ninja.gd). "orb" uses it up; "chip" is what gets through a block.
	"rasengan": {
		"startup": 8, "hold": 6, "recovery": 18,
		"reach": 80.0, "dmg": 16, "kb": 0.0, "lunge": 1.0, "stop": 12, "stun": 0,
		"launch": Vector2(9.0, 6.0), "next": {}, "limb": "h2", "low": false, "max_h": 110.0, "name": "RASENGAN!",
		"advance": 5.0, "orb": true, "chip": 4,
	},
	"air_rasengan": {
		"startup": 6, "hold": 8, "recovery": 10,
		"reach": 86.0, "dmg": 16, "kb": 0.0, "lunge": 0.0, "stop": 12, "stun": 0,
		"launch": Vector2(6.0, -9.0), "next": {}, "limb": "h2", "low": false, "max_h": 140.0, "name": "RASENGAN!",
		"air": true, "orb": true, "chip": 4,
	},
}

static func is_air(move: String) -> bool:
	return MOVES.has(move) and MOVES[move].get("air", false)

static func combo_scale(combo: int) -> float:
	if combo <= 3:
		return 1.0
	return max(0.5, pow(0.8, combo - 3))
