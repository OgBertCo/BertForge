extends RefCounted
## Enemies (docs/ENGINE.md §7.1). Each needs a letter in level_chars.gd to be placed in a level.
## "material": organic (bleeds), synthetic or machine (sparks). "tint" recolours a model you already have.

const KINDS := {
	"guard": {"name": "Guard", "group": "Guards", "model": "guard", "rig": "realistic.rig.json",
		"hp": 40.0, "speed": 4.4, "weapon": "enemy_rifle", "damage": 7.0, "cooldown": 1.0, "burst": 3,
		"accuracy": 0.5, "range": 26.0, "material": "synthetic", "patrol": true},
	"runner": {"name": "Runner", "group": "Guards", "model": "guard", "rig": "realistic.rig.json", "tint": "#ffb070",
		"hp": 30.0, "speed": 6.6, "weapon": "enemy_claws", "melee": true, "damage": 12.0, "cooldown": 0.8,
		"burst": 1, "accuracy": 1.0, "range": 2.0, "windup": 0.3, "material": "synthetic"},
}

const GROUPS := ["Guards"]
