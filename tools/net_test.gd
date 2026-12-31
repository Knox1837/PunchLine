extends SceneTree
## Host and guest in one process over localhost, both mashing random keys.
## godot --headless --path . --script res://tools/net_test.gd

const Main := preload("res://main.tscn")
var games: Array = []
var frames := 0
var rng := RandomNumberGenerator.new()
var failed := false
var checked := 0

func _initialize() -> void:
	rng.seed = 7

func _setup() -> void:
	for n in ["A", "B"]:
		var holder := Node.new()
		holder.name = n
		root.add_child(holder)
		set_multiplayer(MultiplayerAPI.create_default_interface(), holder.get_path())
		var game = Main.instantiate()
		game.net.sample = func() -> Dictionary:
			var keys := {}
			for a in game.net.ACTIONS:
				keys[a] = rng.randf() < 0.25
			return keys
		holder.add_child(game)
		games.append(game)

func _physics_process(_delta: float) -> bool:
	frames += 1
	if frames == 1:
		_setup()
		return false
	var a = games[0].net
	var b = games[1].net
	if frames == 2:
		a.host()
		b.find(["127.0.0.1"])
	# Exercise restarts and changes asked for by either side.
	if frames == 600:
		b.request("fighter")
	if frames == 1200:
		a.request("stage")
	if a.desynced or b.desynced:
		failed = true
	if a.running and a.frame > 0 and a.frame % 60 == 0:
		checked += 1
	if frames < 1900:
		return false
	var ok: bool = not failed and a.running and b.running and a.match_id == 3 and b.match_id == 3 \
		and a.frame > 300 and checked > 5
	print("match %d/%d, ticks %d/%d, desync %s" % [a.match_id, b.match_id, a.frame, b.frame, failed])
	b.leave()
	print("NET TEST PASSED" if ok else "NET TEST FAILED")
	quit(0 if ok else 1)
	return false
