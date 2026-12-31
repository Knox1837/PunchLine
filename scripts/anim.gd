extends RefCounted
## Turns one fighter's sim state into a pose. Drawing side only: never writes to the sim.
## Call update() once per unfrozen tick; during hit-stop the pose simply holds.

const Sim := preload("res://scripts/sim.gd")
const Moves := preload("res://scripts/sim/moves.gd")
const Ninja := preload("res://scripts/sim/ninja.gd")

const LYING := -PI / 2.0
const TRAIL_LIFE := 8
const TRAIL_STEPS := 4   # trail samples per tick, so fast swings stay curved
const LIMB := {"h1": 4, "h2": 6, "f1": 8, "f2": 10}
const BLADE := 58.0      # length of the katana, from the hand that holds it
const GUARD := -38.0     # its angle at rest, in degrees: 0 points at the foe, -90 straight up
const FLAT := 0.75       # how far a level cut is squashed: the blade swings toward the viewer
const HILT := 10.0       # how far behind the first hand the second one grips
const SHEATHED := 175.0  # the blade's angle in the scabbard a Flash Cut is drawn from
const MOUTH := Vector2(8.0, -7.0)   # where that scabbard opens, from the hip
const SCABBARD := 56.0   # and how long it is
const ARMED := {"idle": "ready", "block": "ward"}   # what a sword does to a stance
const SPIN := 20         # ticks a somersault takes

# Poses, facing right, feet at (0, 0): [neck, hip, hand1, hand2, foot1, foot2]
const POSES := {
	"idle": [2, -92, 0, -48, 24, -82, 12, -74, 20, 0, -18, 0],
	"block": [-4, -88, -4, -46, 18, -98, 20, -80, 22, 0, -20, 0],
	"parry": [8, -90, 2, -47, 44, -104, 2, -72, 30, 0, -22, 0],
	"burst": [0, -98, 0, -52, 48, -122, -46, -122, 30, 0, -30, 0],
	"dash": [26, -78, 8, -42, -24, -62, -34, -72, 32, -2, -38, -10],
	"backdash": [-18, -86, -6, -44, 24, -88, 12, -76, 28, -6, -28, -12],
	"squat": [6, -72, -4, -32, -12, -52, -18, -48, 18, 0, -18, 0],
	"rise": [4, -96, 0, -52, 18, -112, -14, -108, 12, -18, -12, -4],
	"fall": [0, -92, 0, -50, 30, -98, -28, -100, 16, -10, -14, -20],
	"cast": [10, -86, 0, -44, 52, -72, 50, -62, 30, 0, -28, 0],
	"charge": [-6, -82, -6, -42, -34, -52, -28, -46, 26, 0, -30, 0],
	"raise": [0, -94, 0, -50, 14, -152, -14, -152, 20, 0, -20, 0],
	"charge_deep": [-12, -70, -8, -32, -44, -44, -36, -36, 36, 0, -38, 0],
	"raise_high": [-8, -100, -2, -54, 22, -160, -30, -158, 24, 0, -26, 0],
	"flex": [-6, -96, 0, -50, 34, -76, -36, -76, 32, 0, -32, 0],
	"glare": [10, -90, 0, -47, -14, -58, -22, -56, 24, 0, -24, 0],
	"hurt_head": [-24, -84, -4, -46, -2, -62, -36, -66, 16, 0, -28, 0],
	"hurt_gut": [16, -78, -12, -46, 26, -50, 18, -44, 14, 0, -26, 0],
	"stagger": [-20, -86, -4, -46, -50, -104, -34, -118, 18, 0, -30, 0],
	"tumble": [-6, -88, 0, -46, 26, -96, 16, -110, 22, -14, 4, -4],
	# Laid flat by a quarter turn about the hip: x is then height, y is length.
	"down": [0, -56, 0, -12, 6, -10, 0, -96, 6, 34, -2, 40],
	"crouch": [12, -66, -4, -28, 24, -34, 4, -30, 20, 0, -18, 0],
	"tuck": [10, -72, -2, -46, 22, -36, 14, -30, 18, -20, 4, -16],
	# Sword stances. Hand 1 holds the katana; hand 2 joins it on the hilt (see _grip).
	"ready": [0, -90, -2, -46, 22, -60, 12, -62, 24, 0, -22, 0],
	"ward": [-4, -88, -4, -46, 20, -64, 18, -56, 22, 0, -20, 0],
	# The Rasengan ambush's cutscene (see main.gd), turned about the hip there: diving
	# head first with the free hand leading, and driven flat on the face.
	"dive": [2, -144, 0, -100, -42, -128, 20, -194, 26, -62, -18, -52],
	"slammed": [0, -144, 0, -100, 20, -188, -24, -152, -26, -50, -14, -38],
}

