extends RefCounted
## This game's own settings and keys, on top of the engine's (forge/core/settings_table.gd and keys.gd,
## BERT-FORGE §13.4 and §13.5). The settings screen shows whatever is here; nothing else to build.

## More settings. Read one with Game.settings.<id>; Game.settings_changed fires when the player changes any.
##   "gore_level": {"page": "game", "name": "Gore", "kind": "slider", "default": 0.5, "min": 0.0, "max": 1.0,
##   	"step": 0.1, "show": "%", "hint": "Shown under the page."},
const SETTINGS := {
}

## Pages of your own for them: [["extra", "Extra"]].
const PAGES := []

## Other starting values for the engine's settings: {"fov": 90.0, "crouch_mode": "toggle"}.
const DEFAULTS := {
}

## Engine settings this game doesn't offer: ["bob", "crosshair"].
const HIDDEN := []

## Levels of difficulty of your own in place of the engine's (BERT-FORGE §13.10):
##   const DIFFICULTIES := {"calm": {"name": "Calm", "hint": "...", "values": {"foe_damage": 0.4, "foe_aim": 0.6}}, "normal": {...}}

## New actions, or other standard keys for the engine's. Read one with Input.is_action_just_pressed("grapple").
##   "grapple": {"name": "Grapple", "group": "move", "keys": [KEY_G, "joy:13"]},
##   "melee": {"keys": [KEY_X, "mouse:8", "joy:8"]},
const ACTIONS := {
}

## Engine actions this game doesn't use: ["pair", "swap_shoulder"].
const HIDDEN_ACTIONS := []
