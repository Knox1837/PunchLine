extends Node
## Two-player online play. Both computers run the same deterministic Sim and
## send each other only their keys (delay-based lockstep). The host is Blue,
## the guest is Red. M opens the panel.

const Sim := preload("res://scripts/sim/sim.gd")
const PORT := 8910
const PROTOCOL := 6       # raise this when a change makes old copies disagree
const CHECK_EVERY := 60   # ticks between checks that both games still agree
const ACTIONS := ["left", "right", "jump", "block", "punch", "kick", "ki"]
const FIND_PORT := 8911   # where a host answers "is anyone there?"
const FIND_ASK := "PunchLine?"
const FIND_HERE := "PunchLine!"
const FIND_EVERY := 0.5   # seconds between calls
const FIND_FOR := 6.0     # and how long before giving up

var game: Node2D          # main.gd
var side := 0             # 0 = Blue (host), 1 = Red (guest)
var peer_id := 0          # the other player, 0 while there is none
var running := false      # an online match is being played
var match_id := 0         # tells a match's messages from the last one's
var frame := 0            # next tick to simulate
var delay := 4            # ticks between pressing a key and seeing it
var sent := 0             # last tick our keys were sent for
var mine := {}            # tick: keys as bits
var theirs := {}
var my_sums := {}         # tick: checksum
var their_sums := {}
var desynced := false
var waiting := 0          # ticks spent waiting for the other side
var rtt_ms := 100
var sample: Callable      # reads this player's keys
var beacon: PacketPeerUDP   # a host listening for players nearby
var finder: PacketPeerUDP   # a player looking for a host
var find_at: Array = []     # the addresses being asked
var find_left := 0.0
var find_wait := 0.0

var panel: PanelContainer
var status: Label
var badge: Label
var address: LineEdit

func _ready() -> void:
	if not sample.is_valid():
		sample = func() -> Dictionary: return game.read_keys(0)
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(func(_id): leave("Your friend left the game."))
	multiplayer.connected_to_server.connect(func(): _hello.rpc_id(1, PROTOCOL))
	multiplayer.connection_failed.connect(func(): leave("Could not connect. Check the code and that your friend is hosting."))
	multiplayer.server_disconnected.connect(func(): leave("The host closed the game."))
	_build_ui()

func online() -> bool:
	return running

func panel_open() -> bool:
	return panel.visible

## Returns true if the key was used up here.
func handle_key(code: int) -> bool:
	if code == KEY_M or (code == KEY_ESCAPE and panel.visible):
		panel.visible = not panel.visible
		return true
	if panel.visible:
		return true
	if not running:
		return false
	if code == KEY_R:
		request("restart")
	elif code == KEY_N:
		request("stage")
	elif code in [KEY_1, KEY_2]:
		request("fighter")   # your own fighter, whichever side you are
	return code in [KEY_R, KEY_N, KEY_P, KEY_1, KEY_2]

# --- Connecting ---

func host() -> void:
	leave("")
	var enet := ENetMultiplayerPeer.new()
	if enet.create_server(PORT, 1) != OK:
		status.text = "Could not host: is port %d already in use?" % PORT
		return
	multiplayer.multiplayer_peer = enet
	side = 0
	beacon = PacketPeerUDP.new()
	if beacon.bind(FIND_PORT, "0.0.0.0") != OK:
		beacon = null   # the invite code still works
	var codes := invite_codes(game.mobile)
	if not codes.is_empty():
		address.text = codes[0]
	status.text = "Hosting. On the same Wi-Fi or hotspot, your friend can press Find a nearby game. Or send them a code:\n%s\nWaiting..." % ", ".join(codes)

## Looks for a host on this Wi-Fi or hotspot and joins the first to answer.
func find(targets: Array = []) -> void:
	leave("")
	finder = PacketPeerUDP.new()
	if finder.bind(0, "0.0.0.0") != OK:
		finder = null
		status.text = "Could not search. Type the invite code instead."
		return
	finder.set_broadcast_enabled(true)
	find_at = targets if not targets.is_empty() else find_targets(IP.get_local_addresses())
	find_left = FIND_FOR
	find_wait = 0.0
	status.text = "Looking for a nearby game..."

## Where to call: everyone on each network, and its first address, which on a
## phone's hotspot is the phone itself (some phones drop calls to everyone).
static func find_targets(addresses: PackedStringArray) -> Array:
	var out: Array = ["255.255.255.255"]
	for ip in addresses:
		if _usable(ip):
			var net := ip.substr(0, ip.rfind(".") + 1)
			for target in [net + "1", net + "255"]:
				if not out.has(target):
					out.append(target)
	return out

func _process(delta: float) -> void:
	_answer_calls()
	if finder != null:
		_search(delta)

