extends RefCounted
## Enemy kinds (BERT-FORGE §7.1). One faction (facility security synthetics) built from the six
## reference roles plus a boss and a turret. "group" sorts them in the editor palette.

const KINDS := {
	"trooper": {"name": "Security Trooper", "group": "Security", "model": "trooper", "rig": "realistic.rig.json",
		"hp": 40.0, "speed": 4.4, "weapon": "enemy_rifle", "damage": 7.0, "cooldown": 1.0, "burst": 3,
		"accuracy": 0.5, "range": 26.0, "material": "synthetic", "patrol": true,
		"loot": [{"item": "servo", "chance": 0.4, "quest": "side_parts"}]},
	"gunner": {"name": "Skirmisher", "group": "Security", "model": "trooper", "rig": "realistic.rig.json", "tint": "#ffb070",
		"hp": 28.0, "speed": 6.8, "weapon": "enemy_smg", "damage": 4.5, "cooldown": 0.9, "burst": 5,
		"accuracy": 0.42, "range": 18.0, "material": "synthetic"},
	"marksman": {"name": "Marksman", "group": "Security", "model": "trooper", "rig": "realistic.rig.json", "tint": "#a0b0ff",
		"hp": 32.0, "speed": 3.6, "weapon": "enemy_marksman", "damage": 17.0, "cooldown": 2.2, "burst": 1,
		"accuracy": 0.85, "range": 46.0, "marksman": true, "telegraph": 0.8, "reaction": 0.55, "material": "synthetic"},
	"brute": {"name": "Brute", "group": "Heavy", "rank": "miniboss", "model": "brute", "rig": "realistic.rig.json", "scale": 1.2, "height": 2.15, "radius": 0.5,
		"hp": 110.0, "speed": 3.2, "weapon": "enemy_shotgun", "damage": 15.0, "cooldown": 1.2, "burst": 1,
		"accuracy": 0.8, "range": 12.0, "armor": 0.8, "dazable": true, "material": "synthetic",
		"loot": [{"item": "servo", "chance": 0.8, "quest": "side_parts"}]},
	"skitter": {"name": "Skitter", "group": "Heavy", "model": "skitter", "rig": "chibi.rig.json", "height": 1.3, "radius": 0.35,
		"hp": 35.0, "speed": 6.8, "weapon": "enemy_claws", "melee": true, "damage": 14.0, "cooldown": 0.8,
		"burst": 1, "accuracy": 1.0, "range": 2.0, "windup": 0.3, "material": "synthetic"},
	"warden": {"name": "The Warden", "group": "Bosses", "model": "brute", "rig": "realistic.rig.json", "tint": "#c080ff",
		"scale": 1.45, "height": 2.6, "radius": 0.6, "boss": true, "hp": 520.0, "speed": 3.4,
		"weapon": "enemy_plasma", "damage": 9.0, "cooldown": 1.4, "burst": 6, "accuracy": 0.55,
		"range": 30.0, "armor": 0.75, "dazable": true, "material": "synthetic", "drop_chance": 0.0},
	# the repo crew (Chibi no Americano bodies): people, not machines
	"repo_man": {"name": "Repo Man", "group": "Repo crew", "model": "repo",
		"hp": 36.0, "speed": 4.6, "weapon": "enemy_smg", "damage": 5.0, "cooldown": 1.1, "burst": 4,
		"accuracy": 0.42, "range": 22.0, "material": "organic", "patrol": true},
	"repo_shot": {"name": "Repo Man (scattergun)", "group": "Repo crew", "model": "repo",
		"hp": 44.0, "speed": 5.2, "weapon": "enemy_shotgun", "damage": 10.0, "cooldown": 1.4, "burst": 1,
		"accuracy": 0.6, "range": 10.0, "material": "organic"},
	"bruiser": {"name": "Repo Bruiser", "group": "Repo crew", "rank": "miniboss", "model": "bruiser", "height": 2.0, "radius": 0.5,
		"hp": 240.0, "speed": 4.4, "weapon": "enemy_claws", "melee": true, "damage": 22.0, "cooldown": 1.1,
		"burst": 1, "accuracy": 1.0, "range": 2.3, "windup": 0.45, "armor": 0.8, "dazable": true, "material": "organic", "drop_chance": 0.0},
	"sentry": {"name": "Sentry Turret", "group": "Machines", "model": "turret", "turret": true, "height": 1.3,
		"hp": 120.0, "speed": 0.0, "weapon": "turret_gun", "damage": 5.0, "cooldown": 1.6, "burst": 8,
		"accuracy": 0.45, "range": 32.0, "traverse": 0.85, "material": "machine", "armored": true, "drop_chance": 0.0},
	"mortar": {"name": "Mortar Unit", "group": "Machines", "model": "brute", "rig": "realistic.rig.json", "tint": "#80ff90",
		"hp": 70.0, "speed": 2.6, "weapon": "enemy_mortar", "damage": 0.0, "cooldown": 2.8, "burst": 1,
		"accuracy": 0.6, "range": 40.0, "material": "synthetic", "drop_chance": 0.0},
}

const GROUPS := ["Security", "Repo crew", "Heavy", "Machines", "Bosses"]
