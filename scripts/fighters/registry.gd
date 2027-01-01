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

static var _looks := {}

## How one fighter looks where it differs (see look.gd), loaded like its rules.
static func look_for(id: String) -> GDScript:
	if not _looks.has(id):
		_looks[id] = load("res://scripts/fighters/%s/look.gd" % (id if id in ORDER else "brawler"))
	return _looks[id]

## The rules of one fighter (see rules.gd). Loaded when first asked for, as the
## rules themselves lead back to the roster.
static func rules_for(id: String) -> GDScript:
	return load("res://scripts/fighters/%s/rules.gd" % (id if id in ORDER else "brawler"))

## How the CPU uses one fighter's powers.
static func bot_for(id: String) -> GDScript:
	return load("res://scripts/fighters/%s/bot.gd" % (id if id in ORDER else "brawler"))
