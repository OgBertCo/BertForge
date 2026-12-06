extends RefCounted
## The game's manifest: where the engine (forge/) finds this game's data tables and scenes.
## A new game on BERT-FORGE replaces game/ and points this file at its own tables.

const TITLE := "BERT-FORGE Sandbox"
const SUBTITLE := "Test Facility 7  ·  engine template"

const DEFS := {
	"weapons": "res://game/defs/weapons.gd",
	"characters": "res://game/defs/characters.gd",
	"abilities": "res://game/defs/abilities.gd",
	"enemies": "res://game/defs/enemies.gd",
	"themes": "res://game/defs/themes.gd",
	"props": "res://game/defs/props.gd",
	"level_chars": "res://game/defs/level_chars.gd",
	"items": "res://game/defs/items.gd",
	"npcs": "res://game/defs/npcs.gd",
	"dialogue": "res://game/defs/dialogue.gd",
	"quests": "res://game/defs/quests.gd",
}

const VOX := {
	"characters": "res://game/assets/vox/characters",
	"enemies": "res://game/assets/vox/characters",
	"weapons": "res://game/assets/vox/weapons",
	"props": "res://game/assets/vox/props",
	"default_rig": "realistic.rig.json",
}

const PATHS := {
	"mission_scene": "res://game/scenes/mission.tscn",
	"hub_scene": "res://game/scenes/hub.tscn",
	"arena_scene": "res://game/scenes/arena.tscn",
	"editor_scene": "res://game/scenes/level_editor.tscn",
	"viewer_scene": "res://game/scenes/model_viewer.tscn",
	"hub_level": "res://game/levels/hub.txt",
	"default_mission": "res://game/levels/breach.txt",
	"range_level": "res://game/levels/range.txt",
	"arena_level": "res://game/levels/arena_foundry.txt",
}

## The first main-story quest started by "New game".
const START_QUEST := "main_01"
