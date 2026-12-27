extends RefCounted
## What experience buys between missions (BERT-FORGE §7.10). Every number is per rank: "add" is an amount,
## "mult" and the ones for weapons and abilities are shares (0.1 = a tenth more, -0.1 = a tenth less).
## "cost" is points, one number or one per rank. "level" and "needs" (another upgrade) hold it back.

## Experience for the first level up, and how much more each one after it takes. Points per level.
const LEVELS := {"first": 100, "more": 60, "max": 20, "points": 1, "respec": true}

## What earns it. "again" is the share a mission pays when it has been won before.
const XP := {"minion": 8, "miniboss": 35, "boss": 120, "objective": 30, "optional": 50, "mission": 80, "again": 0.5}

const GROUPS := ["Body", "Guns", "Abilities", "One of a kind"]

const UPGRADES := {
	"vest": {"name": "Plated vest", "group": "Body", "ranks": 3, "cost": [1, 1, 2], "add": {"hp": 15},
		"desc": "15 more health a rank."},
	"boots": {"name": "Broken-in boots", "group": "Body", "ranks": 3, "mult": {"speed": 0.04},
		"desc": "4% quicker on your feet a rank."},
	"fists": {"name": "Heavy hands", "group": "Body", "ranks": 3, "mult": {"melee": 0.12, "kick": 0.2},
		"desc": "Melee hits 12% harder a rank, kicks 20%."},
	"soles": {"name": "Soft soles", "group": "Body", "ranks": 2, "mult": {"steps": -0.3},
		"desc": "Your steps carry 30% less far a rank, where anybody is listening."},

	"reload": {"name": "Quick hands", "group": "Guns", "ranks": 3, "weapons": {"*": {"reload": -0.1}},
		"desc": "Every gun reloads 10% faster a rank."},
	"magazine": {"name": "Long magazines", "group": "Guns", "ranks": 2, "weapons": {"hitscan": {"mag": 0.2}, "projectile": {"mag": 0.2}},
		"desc": "A fifth more in every magazine, twice."},
	"rounds": {"name": "Hot loads", "group": "Guns", "ranks": 3, "cost": [1, 2, 2], "level": 3, "weapons": {"bullets": {"damage": 0.08}, "shells": {"damage": 0.08}},
		"desc": "Bullets and shells do 8% more a rank."},
	"silencer": {"name": "Silencer", "group": "Guns", "ranks": 2, "cost": [1, 2], "level": 2, "mult": {"noise": -0.4},
		"desc": "Your guns are heard 40% less far a rank."},
	"satchel": {"name": "Deep pockets", "group": "Guns", "ranks": 2, "add": {"start_ammo": 0.2},
		"desc": "Start with half as much ammunition again, twice."},

	"focus": {"name": "Clear head", "group": "Abilities", "ranks": 3, "add": {"gauge": 20},
		"desc": "The gauge behind Reflex Time and abilities holds 20 more a rank."},
	"haste": {"name": "Practice", "group": "Abilities", "ranks": 3, "abilities": {"*": {"cooldown": -0.1}},
		"desc": "Abilities are back 10% sooner a rank."},

	"roll": {"name": "Dodge roll", "group": "One of a kind", "cost": 2, "level": 3, "who": ["nova", "pip", "juniper", "ida"], "set": {"dodge_roll": true},
		"desc": "Tap a direction twice to roll out of the way."},
	"hook": {"name": "Barbed hook", "group": "One of a kind", "cost": 2, "level": 2, "set": {"grapple": "all"},
		"desc": "Your grapple hook bites into anything: walls, ceilings, and whoever is standing there. It has a key of its own."},
	"scavenger": {"name": "Waste not", "group": "One of a kind", "cost": 2, "level": 4, "perk": "scavenger",
		"desc": "Everyone you put down leaves you a few rounds for the gun in your hand."},
	"second_wind": {"name": "Second wind", "group": "One of a kind", "cost": 3, "level": 6, "needs": "vest", "perk": "second_wind",
		"desc": "The hit that would have killed you leaves you standing with a third of your health. Once a mission."},
}
