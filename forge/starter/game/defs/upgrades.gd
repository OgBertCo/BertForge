extends RefCounted
## What experience buys between missions (docs/ENGINE.md §7.10). While UPGRADES is empty the game has no
## levels and no Upgrades button. Numbers are per rank: "add" is an amount, shares elsewhere (0.1 = a tenth).

## Experience for the first level up, and how much more each one after it takes. Points per level.
const LEVELS := {"first": 100, "more": 50, "max": 20, "points": 1, "respec": true}

## What earns it. "again" is the share a mission pays when it has been won before.
const XP := {"minion": 10, "miniboss": 40, "boss": 150, "objective": 40, "optional": 60, "mission": 100, "again": 0.5}

const UPGRADES := {
	#"vest": {"name": "Plated vest", "group": "Body", "ranks": 3, "cost": [1, 1, 2], "add": {"hp": 15}, "desc": "15 more health a rank."},
	#"boots": {"name": "Good boots", "group": "Body", "ranks": 3, "mult": {"speed": 0.04}, "desc": "4% quicker a rank."},
	#"silencer": {"name": "Silencer", "group": "Guns", "ranks": 2, "mult": {"noise": -0.4}, "desc": "Your guns are heard 40% less far a rank."},
	#"reload": {"name": "Quick hands", "group": "Guns", "ranks": 3, "weapons": {"*": {"reload": -0.1}}, "desc": "Reload 10% faster a rank."},
	#"dash": {"name": "Second dash", "group": "Abilities", "level": 3, "abilities": {"dash": {"cooldown": -0.3}}, "desc": "The dash is back sooner."},
}