func _answer_calls() -> void:
	while beacon != null and beacon.get_available_packet_count() > 0:
		var asked := beacon.get_packet().get_string_from_utf8()
		if asked == FIND_ASK and peer_id == 0:
			beacon.set_dest_address(beacon.get_packet_ip(), beacon.get_packet_port())
			beacon.put_packet((FIND_HERE + str(PROTOCOL)).to_utf8_buffer())

func _search(delta: float) -> void:
	while finder.get_available_packet_count() > 0:
		var answer := finder.get_packet().get_string_from_utf8()
		if not answer.begins_with(FIND_HERE):
			continue
		if answer != FIND_HERE + str(PROTOCOL):
			leave("You two have different versions of the game.")
		else:
			join(finder.get_packet_ip())
		return
	find_left -= delta
	find_wait -= delta
	if find_left <= 0.0:
		leave("No game found. Check that you share a Wi-Fi or hotspot and your friend is hosting.")
	elif find_wait <= 0.0:
		find_wait = FIND_EVERY
		for target in find_at:
			finder.set_dest_address(target, FIND_PORT)
			finder.put_packet(FIND_ASK.to_utf8_buffer())

func join(code: String) -> void:
	leave("")
	code = code.strip_edges()
	var port := PORT
	if code.count(":") == 1:
		port = int(code.get_slice(":", 1))
		code = code.get_slice(":", 0)
	var enet := ENetMultiplayerPeer.new()
	if code == "" or enet.create_client(code, port) != OK:
		status.text = "That invite code is not valid."
		return
	multiplayer.multiplayer_peer = enet
	side = 1
	status.text = "Connecting to %s..." % code

func leave(message: String = "You left the online game.") -> void:
	var was_running := running
	running = false
	peer_id = 0
	var old := multiplayer.multiplayer_peer
	if old is ENetMultiplayerPeer:
		old.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	beacon = null   # dropping these closes their sockets
	finder = null
	status.text = message
	badge.text = ""
	if was_running:
		game.start_match(game.sim.stage_id, game.sim.picks)
		panel.visible = true

## This device's IPv4 addresses, the likeliest one first.
static func invite_codes(mobile := false) -> Array:
	var out: Array = []
	for ip in IP.get_local_addresses():
		if _usable(ip):
			out.append(ip)
	# 100.x is usually Tailscale, which works over the internet. A phone also has
	# mobile data addresses, so there the hotspot or Wi-Fi one goes first.
	var first: Array = ["192.168.", "172."] if mobile else ["100."]
	var likely := func(ip: String) -> bool: return first.any(func(start): return ip.begins_with(start))
	out.sort_custom(func(a, b): return likely.call(a) and not likely.call(b))
	return out

static func _usable(ip: String) -> bool:
	return ip.count(".") == 3 and not ip.begins_with("127.") and not ip.begins_with("169.254.")

func _on_peer_connected(id: int) -> void:
	peer_id = id

@rpc("any_peer", "call_remote", "reliable")
func _hello(version: int) -> void:
	if side != 0:
		return
	if version != PROTOCOL:
		_reject.rpc_id(peer_id)
		return
	_ping.rpc_id(peer_id, Time.get_ticks_msec())

@rpc("any_peer", "call_remote", "reliable")
func _reject() -> void:
	leave("You two have different versions of the game.")

@rpc("any_peer", "call_remote", "reliable")
func _ping(at: int) -> void:
	_pong.rpc_id(multiplayer.get_remote_sender_id(), at)

@rpc("any_peer", "call_remote", "reliable")
func _pong(at: int) -> void:
	rtt_ms = Time.get_ticks_msec() - at
	_new_match(game.sim.stage_id, game.sim.picks)

# --- Matches ---

## Restart, next stage or next fighter. Only the host starts matches, so both
## sides always get them in the same order.
func request(what: String) -> void:
	if side == 0:
		_apply_request(what, 0)
	else:
		_ask.rpc_id(1, what)

@rpc("any_peer", "call_remote", "reliable")
func _ask(what: String) -> void:
	if side == 0 and running:
		_apply_request(what, 1)

func _apply_request(what: String, who: int) -> void:
	var stage: String = game.sim.stage_id
	var picks: Array = game.sim.picks.duplicate()
	if what == "stage":
		stage = game.Stage.next_id(stage)
	elif what == "fighter":
		picks[who] = game.Roster.next_id(picks[who])
	_new_match(stage, picks)

func _new_match(stage: String, picks: Array) -> void:
	var lag := clampi(ceili(rtt_ms * 0.5 / (1000.0 / 60.0)) + 2, 3, 15)
	_start.rpc_id(peer_id, match_id + 1, stage, picks, lag)
	_start(match_id + 1, stage, picks, lag)

