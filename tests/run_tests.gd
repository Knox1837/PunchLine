extends SceneTree

const Sim := preload("res://scripts/sim.gd")
var failed := 0

func _init() -> void:
	check("punch does 6 damage, once while held", fight("punch", false), 94)
	check("kick does 11 damage", fight("kick", false), 89)
	check("block reduces damage to 1", fight("kick", true), 99)
	var sim := Sim.new()
	sim.players[1].hp = 0
	sim.step([Sim.no_input(), Sim.no_input()])
	check("declares a winner", sim.winner, "Blue wins")
	if failed == 0:
		print("ALL TESTS PASSED")
	quit(1 if failed > 0 else 0)

func fight(attack: String, block: bool) -> int:
	var sim := Sim.new()
	sim.players[0].x = 400.0
	sim.players[1].x = 450.0
	var blue := Sim.no_input()
	var red := Sim.no_input()
	blue[attack] = true
	red.block = block
	for i in 60:
		sim.step([blue, red])
	return sim.players[1].hp

func check(title: String, got: Variant, want: Variant) -> void:
	if got == want:
		print("ok   ", title)
	else:
		failed += 1
		printerr("FAIL %s: got %s, want %s" % [title, got, want])
