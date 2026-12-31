extends RefCounted
## The phone layout's controls.

const Touch := preload("res://scripts/touch.gd")
const Main := preload("res://scripts/main.gd")
const Net := preload("res://scripts/net.gd")

func test_nearby_targets(t) -> void:
	var found: Array = Net.find_targets(PackedStringArray(["127.0.0.1", "fe80::1", "172.20.10.3"]))
	t.check("a search calls everyone and the hotspot's own phone", found, ["255.255.255.255", "172.20.10.1", "172.20.10.255"])

static func _down(keys: Dictionary) -> Array:
	var out: Array = keys.keys().filter(func(k): return keys[k])
	out.sort()
	return out

func test_touch_controls(t) -> void:
	var touch = Touch.new()
	touch.press(0, Touch.PAD + Vector2(60, 0))
	touch.press(1, Touch.BUTTONS[0][1])
	t.check("two thumbs walk and punch", _down(touch.read()), ["punch", "right"])
	touch.drag(0, Touch.PAD + Vector2(-50, -50))
	touch.release(1)
	t.check("the pad slides to a diagonal", _down(touch.read()), ["jump", "left"])
	touch.drag(0, Touch.PAD + Vector2(0, 300))
	t.check("a thumb that strays stays on the pad", _down(touch.read()), ["block"])
	touch.release(0)
	touch.press(0, Touch.BUTTONS[3][1])
	touch.release(0)
	t.check("a tap between ticks still counts", _down(touch.read()), ["kick", "punch"])
	t.check("but only once", _down(touch.read()), [])
	touch.free()

func test_touch_opponent(t) -> void:
	var game = Main.new()
	game.mobile = true
	game.start_match("arena", ["brawler", "ninja"])
	t.check("a phone match is against the CPU", game.use_ai, true)
	game.net.running = true
	game.start_match("arena", ["brawler", "ninja"])
	t.check("an online one is not", game.use_ai, false)
	for node in [game.glow, game.voice, game.sfx, game.net, game]:
		node.free()
