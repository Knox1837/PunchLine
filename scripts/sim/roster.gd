extends RefCounted
## The characters: the numbers the sim reads for each one.
## "brawler" reproduces the original fighter exactly.

const DEFAULT := "brawler"
const ORDER := ["brawler", "ninja", "volt", "kicker", "cinder"]

const KITS := {
	"kicker": {
		"name": "Kicker",
		"hp": 90,
		"ki": true,       # Temper, kept where Ki is
		"kicker": true,
		"sword": false,
		"swap": {"jab": "snap", "cross": "high_snap", "kick": "side_kick", "uppercut": "rising_heel",
			"spin": "turning_kick", "elbow": "skip_knee", "knee": "wheel_kick", "hammer": "scorpion", "flip": "handspring",
			"rush": "scissor", "slide": "grinder_slide", "roundhouse": "spin_hook", "sweep": "grinder", "axe": "axe_kick",
			"air_punch": "bicycle", "air_kick": "pinwheel", "air_slam": "air_heel", "air_rush": "knee_drive"},
		"pouch": 0, "refill": 0, "pouch_dmg": 0, "pouch_chip": 0, "air_jumps": 0,
	},
	"brawler": {
		"name": "Brawler",
		"hp": 100,
		"ki": true,       # builds Ki, spends it on powers and on the combo breaker
		"sword": false,   # carries a katana: its punches are cuts
		"swap": {},       # shared move: the move this character does instead
		"pouch": 0,       # kunai carried; each comes back on its own timer
		"refill": 0,      # ticks until a thrown pouch kunai is replaced
		"pouch_dmg": 0,   # a pouch kunai is lighter than one picked up
		"pouch_chip": 0,
		"air_jumps": 0,   # jumps it can make before landing again
	},
	"cinder": {
		"name": "Cinder",
		"hp": 80,
		"ki": true,       # Heat, kept where Ki is
		"heat": true,
		"start_ki": 0.0,
		"gain": 7.0,      # Heat for a hit that lands
		"snap": 1,        # ticks cut from every recovery
		"sword": false,
		"swap": {},
		"pouch": 0,
		"refill": 0,
		"pouch_dmg": 0,
		"pouch_chip": 0,
		"air_jumps": 1,
	},
	"volt": {
		"name": "Volt",
		"hp": 85,
		"ki": true,       # its meter is Static, kept where Ki is
		"static": true,   # filled only by landing hits, and drains when it backs off
		"sword": false,
		"swap": {"elbow": "thunder_fist", "uppercut": "volt_upper"},
		"pouch": 0,
		"refill": 0,
		"pouch_dmg": 0,
		"pouch_chip": 0,
		"air_jumps": 0,
	},
	"ninja": {
		"name": "Ninja",
		"hp": 90,
		"ki": false,
		"sword": true,
		"swap": {
			"jab": "slash", "cross": "cut", "uppercut": "rising", "elbow": "draw_cut", "hammer": "cleave",
			"rush": "dash_cut", "air_punch": "air_slash", "air_slam": "air_cleave", "air_rush": "air_lunge",
		},
		"pouch": 2,
		"refill": 300,
		"pouch_dmg": 7,
		"pouch_chip": 1,
		"air_jumps": 1,
	},
}

static func get_kit(id: String) -> Dictionary:
	return KITS.get(id, KITS[DEFAULT])

## The id after this one in ORDER, wrapping around.
static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]
