extends RefCounted
## Playable characters (docs/ENGINE.md §8.1). "body" is a model painted by game/tools/gen_characters.gd,
## or a recipe in bodies.gd. hp, speed, melee and the rest are compared with 1.0 (hp: 100).

const PROFILES := {
	"hero": {
		"name": "Hero", "role": "All-rounder", "style": "realistic", "color": "#5ab0ff",
		"body": "hero", "rig": "realistic.rig.json",
		"desc": "The first one. A sidearm, a grenade and a quick dash.",
		"gauge": 100.0, "hp": 100.0, "armor": 1.0, "speed": 1.0, "melee": 1.0, "kick": 16.0,
		"signature": "pistol", "start_weapons": ["fists", "pistol"], "start_weapon": "pistol",
		"abilities": ["frag_grenade", "dash", "", "", ""],
	},
}

const ORDER := ["hero"]
