class_name Difficulty
extends RefCounted
## How hard missions are (BERT-FORGE §13.10). Every part is a setting of its own on the page "Difficulty"; the levels
## are names for a set of them, and moving any one makes it the player's own. Changing it works at once, in the
## middle of a mission too. Arenas have the bots' skill instead.
##
## A game can have other levels: DIFFICULTIES in game/defs/settings.gd, {id: {name, hint, values {part: number}}}.
## Read a part anywhere with Difficulty.of("foe_damage").

const OWN := "own"
## All 1 is the game as its tables say.
const PARTS := ["foe_damage", "foe_hp", "foe_aim", "foe_react", "foe_notice", "wave_size", "ammo_found"]
const LEVELS := {
	"easy": {"name": "Easy", "hint": "Enemies hit softer, aim worse and take longer to react.",
		"values": {"foe_damage": 0.55, "foe_hp": 0.8, "foe_aim": 0.75, "foe_react": 1.5, "foe_notice": 1.5, "wave_size": 0.75, "ammo_found": 1.5}},
	"normal": {"name": "Normal", "hint": "As the game was made.",
		"values": {"foe_damage": 1.0, "foe_hp": 1.0, "foe_aim": 1.0, "foe_react": 1.0, "foe_notice": 1.0, "wave_size": 1.0, "ammo_found": 1.0}},
	"hard": {"name": "Hard", "hint": "Enemies hit harder and quicker, and more of them come.",
		"values": {"foe_damage": 1.4, "foe_hp": 1.15, "foe_aim": 1.2, "foe_react": 0.75, "foe_notice": 0.8, "wave_size": 1.25, "ammo_found": 0.8}},
	"brutal": {"name": "Brutal", "hint": "Two or three mistakes and it's over.",
		"values": {"foe_damage": 2.0, "foe_hp": 1.3, "foe_aim": 1.4, "foe_react": 0.5, "foe_notice": 0.6, "wave_size": 1.5, "ammo_found": 0.6}},
}


static func levels() -> Dictionary:
	return Registry.settings_table.get("DIFFICULTIES", LEVELS)


static func of(part: String) -> float:
	return float(Game.settings.get(part, 1.0))


## False in a game that has a setting called "difficulty" of its own: the levels then stay out of it.
static func on() -> bool:
	return not (Registry.settings_table.get("SETTINGS", {}) as Dictionary).has("difficulty")


static func title() -> String:
	return Lang.t(str(levels().get(Game.settings.get("difficulty", "normal"), {}).get("name", Lang.later("Your own"))))


## What a level sets every part to. Parts it doesn't name are 1. Nothing for "own".
static func values(id: String) -> Dictionary:
	var out := {}
	if levels().has(id):
		var v: Dictionary = levels()[id].get("values", {})
		for p: String in PARTS:
			out[p] = float(v.get(p, 1.0))
	return out


## The level the parts add up to now, "own" if none.
static func matching() -> String:
	for id: String in levels():
		var v := values(id)
		if PARTS.all(func(p: String) -> bool: return is_equal_approx(of(p), float(v[p]))):
			return id
	return OWN


static func options() -> Array:
	return levels().keys().map(func(id: String) -> Array: return [id, str(levels()[id].name), str(levels()[id].get("hint", ""))]) + [[OWN, Lang.later("Your own"), Lang.later("Set the parts below as you like.")]]
