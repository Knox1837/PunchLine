extends RefCounted
## Which keys each player fights with. Changed from the Controls screen and
## remembered between sessions.

const PATH := "user://controls.cfg"
const ACTIONS := ["left", "right", "jump", "block", "punch", "kick", "ki"]
const LABELS := {"left": "Move left", "right": "Move right", "jump": "Jump", "block": "Block", "punch": "Punch", "kick": "Kick", "ki": "Ki power"}
const DEFAULTS := [
	{"left": KEY_A, "right": KEY_D, "jump": KEY_SPACE, "block": KEY_S, "punch": KEY_F, "kick": KEY_G, "ki": KEY_H},
	{"left": KEY_LEFT, "right": KEY_RIGHT, "jump": KEY_UP, "block": KEY_DOWN, "punch": KEY_K, "kick": KEY_L, "ki": KEY_SEMICOLON},
]
# The keyboard shortcuts: a fighting key on one of these would do both.
const RESERVED := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_R, KEY_N, KEY_P, KEY_M, KEY_1, KEY_2]
const SHORT := {KEY_SEMICOLON: ";", KEY_COMMA: ",", KEY_PERIOD: ".", KEY_SLASH: "/", KEY_APOSTROPHE: "'",
	KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_QUOTELEFT: "`"}

var keys: Array = DEFAULTS.duplicate(true)

## Gives the action that key. An action already on it takes the old key, so no
## key ever does two things. Returns false for a key the game keeps.
func rebind(side: int, action: String, code: int) -> bool:
	if code == KEY_NONE or code in RESERVED:
		return false
	var old: int = keys[side][action]
	for other in keys:
		for name in ACTIONS:
			if other[name] == code:
				other[name] = old
	keys[side][action] = code
	return true

func reset() -> void:
	keys = DEFAULTS.duplicate(true)

func key_name(side: int, action: String) -> String:
	var code: int = keys[side][action]
	return SHORT.get(code, OS.get_keycode_string(code).to_upper())

func save(path := PATH) -> void:
	var file := ConfigFile.new()
	for side in 2:
		for action in ACTIONS:
			file.set_value("p%d" % side, action, keys[side][action])
	file.save(path)

func load_from(path := PATH) -> void:
	reset()
	var file := ConfigFile.new()
	if file.load(path) != OK:
		return
	var used := {}
	for side in 2:
		for action in ACTIONS:
			var code = file.get_value("p%d" % side, action, keys[side][action])
			if code is int and code != KEY_NONE and not code in RESERVED:
				keys[side][action] = code
			used[keys[side][action]] = true
	if used.size() < ACTIONS.size() * 2:
		reset()