@rpc("any_peer", "call_remote", "reliable")
func _start(id: int, stage: String, picks: Array, lag: int) -> void:
	if side == 1:
		peer_id = 1
	match_id = id
	delay = lag
	frame = 0
	sent = delay - 1
	mine = {}
	theirs = {}
	for t in delay:
		mine[t] = 0
		theirs[t] = 0
	my_sums = {}
	their_sums = {}
	desynced = false
	waiting = 0
	running = true
	panel.visible = false
	game.start_match(stage, picks)
	_update_badge()

# --- Play ---

## Called once a physics frame instead of the offline tick.
func step() -> void:
	while sent < frame + delay:
		sent += 1
		mine[sent] = 0 if panel.visible else pack(sample.call())
		_keys.rpc_id(peer_id, match_id, sent, mine[sent])
	if not theirs.has(frame):
		waiting += 1
		if waiting == 30:
			_update_badge()
		return
	var was_stalled := waiting >= 30
	waiting = 0
	if was_stalled:
		_update_badge()
	var inputs: Array = [null, null]
	inputs[side] = unpack(mine[frame])
	inputs[1 - side] = unpack(theirs[frame])
	mine.erase(frame)
	theirs.erase(frame)
	game.tick(inputs)
	frame += 1
	if frame % CHECK_EVERY == 0:
		my_sums[frame] = checksum()
		_sum.rpc_id(peer_id, match_id, frame, my_sums[frame])
		_compare(frame)

@rpc("any_peer", "call_remote", "reliable")
func _keys(id: int, tick: int, bits: int) -> void:
	if id == match_id:
		theirs[tick] = bits

@rpc("any_peer", "call_remote", "reliable")
func _sum(id: int, tick: int, value: int) -> void:
	if id == match_id:
		their_sums[tick] = value
		_compare(tick)

func _compare(tick: int) -> void:
	if my_sums.has(tick) and their_sums.has(tick):
		if my_sums[tick] != their_sums[tick]:
			desynced = true
			push_warning("Online games differ at tick %d" % tick)
			_update_badge()
		my_sums.erase(tick)
		their_sums.erase(tick)

func checksum() -> int:
	var r = game.rounds
	var state: Array = [game.sim.tick, game.sim.winner, r.number, r.wins, r.intro, r.since_ko]
	for f in game.sim.fighters:
		state.append_array([f.x, f.y, f.hp, f.ki, f.shadow, f.state, f.move])
	return hash(state)

static func pack(keys: Dictionary) -> int:
	var bits := 0
	for n in ACTIONS.size():
		if keys.get(ACTIONS[n], false):
			bits |= 1 << n
	return bits

static func unpack(bits: int) -> Dictionary:
	var out := Sim.no_input()
	for n in ACTIONS.size():
		out[ACTIONS[n]] = bits & (1 << n) != 0
	return out

# --- Screen ---

func _update_badge() -> void:
	var text := "ONLINE: you are %s" % ["BLUE", "RED"][side]
	if not game.mobile:
		text += "   (M: menu)"
	if desynced:
		text = "OUT OF SYNC: " + ("restart from MENU" if game.mobile else "press R to restart")
	elif waiting >= 30:
		text = "Waiting for your friend..."
	badge.text = text

func _build_ui() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	badge = Label.new()
	badge.position = Vector2(0, 472)
	badge.size = Vector2(900, 20)
	badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layer.add_child(badge)
	panel = PanelContainer.new()
	# High up on a phone, clear of the on-screen keyboard.
	panel.position = Vector2(250, 8 if game.mobile else 130)
	panel.custom_minimum_size = Vector2(400, 0)
	panel.visible = false
	if game.mobile:
		panel.add_theme_stylebox_override("panel", game.Touch.solid_panel())
	layer.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var title := Label.new()
	title.text = "Play with a friend" if game.mobile else "Play with a friend   (M or Esc closes)"
	box.add_child(title)
	if game.mobile:
		_button(box, "Close", func(): panel.visible = false)
	_button(box, "Host a match", host)
	_button(box, "Find a nearby game", func(): find())
	address = LineEdit.new()
	address.placeholder_text = "Friend's invite code, e.g. 192.168.1.20"
	address.text_submitted.connect(join)
	box.add_child(address)
	_button(box, "Join", func(): join(address.text))
	var row := HBoxContainer.new()   # side by side, to fit a phone's screen
	box.add_child(row)
	_button(row, "Copy code", func(): DisplayServer.clipboard_set(address.text))
	_button(row, "Leave", leave)
	for b in row.get_children():
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.custom_minimum_size = Vector2(380, 0)
	box.add_child(status)

func _button(box: Control, text: String, action: Callable) -> void:
	var b := Button.new()
	b.text = text
	# Space is jump: a focused button must not swallow it.
	b.focus_mode = Control.FOCUS_NONE
	if game.mobile:
		b.custom_minimum_size = Vector2(0, 40)
	b.pressed.connect(action)
	box.add_child(b)