# Timed clips: [phase, pose]. Phase 0 = start, 1 = the contact tick,
# 2 = end of the hold, 3 = end of recovery. A String names an entry in POSES.
const ATTACKS := {
	# Drawn back in the free hand, then driven in palm first.
	"rasengan": [
		[0.5, [-8, -86, -2, -44, 22, -58, -42, -68, 28, 0, -24, 0]],
		[1.0, [28, -80, 8, -44, -10, -60, 80, -74, 42, 0, -34, 0]],
		[2.0, [26, -80, 8, -44, -10, -60, 76, -74, 42, 0, -34, 0]],
		[3.0, "idle"],
	],
	"air_rasengan": [
		[0.5, [-4, -90, -2, -50, 16, -80, -30, -100, 14, -26, -14, -22]],
		[1.0, [20, -86, -2, -50, -14, -70, 70, -62, 12, -22, -28, -18]],
		[2.0, [20, -84, -2, -50, -14, -68, 68, -56, 12, -22, -28, -18]],
		[3.0, "fall"],
	],
	"jab": [
		[0.45, [-3, -90, -1, -47, 12, -80, 14, -76, 22, 0, -20, 0]],
		[1.0, [14, -90, 4, -48, 66, -90, 0, -72, 28, 0, -24, 0]],
		[2.0, [12, -90, 4, -48, 60, -89, 2, -72, 28, 0, -24, 0]],
		[3.0, "idle"],
	],
	"cross": [
		[0.45, [-5, -89, -2, -46, 30, -86, -22, -80, 22, 0, -20, 0]],
		[1.0, [20, -88, 8, -46, 6, -76, 72, -86, 30, 0, -28, 0]],
		[2.0, [18, -87, 8, -45, 6, -74, 66, -84, 30, 0, -28, 0]],
		[3.0, "idle"],
	],
	"uppercut": [
		[0.5, [4, -74, -4, -34, 22, -76, -14, -34, 22, 0, -20, 0]],
		[0.8, [12, -84, 4, -44, 6, -68, 36, -68, 24, 0, -18, -2]],
		[1.0, [8, -102, 4, -56, -8, -60, 30, -142, 22, 0, -16, -6]],
		[2.0, [2, -106, 4, -60, -14, -62, 14, -156, 20, -2, -12, -10]],
		[3.0, "idle"],
	],
	"volt_upper": [
		[0.5, [4, -74, -4, -34, 22, -76, -14, -34, 22, 0, -20, 0]],
		[0.8, [12, -84, 4, -44, 6, -68, 36, -68, 24, 0, -18, -2]],
		[1.0, [8, -102, 4, -56, -8, -60, 30, -142, 22, 0, -16, -6]],
		[2.0, [2, -106, 4, -60, -14, -62, 14, -156, 20, -2, -12, -10]],
		[3.0, "idle"],
	],
	"kick": [
		[0.6, [-6, -92, 0, -50, 16, -80, -16, -76, 26, -46, -8, 0]],
		[1.0, [-12, -90, 0, -50, 14, -74, -28, -70, 74, -58, -6, 0]],
		[2.0, [-10, -90, 0, -50, 14, -74, -26, -70, 68, -56, -6, 0]],
		[2.4, [-4, -92, 0, -50, 18, -78, -10, -74, 28, -40, -8, 0]],
		[3.0, "idle"],
	],
	"roundhouse": [
		[0.5, [6, -88, -2, -48, 28, -80, -20, -74, -34, -14, -4, 0]],
		[0.8, [-12, -90, -2, -50, -4, -92, -8, -66, 40, -46, -8, 0]],
		[1.0, [-24, -88, -2, -50, -40, -80, 6, -60, 82, -92, -8, 0]],
		[2.0, [-22, -88, -1, -50, -46, -70, 14, -64, 62, -108, -8, 0]],
		[2.4, [-6, -90, 0, -49, -10, -76, 14, -72, 34, -40, -12, 0]],
		[3.0, "idle"],
	],
	"sweep": [
		[0.5, [4, -64, -6, -30, 18, -44, -22, -32, -32, -4, -16, 0]],
		[0.8, [-4, -58, -6, -26, -16, -28, 6, -44, 38, -2, -20, 0]],
		[1.0, [-6, -58, -6, -26, -34, -20, 14, -50, 84, -6, -20, 0]],
		[2.0, [-4, -60, -6, -27, -36, -26, 16, -50, 74, -16, -20, 0]],
		[3.0, "idle"],
	],
	"spin": [
		[0.5, [-2, -92, 0, -51, 10, -84, -10, -84, 6, 0, -20, -26]],
		[0.8, [-10, -92, 0, -52, -18, -92, 16, -76, 0, 0, 34, -56]],
		[1.0, [-18, -92, 0, -52, -38, -96, 30, -70, -2, 0, 78, -80]],
		[2.0, [-16, -92, 0, -52, -42, -88, 30, -68, -2, 0, 66, -90]],
		[2.4, [-4, -92, 0, -50, 4, -84, 18, -74, 8, 0, 24, -42]],
		[3.0, "idle"],
	],
	"axe": [
		[0.35, [-4, -92, 0, -50, 16, -80, -18, -76, 14, -44, -10, 0]],
		[0.75, [-16, -94, 0, -54, -32, -86, 10, -80, 38, -146, -10, 0]],
		[1.0, [2, -88, 2, -50, -26, -72, 18, -70, 80, -76, -10, 0]],
		[1.5, [10, -80, 4, -44, -20, -58, 24, -60, 62, -2, -16, 0]],
		[2.2, [10, -80, 4, -44, -18, -58, 24, -60, 60, 0, -16, 0]],
		[3.0, "idle"],
	],
	"throw": [
		[0.5, [4, -90, 0, -48, 20, -80, 14, -74, 24, 0, -20, 0]],
		[1.0, [18, -84, 4, -46, 56, -80, 48, -70, 32, 0, -24, 0]],
		[1.6, [-4, -96, 0, -50, 30, -138, 16, -130, 26, 0, -24, 0]],
		[2.0, [-24, -86, -2, -48, -30, -130, -42, -116, 26, 0, -30, 0]],
		[3.0, "idle"],
	],
	"elbow": [
		[0.5, [-6, -90, -2, -48, 2, -84, -20, -78, 24, 0, -20, 0]],
		[1.0, [24, -86, 10, -46, 48, -92, -4, -72, 40, 0, -24, 0]],
		[2.0, [22, -86, 10, -46, 46, -92, -4, -72, 40, 0, -24, 0]],
		[3.0, "idle"],
	],
	"thunder_fist": [
		[0.5, [-6, -90, -2, -48, 2, -84, -20, -78, 24, 0, -20, 0]],
		[1.0, [24, -86, 10, -46, 48, -92, -4, -72, 40, 0, -24, 0]],
		[2.0, [22, -86, 10, -46, 46, -92, -4, -72, 40, 0, -24, 0]],
		[3.0, "idle"],
	],
	"knee": [
		[0.5, [6, -90, 0, -50, 30, -92, 20, -86, -8, -28, -16, 0]],
		[1.0, [-6, -98, 12, -58, 24, -94, -20, -74, 34, -36, -4, 0]],
		[2.0, [-6, -98, 12, -58, 22, -92, -20, -74, 33, -36, -4, 0]],
		[3.0, "idle"],
	],
	"hammer": [
		[0.35, [-2, -86, -2, -46, 8, -60, 0, -60, 22, 0, -20, 0]],
		[0.75, [-14, -98, -2, -54, -12, -144, -26, -140, 24, -6, -18, 0]],
		[1.0, [26, -80, 4, -46, 76, -70, 70, -80, 34, 0, -28, 0]],
		[1.6, [28, -58, 2, -36, 66, -18, 58, -24, 32, 0, -30, 0]],
		[2.2, [26, -60, 2, -36, 62, -20, 54, -26, 32, 0, -30, 0]],
		[3.0, "idle"],
	],
	"flip": [
		[0.5, [6, -70, -4, -36, -18, -44, -26, -40, 18, 0, -18, 0]],
		[1.0, [-18, -100, 0, -60, -30, -86, -36, -68, 56, -100, 18, -78]],
		[1.5, [-14, -116, 0, -76, -28, -100, -32, -84, 34, -138, 6, -120]],
		[2.4, [-2, -96, 0, -54, 20, -86, -14, -82, 22, -18, -16, -12]],
		[3.0, "idle"],
	],
	"rush": [
		[0.5, [18, -78, 4, -42, 8, -76, -26, -66, 28, 0, -30, -6]],
		[1.0, [32, -82, 8, -48, 78, -82, -14, -70, 40, 0, -34, -4]],
		[2.0, [30, -82, 8, -48, 74, -82, -12, -70, 40, 0, -34, -4]],
		[3.0, "idle"],
	],
	"slide": [
		[0.6, [8, -64, -2, -34, 26, -44, -20, -40, 14, -6, -18, 0]],
		[1.0, [-34, -38, -6, -14, -46, -4, 6, -46, 82, -8, 34, -2]],
		[2.0, [-32, -38, -6, -14, -44, -4, 8, -46, 80, -8, 34, -2]],
		[3.0, "idle"],
	],
	"air_punch": [
		[0.5, [-4, -90, -2, -50, 4, -84, 26, -88, 14, -26, -14, -22]],
		[1.0, [14, -90, -2, -50, 64, -84, -14, -76, 14, -22, -26, -18]],
		[2.0, [14, -90, -2, -50, 60, -84, -14, -76, 14, -22, -26, -18]],
		[3.0, "fall"],
	],
	"air_slam": [
		[0.35, [0, -90, -2, -50, 6, -70, -2, -72, 14, -22, -16, -20]],
		[0.75, [-16, -96, -2, -52, -14, -142, -28, -136, 6, -18, -26, -24]],
		[1.0, [24, -84, 0, -52, 72, -50, 66, -62, 2, -12, -30, -30]],
		[2.0, [26, -80, 0, -52, 64, -32, 58, -44, -2, -14, -32, -34]],
		[3.0, "fall"],
	],
	"air_kick": [
		[0.5, [0, -90, 0, -50, 16, -82, -12, -78, 16, -36, -10, -22]],
		[1.0, [-10, -90, 0, -48, -30, -96, 18, -72, 70, -24, -10, -26]],
		[2.0, [-10, -90, 0, -48, -32, -94, 18, -72, 68, -22, -10, -28]],
		[3.0, "fall"],
	],
	# The katana's cuts. Hand 1 is the hilt and BLADES below turns the blade, so
	# these place the body and the hands: raised to cut down, low to cut up.
	# Down across the body, from over the shoulder.
	"slash": [
		[0.5, [-6, -92, -2, -47, -4, -112, -10, -104, 22, 0, -20, 0]],
		[1.0, [14, -86, 4, -46, 40, -66, 30, -68, 30, 0, -24, 0]],
		[2.0, [16, -82, 4, -44, 34, -46, 26, -50, 30, 0, -24, 0]],
		[3.0, "idle"],
	],
	# Level, back across the chest.
	"cut": [
		[0.45, [-4, -88, -2, -46, -6, -70, -14, -68, 22, 0, -20, 0]],
		[1.0, [18, -86, 6, -46, 38, -72, 28, -72, 32, 0, -26, 0]],
		[2.0, [16, -86, 6, -45, 30, -74, 22, -74, 32, 0, -26, 0]],
		[3.0, "idle"],
	],
	# Up from the floor behind, rising with it.
	"rising": [
		[0.5, [8, -70, -4, -32, -6, -40, -12, -34, 22, 0, -20, 0]],
		[0.8, [12, -84, 4, -44, 30, -58, 22, -54, 24, 0, -18, -2]],
		[1.0, [10, -100, 4, -56, 50, -92, 40, -84, 22, 0, -16, -6]],
		[2.0, [2, -106, 4, -60, 16, -138, 12, -128, 20, -2, -12, -10]],
		[3.0, "idle"],
	],
	# Stepping in, up and out from the hip as if drawn from the scabbard.
	"draw_cut": [
		[0.5, [10, -80, -2, -42, -10, -52, -16, -48, 26, 0, -24, 0]],
		[1.0, [24, -84, 10, -44, 42, -76, 34, -72, 42, 0, -26, 0]],
		[2.0, [22, -86, 10, -45, 36, -104, 30, -96, 42, 0, -26, 0]],
		[3.0, "idle"],
	],
	# Both arms overhead, then straight down to the floor.
	"cleave": [
		[0.35, [-2, -86, -2, -46, 4, -70, 0, -64, 22, 0, -20, 0]],
		[0.75, [-10, -100, -2, -56, -8, -150, -12, -140, 20, -8, -16, -4]],
		[1.0, [26, -80, 4, -46, 50, -70, 40, -72, 34, 0, -28, 0]],
		[1.6, [28, -60, 2, -36, 48, -32, 38, -36, 32, 0, -30, 0]],
		[2.2, [26, -62, 2, -36, 46, -34, 36, -38, 32, 0, -30, 0]],
		[3.0, "idle"],
	],
	# Level, on the run, the blade trailing until it passes through.
	"dash_cut": [
		[0.5, [18, -74, 2, -40, -12, -58, -20, -56, 28, 0, -32, -6]],
		[1.0, [34, -76, 10, -44, 46, -66, 36, -66, 40, 0, -34, -4]],
		[2.0, [32, -76, 10, -44, 34, -70, 26, -70, 40, 0, -34, -4]],
		[3.0, "idle"],
	],
	"air_slash": [
		[0.5, [-4, -90, -2, -50, -6, -114, -12, -106, 14, -26, -14, -22]],
		[1.0, [14, -90, -2, -50, 38, -70, 28, -72, 14, -22, -26, -18]],
		[2.0, [14, -88, -2, -50, 32, -52, 24, -56, 14, -22, -26, -18]],
		[3.0, "fall"],
	],
	"air_cleave": [
		[0.35, [0, -90, -2, -50, 4, -76, 0, -70, 14, -22, -16, -20]],
		[0.75, [-14, -96, -2, -52, -10, -146, -14, -136, 6, -18, -26, -24]],
		[1.0, [24, -84, 0, -52, 48, -62, 38, -64, 2, -12, -30, -30]],
		[2.0, [26, -80, 0, -52, 44, -36, 34, -40, -2, -14, -32, -34]],
		[3.0, "fall"],
	],
}

