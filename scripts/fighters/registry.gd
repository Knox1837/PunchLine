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
