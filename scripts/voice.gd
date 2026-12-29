extends Node
## Fighter voices. Listens to the sim's moves; never writes to the sim.

# The shout cuts the chant off, so it always lands with the beam however long
# the charge was held.
const LINES := {
	"kame_charge": preload("res://assets/audio/kamehameha_chant.ogg"),
	"kame_fire": preload("res://assets/audio/kamehameha_shout.ogg"),
}

var players: Array[AudioStreamPlayer] = []
var last_move: Array = ["", ""]

func _ready() -> void:
	for i in 2:
		var player := AudioStreamPlayer.new()
		add_child(player)
		players.append(player)

## Call once per tick. A fighter knocked out of a move goes quiet.
func update(fighters: Array) -> void:
	for i in 2:
		var move: String = fighters[i].move
		if move == last_move[i]:
			continue
		last_move[i] = move
		players[i].stop()
		if LINES.has(move):
			players[i].stream = LINES[move]
			players[i].play()
