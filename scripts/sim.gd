extends RefCounted
## Game rules only: no drawing, keyboard or network code.

const WIDTH := 900.0
const FLOOR := 420.0
const ATTACKS := {
	"punch": {"time": 18, "hit_at": 7, "reach": 55.0, "dmg": 6, "push": 7.0},
	"kick": {"time": 30, "hit_at": 13, "reach": 75.0, "dmg": 11, "push": 12.0},
}

var players: Array[Dictionary] = []
var winner := ""

func _init() -> void:
	reset()

static func no_input() -> Dictionary:
	return {"left": false, "right": false, "jump": false, "block": false, "punch": false, "kick": false}

func reset() -> void:
	players = [_make(220.0, "Blue"), _make(680.0, "Red")]
	winner = ""

func _make(x: float, title: String) -> Dictionary:
	return {"name": title, "x": x, "y": FLOOR, "vx": 0.0, "vy": 0.0, "hp": 100, "face": 1,
		"attack": "", "t": 0, "stun": 0, "block": false, "walk": 0.0, "held": no_input()}

## Advances the game by one tick (1/60 s).
func step(inputs: Array) -> void:
	if winner != "":
		return
	for i in 2:
		_move(players[i], players[1 - i], inputs[i])

	# Collect hits first so neither player gets priority
	var hits := []
	for i in 2:
		var p := players[i]
		var foe := players[1 - i]
		if p.attack == "":
			continue
		var a: Dictionary = ATTACKS[p.attack]
		p.t += 1
		var dx: float = (foe.x - p.x) * p.face
		if p.t == a.hit_at and dx > -10.0 and dx < a.reach + 12.0 and absf(foe.y - p.y) < 70.0:
			hits.append([foe, a, p.face])
		if p.t >= a.time:
			p.attack = ""

	for hit in hits:
		var foe: Dictionary = hit[0]
		var a: Dictionary = hit[1]
		var dir: int = hit[2]
		var blocked: bool = foe.block and foe.face == -dir
		foe.hp = maxi(0, foe.hp - (1 if blocked else a.dmg))
		foe.vx = dir * (a.push / 2.0 if blocked else a.push)
		if not blocked:
			foe.stun = 18
			foe.attack = ""

	var blue := players[0]
	var red := players[1]
	if blue.hp == 0 or red.hp == 0:
		if blue.hp == red.hp:
			winner = "Draw"
		else:
			winner = ("Blue" if blue.hp > 0 else "Red") + " wins"

func _move(p: Dictionary, foe: Dictionary, inp: Dictionary) -> void:
	var ground: bool = p.y >= FLOOR
	if p.stun > 0:
		p.stun -= 1
	var free: bool = p.stun == 0 and p.attack == ""
	p.block = free and ground and inp.block

	if free:
		p.face = 1 if foe.x >= p.x else -1
		p.vx = 0.0 if p.block else (float(inp.right) - float(inp.left)) * 4.5
		if inp.jump and ground and not p.block:
			p.vy = -13.0
		var type := ""
		if inp.kick and not p.held.kick:
			type = "kick"
		elif inp.punch and not p.held.punch:
			type = "punch"
		if type != "" and not p.block:
			p.attack = type
			p.t = 0
	elif ground:
		p.vx *= 0.8
	p.held = inp.duplicate()

	p.vy += 0.7
	p.x = clampf(p.x + p.vx, 25.0, WIDTH - 25.0)
	p.y = minf(FLOOR, p.y + p.vy)
	if p.y == FLOOR:
		p.vy = 0.0
	if ground and p.vx != 0.0:
		p.walk += 0.25