# The katana through each cut: [phase, degrees, flat], as for ATTACKS. The blade
# turns the short way into its first key and as the numbers say after that.
# flat (0 if left out) lays the swing level: it then passes in front of the
# body instead of over or under it.
const BLADES := {
	"slash": [[0.5, -115.0], [1.0, 25.0], [2.0, 50.0], [3.0, GUARD]],
	"cut": [[0.45, 170.0, 1.0], [1.0, -5.0, 1.0], [2.0, -50.0, 1.0], [3.0, GUARD]],
	"rising": [[0.5, 140.0], [0.8, 45.0], [1.0, -32.0], [2.0, -105.0], [3.0, GUARD]],
	"draw_cut": [[0.5, 165.0], [1.0, -20.0], [2.0, -70.0], [3.0, GUARD]],
	"cleave": [[0.35, -70.0], [0.75, -110.0], [1.0, 15.0], [1.6, 35.0], [2.2, 35.0], [3.0, GUARD]],
	"dash_cut": [[0.5, 175.0, 1.0], [1.0, -5.0, 1.0], [2.0, -70.0, 1.0], [3.0, GUARD]],
	"air_slash": [[0.5, -120.0], [1.0, 25.0], [2.0, 55.0], [3.0, -70.0]],
	"air_cleave": [[0.35, -75.0], [0.75, -115.0], [1.0, 30.0], [2.0, 70.0], [3.0, -70.0]],
}

