extends RefCounted
## Stage rules: the numbers the sim reads, plus the look main.gd paints.
## "arena" reproduces the original fixed rules exactly.

const DEFAULT := "arena"
const ORDER := ["arena", "moon", "ice", "volcano"]

const STAGES := {
	"arena": {
		"name": "Night Arena",
		"tip": "",        # one line under the name, for rules a player must be told
		"gravity": 0.7,   # per tick, pulls jumps and launches down
		"grip": 1.0,      # 1 = stops are instant; lower and everything on the floor slides
		"snowballs": false,    # block + punch scoops and throws a snowball
		"item_interval": 0,    # ticks between item drops; 0 = no items
		"hazard_interval": 0,  # quiet ticks before the first geyser; 0 = no hazard
		"hazard_step": 0,      # ticks the quiet shrinks by after each geyser
		"hazard_min": 0,       # the quiet never gets shorter than this
		"scene": "",      # extra scenery main.gd draws: "", "space" or "snow"
		"sky_top": Color("0b0d26"), "sky_bottom": Color("7a3b69"), "orb": Color("ffe9b0"),
		"hills": Color("1c1638"), "ground": Color("141024"), "line": Color("ff9e64"),
	},
	"moon": {
		"name": "Moon",
		"tip": "Low gravity",
		"gravity": 0.3,
		"grip": 1.0,
		"snowballs": false,
		"item_interval": 900,
		"hazard_interval": 0,
		"hazard_step": 0,
		"hazard_min": 0,
		"scene": "space",
		"sky_top": Color("02020a"), "sky_bottom": Color("16162a"), "orb": Color("2f6fd6"),
		"hills": Color("6a6a7c"), "ground": Color("55556a"), "line": Color("c8c8e0"),
	},
	"ice": {
		"name": "Frozen Lake",
		"tip": "Slippery!   Block + Punch throws a snowball",
		"gravity": 0.7,
		"grip": 0.04,
		"snowballs": true,
		"item_interval": 900,
		"hazard_interval": 0,
		"hazard_step": 0,
		"hazard_min": 0,
		"scene": "snow",
		"sky_top": Color("0a1a33"), "sky_bottom": Color("6fb3d9"), "orb": Color("f4fbff"),
		"hills": Color("2c5a7a"), "ground": Color("3f7fa6"), "line": Color("ffffff"),
	},
	"volcano": {
		"name": "Lava Field",
		"tip": "The floor glows before a geyser erupts.   They come faster as the fight goes on",
		"gravity": 0.7,
		"grip": 1.0,
		"snowballs": false,
		"item_interval": 0,
		"hazard_interval": 420,
		"hazard_step": 120,
		"hazard_min": 120,
		"scene": "",
		"sky_top": Color("1a0505"), "sky_bottom": Color("a8320f"), "orb": Color("ff8a3c"),
		"hills": Color("3a1208"), "ground": Color("1f0d0a"), "line": Color("ff6a00"),
	},
}

## The stage with this id, or the default when the id is unknown.
static func get_stage(id: String) -> Dictionary:
	return STAGES.get(id, STAGES[DEFAULT])

## The id after this one in ORDER, wrapping around.
static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]
