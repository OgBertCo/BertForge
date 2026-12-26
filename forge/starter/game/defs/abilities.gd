extends RefCounted
## Abilities (docs/ENGINE.md §8.2). What one does is a small script that extends AbilityBase; its
## picture is a recipe in ability_icons.gd. A character has up to five.

const ICON_DIR := "res://game/assets/ui/abilities/"

const ABILITIES := {
	"frag_grenade": {"name": "Grenade", "glyph": "G", "color": "#ff9a3d", "cooldown": 10.0,
		"script": "res://game/abilities/frag_grenade.gd"},
	"dash": {"name": "Dash", "glyph": ">>", "color": "#3de0ff", "cooldown": 4.0, "charges": 2,
		"script": "res://game/abilities/dash.gd"},
}