# The katana through a power, keyed in the same ticks: [tick, degrees, flat]. In the scabbard
# at the hip until the dash, whipped level through the cut and held there, flicked clean, then
# swung back over the shoulder to lie along the scabbard as it slides home. A guard that stops
# the cut throws it up and back instead, and it comes down to rest still drawn.
const POWER_BLADES := {
	"flash_cut": [[5.0, SHEATHED, 0.0], [50.0, SHEATHED, 0.0], [53.0, -5.0, 1.0], [55.0, -30.0, 1.0],
		[66.0, -36.0, 1.0], [72.0, 45.0, 0.0], [82.0, -185.0, 0.0], [110.0, -185.0, 0.0]],
	"flash_blocked": [[3.0, -46.0, 0.3], [10.0, -52.0, 0.3], [17.0, -118.0, 0.0], [28.0, -96.0, 0.0],
		[42.0, GUARD, 0.0]],
}

# Ki powers: same shape, but keyed in ticks (see powers.gd).
const POWERS := {
	"blast": [
		[3.0, [-8, -86, -4, -44, -36, -66, -30, -56, 26, 0, -28, 0]],
		[6.0, [-14, -88, -6, -44, -44, -74, -38, -62, 26, 0, -30, 0]],
		[8.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[12.0, [6, -88, -2, -45, 50, -90, 46, -78, 32, 0, -34, 0]],
		[17.0, "cast"],
		[24.0, "idle"],
	],
	"flash_step": [
		[5.0, "crouch"],
		[14.0, "idle"],
	],
	"rising_arc": [
		[5.0, "crouch"],
		[9.0, "raise_high"],
		[40.0, "idle"],
	],
	"chain_rush": [
		[4.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[8.0, "crouch"],
		[12.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[16.0, "crouch"],
		[20.0, "raise_high"],
		[32.0, "idle"],
	],
	"thunder_drop": [
		[9.0, "raise_high"],
		[40.0, "crouch"],
		[62.0, "idle"],
	],
	"thunderclap": [
		[6.0, "crouch"],
		[10.0, "raise_high"],
		[24.0, "idle"],
	],
	"volt_cyclone": [
		[3.0, [-10, -86, 0, -52, -44, -104, 40, -96, 62, -64, -10, -14]],
		[20.0, [-10, -86, 0, -52, -44, -104, 40, -96, 62, -64, -10, -14]],
		[24.0, "fall"],
	],
	"electric_cage": [
		[7.0, "raise_high"],
		[11.0, "raise_high"],
		[14.0, [30, -52, -6, -30, 46, -8, 34, -4, 34, 0, -34, 0]],
		[20.0, [30, -52, -6, -30, 46, -8, 34, -4, 34, 0, -34, 0]],
		[24.0, "idle"],
	],
	"spear_charge": [
		[7.0, [-16, -84, -2, -44, -50, -128, 46, -92, 34, 0, -34, 0]],
		[45.0, [-22, -80, -6, -40, -58, -124, 48, -90, 36, 0, -38, 0]],
	],
	"spear_throw": [
		[3.0, [34, -76, 8, -42, 84, -84, -36, -70, 44, 0, -36, 0]],
		[10.0, [34, -74, 8, -42, 80, -66, -40, -74, 44, 0, -36, 0]],
		[14.0, "idle"],
	],
	"thunder_dragon": [
		[8.0, "charge"],
		[17.0, "charge_deep"],
		[20.0, [26, -78, 2, -40, 72, -88, 70, -64, 40, 0, -42, 0]],
		[34.0, [22, -78, 0, -40, 70, -86, 68, -62, 40, 0, -42, 0]],
		[42.0, "idle"],
	],
	"barrage": [
		[4.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[9.0, "crouch"],
		[14.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[19.0, "raise_high"],
		[24.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[32.0, "raise_high"],
		[44.0, "idle"],
	],
	"spark": [
		[4.0, [-8, -86, -4, -44, -36, -66, -30, -56, 26, 0, -28, 0]],
		[7.0, [22, -84, 6, -44, 68, -78, 66, -66, 38, 0, -32, 0]],
		[18.0, "idle"],
	],
	"laser": [
		[4.0, [-20, -92, -4, -48, -30, -64, -36, -60, 22, 0, -26, 0]],
		[5.0, [22, -86, 2, -46, -20, -54, -28, -52, 30, 0, -30, 0]],
		[13.0, "glare"],
		[20.0, "idle"],
	],
	"volcano": [
		[4.0, [-20, -92, -4, -48, -30, -64, -36, -60, 22, 0, -26, 0]],
		[5.0, [22, -86, 2, -46, -20, -54, -28, -52, 30, 0, -30, 0]],
		[13.0, "glare"],
		[20.0, "idle"],
	],
	"kame_fire": [
		[3.0, [26, -80, 6, -42, 74, -76, 72, -64, 44, 0, -40, 0]],
		[8.0, "cast"],
		[50.0, [14, -84, 0, -42, 54, -72, 52, -62, 38, 0, -40, 0]],
		[60.0, "idle"],
	],
	"bomb_throw": [
		[4.0, [-20, -92, -4, -50, -26, -146, -48, -136, 22, 0, -28, -8]],
		[8.0, [24, -82, 6, -46, 70, -94, 62, -80, 38, 0, -30, 0]],
		[13.0, [28, -64, 2, -38, 58, -28, 46, -34, 36, 0, -30, 0]],
		[18.0, [24, -70, 2, -40, 52, -34, 40, -40, 34, 0, -30, 0]],
		[26.0, "idle"],
	],
	# Bend to the snow, wind up, let go on tick 16 (see snow.gd).
	"snowball": [
		[7.0, [18, -60, -4, -28, 34, -6, 6, -30, 22, 0, -18, 0]],
		[12.0, [-10, -90, -4, -48, -34, -110, 16, -76, 22, 0, -24, 0]],
		[16.0, [22, -84, 6, -46, 62, -98, -6, -70, 36, 0, -30, 0]],
		[22.0, [26, -74, 4, -42, 50, -50, -10, -66, 34, 0, -30, 0]],
		[34.0, "idle"],
	],
	# Arm cocked by the ear, then snapped forward on tick 7 (see weapons.gd).
	"kunai_throw": [
		[4.0, [-8, -90, -2, -48, -30, -102, 14, -74, 22, 0, -24, 0]],
		[7.0, [20, -84, 6, -46, 66, -84, -8, -68, 36, 0, -30, 0]],
		[12.0, [24, -76, 4, -42, 54, -58, -10, -66, 34, 0, -30, 0]],
		[22.0, "idle"],
	],
	# Hands meet in a seal; the clone appears on tick 12 (see ninja.gd).
	"clone_cast": [
		[6.0, [0, -90, 0, -48, 16, -80, 14, -76, 20, 0, -20, 0]],
		[12.0, [2, -95, 0, -50, 14, -94, 12, -88, 20, 0, -20, 0]],
		[18.0, [4, -90, 0, -48, 22, -84, 16, -76, 22, 0, -20, 0]],
		[24.0, "idle"],
	],
	# Flash Cut, on one timeline (see _flash_at): the crouch before the cutscene (0-10), the
	# cutscene itself (10-50: the blade slides out of the scabbard, the hip held still under
	# it), the dash and the cut (50-56), the follow-through held (to 66), the flick (72), and
	# the sheathing: the point found at the scabbard's mouth (82), the blade slid slowly home
	# (to 100) and clicked shut (103), the hip held still again.
	"flash_cut": [
		[5.0, [16, -64, -2, -30, 12, -38, 2, -36, 30, 0, -24, 0]],
		[10.0, [18, -62, -2, -30, 12, -38, 2, -36, 32, 0, -26, 0]],
		[18.0, [20, -62, -2, -30, 20, -38, 2, -36, 32, 0, -26, 0]],
		[44.0, [24, -63, -2, -30, 38, -40, 2, -36, 34, 0, -26, 0]],
		[50.0, [28, -64, -2, -30, 54, -41, 2, -36, 36, 0, -28, 0]],
		[53.0, [30, -70, 6, -38, 56, -60, 44, -58, 42, 0, -32, 0]],
		[55.0, [30, -68, 6, -36, 60, -66, 48, -62, 44, 0, -34, 0]],
		[66.0, [30, -66, 6, -35, 62, -64, 50, -60, 44, 0, -34, 0]],
		[72.0, [20, -80, 2, -42, 44, -54, 34, -52, 34, 0, -28, 0]],
		[82.0, [16, -82, 0, -42, 60, -54, 4, -48, 28, 0, -24, 0]],
		[100.0, [10, -86, 0, -42, 19, -50, 4, -48, 26, 0, -22, 0]],
		[103.0, [8, -86, 0, -42, 14, -50, 4, -48, 26, 0, -22, 0]],
		[110.0, "idle"],
	],
	# A Flash Cut stopped by a guard (see Ninja.FLASH_BLOCKED): the blade driven into it and
	# held there (to 10), thrown back off it (17), and the Ninja finding its feet again.
	"flash_blocked": [
		[3.0, [28, -72, 6, -38, 42, -56, 32, -52, 42, 0, -32, 0]],
		[10.0, [31, -70, 7, -37, 45, -55, 35, -51, 42, 0, -32, 0]],
		[17.0, [-18, -86, -4, -45, -6, -98, -14, -92, 16, 0, -34, 0]],
		[28.0, [-10, -90, -4, -47, 8, -82, 0, -80, 18, 0, -28, 0]],
		[42.0, "idle"],
	],
	# Both hands cupped at the hip while the Rasengan spins up (see ninja.gd).
	"rasengan_form": [
		[6.0, [4, -84, 0, -44, 6, -52, -22, -58, 26, 0, -24, 0]],
		[18.0, [6, -82, 0, -42, -10, -48, -28, -64, 28, 0, -26, 0]],
	],
	# Arriving at a kunai that landed.
	"warp": [
		[3.0, "crouch"],
		[6.0, "idle"],
	],
	# Landing out of a Substitution.
	"substitute": [
		[4.0, "crouch"],
		[10.0, "idle"],
	],
}
# Held powers move between two poses as they build.
const HOLDS := {
	"powerup": ["charge", "flex"],
	"kame_charge": ["charge", "charge_deep"],
	"bomb_charge": ["raise", "raise_high"],
}

var pose: Array = POSES.idle.duplicate()
var rot := 0.0           # whole-body turn about the hip; LYING = flat on the back
var nod := 0.0           # turn of the head on top of that, so it can watch something
var trail: Array = []    # {"at", "life", "id"}: stage points the striking limb passed
var from: Array = []     # pose the current clip blends out of
var clip := ""
var clip_t := 0
var swing := 0
var hurt := "hurt_head"
var parry_ttl := 0
var burst_ttl := 0
var spin_ttl := 0        # ticks left of a somersault
var dip := 0.0
var last_hp := -1
var blade := GUARD       # the katana's angle now, for a fighter that carries one
var flat := 0.0          # and how level its swing is (see BLADES)
var blade_from := Vector2(GUARD, 0.0)   # both, when the current clip began
var grip := 0.0          # 1 with both hands on the hilt
var scabbard := 0.0      # how solid the scabbard at the hip is: it is there for a Flash Cut

static func phase(mv: Dictionary, t: float) -> float:
	var s := float(mv.startup)
	var h := float(mv.hold)
	if t <= s:
		return t / s
	if t <= s + h:
		return 1.0 + (t - s) / h
	return minf(3.0, 2.0 + (t - s - h) / float(mv.recovery))

static func blend(a: Array, b: Array, k: float) -> Array:
	var out := []
	for j in 12:
		out.append(lerpf(a[j], b[j], k))
	return out

## armed: the fighter carries a sword, which changes the stances a clip ends in.
static func sample(keys: Array, at: float, start: Array, armed := false) -> Array:
	var prev := start
	var prev_at := 0.0
	for n in keys.size():
		var next: Array = keys[n][1] if keys[n][1] is Array else POSES[ARMED.get(keys[n][1], keys[n][1]) if armed else keys[n][1]]
		var next_at: float = keys[n][0]
		if at < next_at:
			var k := (at - prev_at) / (next_at - prev_at)
			# Settle into the wind-up; ease through everything after contact.
			if n == 0:
				k = 1.0 - (1.0 - k) * (1.0 - k)
			elif prev_at >= 1.0:
				k = smoothstep(0.0, 1.0, k)
			return blend(prev, next, k)
		prev = next
		prev_at = next_at
	return prev.duplicate()

static func attack_pose(move: String, t: float, start: Array, armed := false) -> Array:
	var ph := phase(Moves.MOVES[move], t)
	var out := sample(ATTACKS[move], ph, start, armed)
	if move == "spin" and ph < 1.0:
		# Mirror the body through one full turn, facing the foe again at contact.
		var turn := cos(TAU * smoothstep(0.0, 1.0, ph))
		for j in range(0, 12, 2):
			out[j] *= turn
	return out

## The katana (degrees, flat) t ticks into a cut that began with it at `start`.
static func blade_at(move: String, t: float, start: Vector2) -> Vector2:
	var ph := phase(Moves.MOVES[move], t)
	var prev := start
	var prev_at := 0.0
	for key in BLADES[move]:
		var next := Vector2(key[1], key[2] if key.size() > 2 else 0.0)
		if ph < key[0]:
			var k: float = (ph - prev_at) / (key[0] - prev_at)
			# Settle into the wind-up, then whip through to the contact tick.
			if prev_at == 0.0:
				prev.x = next.x + wrapf(prev.x - next.x, -180.0, 180.0)
				k = 1.0 - (1.0 - k) * (1.0 - k)
			elif key[0] == 1.0:
				k = pow(k, 1.6)
			return prev.lerp(next, k)
		prev = next
		prev_at = key[0]
	return prev

## As blade_at, for a power keyed in ticks.
static func power_blade(move: String, at: float, start: Vector2) -> Vector2:
	var prev := start
	var prev_at := 0.0
	for key in POWER_BLADES[move]:
		var next := Vector2(key[1], key[2])
		if at < key[0]:
			if prev_at == 0.0:
				prev.x = next.x + wrapf(prev.x - next.x, -180.0, 180.0)
			return prev.lerp(next, (at - prev_at) / (key[0] - prev_at))
		prev = next
		prev_at = key[0]
	return prev

## Where a Flash Cut is on its timeline: the cutscene plays between the wind-up and the dash.
func _flash_at(p, sim) -> float:
	var c: Dictionary = sim.cine
	if not c.is_empty() and c.get("kind", "") == "flash" and sim.fighters[c.owner] == p:
		return float(Ninja.FLASH_WIND + c.t)
	# The cutscene starts on the last tick of the wind-up: on that tick without one, it is over.
	if p.t >= Ninja.FLASH_WIND:
		return float(Ninja.FLASH_CUT + p.t)
	return float(p.t)

## The cut leaves a ribbon behind the blade.
func _flash_trail(p, at: float) -> void:
	if at > 50.0 and at <= 57.0:
		trail.append({"at": tip(p), "inner": tip(p, pose, blade, flat, 0.3), "life": TRAIL_LIFE, "id": swing})

## Where the katana reaches in a pose, `along` its length from the hand (1 = the point).
static func point(q: Array, deg: float, squash: float, along := 1.0) -> Vector2:
	var d := Vector2.from_angle(deg_to_rad(deg))
	return Vector2(q[4], q[5]) + Vector2(d.x, d.y * (1.0 - FLAT * squash)) * BLADE * along

## Screen position of a joint (index of its x in the pose).
func joint(p, j: int, q: Array = pose) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (Vector2(q[j], q[j + 1]) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, Sim.FLOOR - p.y + v.y)

func striking_joint(p) -> int:
	return LIMB[Moves.MOVES[p.move].limb]

## Screen position of the katana's point (or a spot `along` it), for a pose and a blade.
func tip(p, q: Array = pose, deg: float = blade, squash: float = flat, along := 1.0) -> Vector2:
	var hip := Vector2(q[2], q[3])
	var v := hip + (point(q, deg, squash, along) - hip).rotated(rot)
	return Vector2(p.x + v.x * p.face, minf(Sim.FLOOR, Sim.FLOOR - p.y + v.y))

## Which way the blade's point is travelling on screen, mid-cut.
func cut_dir(p) -> Vector2:
	var b := blade_at(p.move, p.t - 1.0, blade_from)
	return (tip(p) - tip(p, attack_pose(p.move, p.t - 1.0, from, true), b.x, b.y)).normalized()

## Where the current attack lands from: the blade's point, or the limb.
func strike_point(p) -> Vector2:
	return tip(p) if BLADES.has(p.move) else joint(p, striking_joint(p))

## True while the limb is swinging or extended.
func striking(p) -> bool:
	if p.state != "attack" or not ATTACKS.has(p.move):
		return false
	var ph := phase(Moves.MOVES[p.move], p.t)
	return ph >= 0.6 and ph <= 2.0

func on_hit(move: String) -> void:
	hurt = "hurt_gut" if move in ["kick", "spin", "air_kick", "knee", "slide"] else "hurt_head"

func on_parry() -> void:
	parry_ttl = 12

func on_parried() -> void:
	hurt = "stagger"
	pose = blend(pose, POSES.stagger, 0.7)

func on_burst() -> void:
	burst_ttl = 18
	pose = POSES.burst.duplicate()
	rot = 0.0

func on_land(hard: bool) -> void:
	dip = 16.0 if hard else 12.0

## A jump made in the air turns a somersault.
func on_air_jump() -> void:
	spin_ttl = SPIN

func update(p, sim) -> void:
	var struck: bool = last_hp >= 0 and p.hp < last_hp
	last_hp = p.hp
	for q in trail:
		q.life -= 1
	trail = trail.filter(func(q): return q.life > 0)
	dip *= 0.8
	parry_ttl = maxi(0, parry_ttl - 1)
	burst_ttl = maxi(0, burst_ttl - 1)
	spin_ttl = maxi(0, spin_ttl - 1) if p.state == "air" else 0
	scabbard = move_toward(scabbard, 1.0 if p.state == "power" and POWER_BLADES.has(p.move) else 0.0, 0.2)

	var attacking: bool = p.state == "attack" and ATTACKS.has(p.move)
	if attacking or (p.state == "power" and POWERS.has(p.move)):
		if clip != p.move or p.t < clip_t:
			from = pose.duplicate()
			blade_from = Vector2(wrapf(blade, -180.0, 180.0), flat)
			swing += 1
		clip = p.move
		clip_t = p.t
		var at: float = _flash_at(p, sim) if p.move == "flash_cut" else float(p.t)
		rot = lerp_angle(rot, 0.0, 0.5)
		if BLADES.has(p.move):
			var b := blade_at(p.move, p.t, blade_from)
			blade = b.x
			flat = b.y
		elif POWER_BLADES.has(p.move):
			var b := power_blade(p.move, at, blade_from)
			blade = b.x
			flat = b.y
		else:
			_rest_blade(p)
		if attacking:
			pose = attack_pose(p.move, p.t, from, p.kit.sword)
			if p.move == "flip":
				var turn := smoothstep(0.6, 2.5, phase(Moves.MOVES.flip, p.t))
				rot = wrapf(-TAU * turn, -PI, PI)
			_add_trail(p)
		else:
			# A held eye beam stays on its glare for as long as it lasts.
			pose = sample(POWERS[p.move], mini(p.t, 13) if p.move in ["laser", "volcano"] else at, from, p.kit.sword)
			if p.move == "flash_cut":
				_flash_trail(p, at)
			if p.move == "kame_fire":
				_tremble(sim.tick, 1.5)
		if p.move == "volt_cyclone":
			# Squash the pose across and through itself: the body turns on the spot.
			var turn := cos(p.t * TAU / 8.0)
			for n in range(0, 12, 2):
				pose[n] *= turn
		_grip(p)
		return
	clip = ""

	var goal := _goal(p, sim)
	# Snap into a hit so the contact frame held by hit-stop already shows it.
	var rate := 0.85 if struck or parry_ttl == 11 else 0.4
	pose = blend(pose, goal.pose, rate)
	rot = lerpf(rot, goal.rot, goal.get("turn", 0.3))
	_rest_blade(p)
	_grip(p)
	if HOLDS.has(p.move):
		_tremble(sim.tick, 0.5 + 1.5 * p.charge)

## Where the katana is held when it is not cutting.
func _blade_rest(p) -> float:
	if p.blocking or p.state == "blockstun":
		return -95.0    # upright, across the body
	if p.state in ["hitstun", "launched", "down"]:
		return -20.0
	if p.state == "attack":
		return -125.0   # kicking: drawn back out of the way
	if p.state == "dash":
		return 160.0 if p.dash_dir == p.face else -60.0   # trailing behind a run
	if p.y > 0.0:
		return -70.0
	return GUARD

func _rest_blade(p) -> void:
	var rest := _blade_rest(p)
	blade = lerpf(rest + wrapf(blade - rest, -180.0, 180.0), rest, 0.3)
	flat = lerpf(flat, 0.0, 0.3)

## Both hands on the hilt for a cut or a guard; anything else frees the second. It holds
## the scabbard while a Flash Cut's blade lies along it, going out or coming home.
func _grip(p) -> void:
	if not p.kit.sword:
		return
	var drawn: bool = POWER_BLADES.has(p.move) and absf(wrapf(blade - SHEATHED, -180.0, 180.0)) > 1.0
	var both: bool = BLADES.has(p.move) if p.state == "attack" else (drawn or (p.state in ["normal", "blockstun"] and p.y <= 0.0))
	if p.rasengan > 0 and p.state != "attack":
		both = false
		# The free hand holds the Rasengan out behind.
		if p.state != "power":
			pose[6] = lerpf(pose[6], -28.0, 0.5)
			pose[7] = lerpf(pose[7], -64.0, 0.5)
	grip = lerpf(grip, 1.0 if both else 0.0, 0.5)
	var hilt := point(pose, blade, flat, -HILT / BLADE)
	pose[6] = lerpf(pose[6], hilt.x, grip)
	pose[7] = lerpf(pose[7], hilt.y, grip)

## A stance by name: a sword changes how a fighter stands and guards.
func _named(p, id: String) -> Array:
	return POSES[ARMED.get(id, id) if p.kit.sword else id]

func _goal(p, sim) -> Dictionary:
	if p.state == "launched":
		var q: Array = POSES.tumble
		if p.bounced or p.vy < 0.0:
			# Straighten out and sink toward the floor for the landing.
			q = blend(POSES.down, POSES.tumble, clampf(p.y / 90.0, 0.0, 1.0))
		return {"pose": q, "rot": remap(clampf(p.vy, -6.0, 10.0), 10.0, -6.0, -0.5, LYING), "turn": 0.25}
	if p.state == "down" or (p.hp <= 0 and sim.winner != ""):
		return {"pose": POSES.down, "rot": LYING, "turn": 0.16 if p.state != "down" else 0.5}
	if p.state == "getup":
		var k: float = p.t / float(p.GETUP_TICKS)
		return {"pose": POSES.crouch if k < 0.6 else _named(p, "idle"), "rot": 0.0}
	if p.state == "hitstun":
		# Full recoil first, easing back to guard over the last ticks of stun.
		return {"pose": blend(_named(p, "idle"), POSES[hurt], clampf(p.stun / 10.0, 0.0, 1.0)), "rot": 0.0}
	if p.state == "blockstun":
		var q := _named(p, "block").duplicate()
		var push: float = p.stun / 10.0
		q[0] -= 8.0 * push
		q[2] -= 5.0 * push
		q[4] -= 6.0 * push
		q[6] -= 6.0 * push
		return {"pose": q, "rot": 0.0}
	if burst_ttl > 0:
		return {"pose": POSES.burst, "rot": 0.0}
	if parry_ttl > 0:
		return {"pose": POSES.parry, "rot": 0.0}
	if p.blocking:
		return {"pose": _named(p, "block"), "rot": 0.0}
	if HOLDS.has(p.move):
		var build: float = p.charge if p.move != "powerup" else 0.5 + 0.5 * sin(sim.tick * 0.25)
		return {"pose": blend(POSES[HOLDS[p.move][0]], POSES[HOLDS[p.move][1]], build), "rot": 0.0}
	if p.state == "squat":
		return {"pose": POSES.squat, "rot": 0.0}
	if p.state == "dash":
		return {"pose": POSES.dash if p.dash_dir == p.face else POSES.backdash, "rot": 0.0}
	if p.y > 0.0 and spin_ttl > 0:
		# Tucked, turning once head over heels.
		return {"pose": POSES.tuck, "rot": wrapf(TAU * (1.0 - spin_ttl / float(SPIN)), -PI, PI), "turn": 1.0}
	if p.y > 0.0:
		return {"pose": blend(POSES.fall, POSES.rise, clampf(p.vy / 8.0 + 0.5, 0.0, 1.0)), "rot": 0.0}
	return {"pose": _stance(p, sim), "rot": 0.0}

func _stance(p, sim) -> Array:
	var q := _named(p, "idle").duplicate()
	q[1] += sin(sim.tick * 0.08) * 2.0
	if p.skid:
		# Sliding with the feet planted: lean back against the travel, arms out.
		var slide: float = signf(p.vx) * p.face
		q[0] -= 10.0 * slide
		q[1] += 5.0
		q[3] += 7.0
		q[4] += 8.0 * slide
		q[5] += 14.0
		q[6] -= 30.0 * slide
		q[7] += 6.0
		q[8] += 12.0 * slide
		q[10] += 4.0 * slide
	elif p.vx != 0.0:
		var way: float = signf(p.vx) * p.face
		var step: float = sin(p.walk) * way
		q[0] += 4.0 * way
		q[4] -= step * 5.0
		q[6] += step * 5.0
		q[8] += step * 20.0
		q[10] -= step * 20.0
		# Lift whichever foot is moving in the travel direction.
		q[9] -= maxf(0.0, cos(p.walk)) * 9.0
		q[11] -= maxf(0.0, -cos(p.walk)) * 9.0
	for j in [1, 3, 5, 7]:
		q[j] += dip
	return q

func _tremble(tick: int, amount: float) -> void:
	var d := amount if tick % 2 == 0 else -amount
	for j in [0, 4, 6]:
		pose[j] += d

func _add_trail(p) -> void:
	var mv: Dictionary = Moves.MOVES[p.move]
	var j := striking_joint(p)
	var cut: bool = BLADES.has(p.move)
	for n in TRAIL_STEPS:
		var t: float = p.t - 1.0 + (n + 1.0) / TRAIL_STEPS
		var ph := phase(mv, t)
		if t <= 0.0 or ph < (0.5 if cut else 0.55) or ph > (1.9 if cut else 1.6):
			continue
		var q := attack_pose(p.move, t, from, p.kit.sword)
		if cut:
			# A blade sweeps a crescent: its point, and a spot nearer the hilt.
			var b := blade_at(p.move, t, blade_from)
			trail.append({"at": tip(p, q, b.x, b.y), "inner": tip(p, q, b.x, b.y, 0.3), "life": TRAIL_LIFE, "id": swing})
		else:
			trail.append({"at": joint(p, j, q), "life": TRAIL_LIFE, "id": swing})
