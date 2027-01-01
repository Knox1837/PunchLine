extends RefCounted
## The characters: the numbers the sim reads for each one. They are written in
## each fighter's own kit.gd. "brawler" reproduces the original fighter exactly.

const Registry := preload("res://scripts/fighters/registry.gd")

const DEFAULT := "brawler"
const ORDER := Registry.ORDER
const KITS := {
	"brawler": Registry.KITS.brawler.KIT,
	"ninja": Registry.KITS.ninja.KIT,
	"volt": Registry.KITS.volt.KIT,
	"kicker": Registry.KITS.kicker.KIT,
	"cinder": Registry.KITS.cinder.KIT,
}

static func get_kit(id: String) -> Dictionary:
	return KITS.get(id, KITS[DEFAULT])

## The id after this one in ORDER, wrapping around.
static func next_id(id: String) -> String:
	return ORDER[(ORDER.find(id) + 1) % ORDER.size()]
