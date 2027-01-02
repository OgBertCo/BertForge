extends RefCounted
## The game's manifest: where the engine (forge/) finds this game's data tables and scenes.
## A new game on BERT-FORGE replaces game/ and points this file at its own tables.

const TITLE := "BERT-FORGE Sandbox"
const SUBTITLE := "Test Facility 7  ·  engine template"

const DEFS := {
	"weapons": "res://game/defs/weapons.gd",
	"characters": "res://game/defs/characters.gd",
	"abilities": "res://game/defs/abilities.gd",
	"ability_icons": "res://game/defs/ability_icons.gd",
	"enemies": "res://game/defs/enemies.gd",
	"themes": "res://game/defs/themes.gd",
	"props": "res://game/defs/props.gd",
	"vehicles": "res://game/defs/vehicles.gd",
	"hulls": "res://game/defs/hulls.gd",
	"level_chars": "res://game/defs/level_chars.gd",
	"items": "res://game/defs/items.gd",
	"npcs": "res://game/defs/npcs.gd",
	"dialogue": "res://game/defs/dialogue.gd",
	"quests": "res://game/defs/quests.gd",
	"upgrades": "res://game/defs/upgrades.gd",
	"companions": "res://game/defs/companions.gd",
	"hints": "res://game/defs/hints.gd",
	"cutscenes": "res://game/defs/cutscenes.gd",
	"bodies": "res://game/defs/bodies.gd",
	"sculpts": "res://game/defs/sculpts.gd",
	"settings": "res://game/defs/settings.gd",
	"waves": "res://game/defs/waves.gd",
	"sounds": "res://game/defs/sounds.gd",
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
	"cutscene_scene": "res://game/scenes/cutscene.tscn",
	"hub_level": "res://game/levels/hub.txt",
	"default_mission": "res://game/levels/breach.txt",
	"range_level": "res://game/levels/range.txt",
	"arena_level": "res://game/levels/arena_foundry.txt",
}

## Camera for the whole game: "fp", "tp" or "toggle" (the player switches). "" lets the player choose in
## Settings. Character profiles and level sidecars can override it with "camera".
const CAMERA := ""

## Blood when people are hit. true: the player can switch it off in Settings. false: this game has none,
## and no switch for it either.
const BLOOD := true

## The language this game's texts are written in. For each other one it can be played in there's a file game/lang/<code>.po:
## "godot --headless --path . res://forge/tools/lang.tscn -- --new=de" makes one (docs/ENGINE.md §13.12). Without any, the
## player isn't asked.
const LANGUAGE := "en"

## A font for letters the standard one doesn't have, by language ("" for all): {"ja": "res://game/fonts/mine.ttf"}. Without
## one, the fonts of the player's computer are asked.
const FONTS := {}

## Other colours for what the engine shows (docs/ENGINE.md §13.13; Palette.STANDARD has the names), for everybody or for one
## kind of eyes: {"standard": {"goal": "#ff9d00"}, "red_green": {"goal": "#ffd000"}}. palette_test says which look too much alike.
const COLORS := {}

## Default movement for every character (each profile can override any key). Remove a key to
## keep the engine default. Speeds in m/s, gravity in m/s². Toggles switch parkour moves off
## for slower games: slide, wall_kick, mantle, kick (enemy and door kicks), hurdle, reflex. ledge: which edges the player
## catches in mid-air, "jumps" they nearly made, "all" or "none".
## climb and swim are speeds, breath is seconds under water (0: nobody needs any).
const MOVEMENT := {
	"walk": 8.0, "sprint": 10.5, "ads_speed": 4.8, "jump": 6.2, "gravity": 20.0,
	"climb": 3.6, "swim": 4.4, "breath": 18.0,
	"slide": true, "wall_kick": true, "mantle": true, "kick": true, "hurdle": true, "reflex": true, "ledge": "jumps",
	"grapple": "points", "grapple_reach": 20.0,
}

## Sneaking (docs/ENGINE.md §7.13). Levels made for it say "stealth": true; "everywhere": true makes every level one. Any
## number of Stealth.RULES can be another here ("takedown": false for none at all), and "lines" are the words guards say.
const STEALTH := {}

## Weather (docs/ENGINE.md §10.14): kinds of the game's own, or other numbers for the engine's (Weather.KINDS). A level or a theme
## says which it has: "weather": "rain". For example {"ash": {"name": "Ash", "falls": "snow", "amount": 0.4, "color": "#4a4a4a", "sees": 0.7}}
const WEATHER := {}

## Warmth, food and water (docs/ENGINE.md §7.15): only in levels that say "survival": true, or in all of them with
## "everywhere": true. Any number of Survival.RULES can be another here; "food": false leaves one of the three out.
## "offer": the player finds the setting for it in the main menu already.
const SURVIVAL := {"offer": true}

## Battle royale (docs/ENGINE.md §16.5). Any of RoyaleGame.RULES can be another here, and in a level's "royale". "loot" says which guns
## lie about and how common each is; left out, it's every gun that levels can have, all alike.
const ROYALE := {"loot": {"pistol": 10, "smg": 9, "shotgun": 8, "rifle": 7, "crossbow": 4, "plasma": 4, "rail": 2, "grenade_launcher": 2, "rocket": 1}}

## Missions with others, online (docs/ENGINE.md §16.4). "on": false keeps them for one player; any number of Coop.RULES can
## be another here: "most" players, "down" seconds on the floor before it's over, "foes" how much tougher for each player more.
const COOP := {}

## How many save slots the player has (1: none, there is just the one game). Another file you keep for each of them goes into
## SAVE_FILES, and SaveSlots.path("mine.json") says where it is.
const SAVE_SLOTS := 3
const SAVE_FILES := []

## The first main-story quest started by "New game".
const START_QUEST := "main_01"

## A cutscene played before the first hub visit when "New game" is chosen ("" = straight in).
const START_CUTSCENE := ""
