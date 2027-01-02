extends RefCounted
## Every fighter in the game. A new one is a folder beside these and a line here.

const ORDER := ["brawler", "ninja", "volt", "kicker", "cinder"]
const KITS := {
	"brawler": preload("res://scripts/fighters/brawler/kit.gd"),
	"ninja": preload("res://scripts/fighters/ninja/kit.gd"),
	"volt": preload("res://scripts/fighters/volt/kit.gd"),
	"kicker": preload("res://scripts/fighters/kicker/kit.gd"),
	"cinder": preload("res://scripts/fighters/cinder/kit.gd"),
}

static var _loaded := {}

## One of a fighter's files, loaded when first asked for: they lead back to the
## roster and the drawing code, which lead back here.
static func _part(id: String, file: String) -> GDScript:
	var path := "res://scripts/fighters/%s/%s.gd" % [id if id in ORDER else "brawler", file]
	if not _loaded.has(path):
		_loaded[path] = load(path)
	return _loaded[path]

## Where its rules differ (see rules.gd).
static func rules_for(id: String) -> GDScript:
	return _part(id, "rules")

## Where its look differs (see look.gd).
static func look_for(id: String) -> GDScript:
	return _part(id, "look")

## How the CPU uses its powers.
static func bot_for(id: String) -> GDScript:
	return _part(id, "bot")

## Its part in the scene before a match (see entrance.gd).
static func entrance_for(id: String) -> GDScript:
	return _part(id, "entrance")

## Its victory scene (see victory.gd).
static func victory_for(id: String) -> GDScript:
	return _part(id, "victory")

## Its badge on the select screen.
static func badge_for(id: String) -> GDScript:
	return _part(id, "badge")
