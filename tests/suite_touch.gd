extends RefCounted
## The phone layout's controls.

const Touch := preload("res://scripts/ui/touch.gd")
const Main := preload("res://scripts/main.gd")
const Net := preload("res://scripts/net/net.gd")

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

func test_touch_layout_is_saved_and_used(t) -> void:
	var path := "user://test_touch_controls.cfg"
	var touch = Touch.new()
	touch.pad_position = Vector2(500, 250)
	touch.button_positions[0] = Vector2(300, 250)
	touch._save_layout(path)
	var restored = Touch.new()
	restored._load_layout(path)
	t.check("the moved pad and button are restored",
		[restored.pad_position, restored.button_positions[0]],
		[Vector2(500, 250), Vector2(300, 250)])
	restored.press(0, Vector2(300, 250))
	t.check("the moved button still punches", _down(restored.read()), ["punch"])
	restored.release(0)
	restored.press(0, restored.pad_position + Vector2(60, 0))
	t.check("the moved pad still walks", _down(restored.read()), ["right"])
	DirAccess.remove_absolute(path)
	touch.free()
	restored.free()

func test_touch_layout_drag_moves_controls(t) -> void:
	var touch = Touch.new()
	touch.customizing = true
	var old_button: Vector2 = touch.button_positions[0]
	touch._start_layout_drag(0, old_button + Vector2(10, 0))
	touch._drag_layout_control(0, old_button + Vector2(70, 35))
	t.check("dragging a button moves its hit target", touch.button_positions[0], Vector2(760, 470))
	touch._stop_layout_drag(0)
	var old_pad: Vector2 = touch.pad_position
	touch._start_layout_drag(1, old_pad)
	touch._drag_layout_control(1, old_pad + Vector2(-40, -30))
	t.check("dragging the pad moves its center", touch.pad_position, Vector2(94, 375))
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
