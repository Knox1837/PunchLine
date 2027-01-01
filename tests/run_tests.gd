extends SceneTree

const SUITES := [
	preload("res://tests/suite_core.gd"),
	preload("res://tests/suite_combos.gd"),
	preload("res://tests/suite_anim.gd"),
	preload("res://tests/suite_fight.gd"),
	preload("res://tests/suite_audio.gd"),
	preload("res://tests/suite_clash.gd"),
	preload("res://tests/suite_stage.gd"),
	preload("res://tests/suite_items.gd"),
	preload("res://tests/suite_hazard.gd"),
	preload("res://tests/suite_snow.gd"),
	preload("res://tests/suite_weapons.gd"),
	preload("res://tests/suite_ninja.gd"),
	preload("res://tests/suite_moves2.gd"),
	preload("res://tests/suite_touch.gd"),
	preload("res://tests/suite_rounds.gd"),
	preload("res://tests/suite_volt.gd"),
	preload("res://tests/suite_air.gd"),
	preload("res://tests/suite_kicker.gd"),
	preload("res://tests/suite_ui.gd"),
	preload("res://tests/suite_cinder.gd"),
]
var failed := 0

func _init() -> void:
	for s in SUITES:
		var suite = s.new()
		for m in suite.get_method_list():
			var name: String = m.name
			if name.begins_with("test_"):
				suite.call(name, self)
	if failed == 0:
		print("ALL TESTS PASSED")
	quit(1 if failed > 0 else 0)

func check(title: String, got: Variant, want: Variant) -> void:
	if got == want:
		print("ok   ", title)
	else:
		failed += 1
		printerr("FAIL %s: got %s, want %s" % [title, got, want])
