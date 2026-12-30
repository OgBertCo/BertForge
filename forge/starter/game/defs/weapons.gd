extends RefCounted
## Weapons (docs/ENGINE.md §6.1). "type": hitscan | projectile | melee. Positions: hip_r and ads_r are
## where the grip is, seen from the camera; model_origin is the grip in the model's voxels.
## A new one: copy a row, change its key and numbers, add the key to ORDER, and give it a letter in
## level_chars.gd so that it can lie in a level.

const MAX_RESERVE := {"bullets": 200, "shells": 40}

const WEAPONS := {
	"fists": {"name": "Fists", "slot": 0, "type": "melee", "ammo": "", "block": true, "block_mult": 0.5,
		"hit_sound": "punch", "combo": [
			{"anim": "jab", "damage": 14.0, "reach": 2.2, "windup": 0.05, "active": 0.08, "recover": 0.16, "launch": 2.0},
			{"anim": "cross", "damage": 18.0, "reach": 2.2, "windup": 0.06, "active": 0.08, "recover": 0.2, "launch": 3.0},
			{"anim": "uppercut", "damage": 30.0, "reach": 2.0, "windup": 0.12, "active": 0.1, "recover": 0.35, "launch": 5.0, "lift": 7.0},
		]},
	"pistol": {"name": "Pistol", "pair_name": "Two Pistols", "slot": 1, "type": "hitscan",
		"ammo": "bullets", "mag": 12, "damage": 22.0, "rate": 0.16, "auto": false,
		"spread": 2.2, "ads_spread": 0.35, "reload": 1.45, "range": 90.0, "kick": 0.06,
		"sound": "pistol", "model": "pistol", "model_origin": Vector3(3, 6, 6),
		"hip_r": Vector3(0.19, -0.2, -0.42), "ads_r": Vector3(0.0, -0.085, -0.34),
		"reload_style": "mag", "tracer": "#ffd890"},
	"shotgun": {"name": "Shotgun", "pair_name": "Two Shotguns", "slot": 2, "type": "hitscan",
		"ammo": "shells", "mag": 6, "damage": 11.0, "pellets": 9, "rate": 0.85, "auto": false,
		"spread": 6.5, "ads_spread": 4.0, "reload": 0.45, "range": 40.0, "kick": 0.11, "push": 3.0,
		"sound": "shotgun", "model": "shotgun", "model_origin": Vector3(3, 6, 10),
		"hip_r": Vector3(0.2, -0.22, -0.42), "ads_r": Vector3(0.0, -0.105, -0.34),
		"reload_style": "shells", "long": true, "tracer": "#ffcf80"},
}

## What enemies carry. The damage is in the enemy's own row.
const ENEMY_WEAPONS := {
	"enemy_rifle": {"name": "Rifle", "type": "hitscan", "rate": 0.13, "range": 70.0, "sound": "rifle", "model": "rifle", "tracer": "#ff8a5a"},
	"enemy_claws": {"name": "Claws", "type": "melee"},
}

## The order the mouse wheel goes through them.
const ORDER := ["fists", "pistol", "shotgun"]

## In a battle royale guns are found as a B, an A or an S (docs/ENGINE.md §16.5). Other numbers for those, as shares:
##   "s": {"damage": 1.3, "reload": 0.6},
## A gun that is one of a kind is a row above:
##   "duchess": {"like": "pistol", "tier": "sss", "name": "Duchess", "desc": "Part of every hit comes back to you as shield.", "leech": 0.4, "no_pair": true},
const TIERS := {
}

## What a workbench makes of a gun for points, in a game of waves (docs/ENGINE.md §7.14): "mk2" and then "mk3". Other numbers, as shares, or a third one:
##   "mk4": {"sign": "IV", "price": 9000, "damage": 5.0, "mag": 2.2, "glow": "#c87bff"},
const MARKS := {
}
