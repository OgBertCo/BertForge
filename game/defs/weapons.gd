extends RefCounted
## Weapon rows (BERT-FORGE §6.1). "type": hitscan | projectile | melee.
## Positions: hip_r / ads_r are the grip point in camera space; model_origin is the grip in voxels
## (0.012 m each). "sight" is the height, in voxels, the eye looks along when aiming; leave it out and
## the gun drops until its top is just under the crosshair.

const MAX_RESERVE := {"bullets": 300, "shells": 48, "rockets": 12, "cells": 200}

## What is heard while reloading, and when: a share of the time it takes, and a sound.
const MAG := [[0.15, "reload_out"], [0.62, "reload_in"], [0.88, "bolt"]]
const CELL := [[0.12, "cell_out"], [0.7, "cell_in"]]
const DRUM := [[0.12, "reload_out"], [0.4, "shell_in"], [0.55, "shell_in"], [0.7, "shell_in"], [0.9, "reload_in"]]

const FIST_COMBO := [
	{"anim": "jab", "damage": 14.0, "reach": 2.2, "windup": 0.05, "active": 0.08, "recover": 0.16, "launch": 2.0},
	{"anim": "cross", "damage": 18.0, "reach": 2.2, "windup": 0.06, "active": 0.08, "recover": 0.2, "launch": 3.0},
	{"anim": "hook", "damage": 20.0, "reach": 2.0, "windup": 0.09, "active": 0.1, "recover": 0.24, "launch": 4.0},
	{"anim": "uppercut", "damage": 30.0, "reach": 2.0, "windup": 0.12, "active": 0.1, "recover": 0.35, "launch": 5.0, "lift": 7.0},
]

## Wide, from nowhere and hard to read. Bert boxes like this (the "fists" of his row in characters.gd).
const DRUNKEN_COMBO := [
	{"anim": "flail", "damage": 17.0, "reach": 2.3, "radius": 0.7, "windup": 0.09, "active": 0.1, "recover": 0.16, "launch": 3.0},
	{"anim": "flail_l", "damage": 18.0, "reach": 2.3, "radius": 0.7, "windup": 0.08, "active": 0.1, "recover": 0.18, "launch": 3.0},
	{"anim": "palms", "damage": 24.0, "reach": 2.2, "windup": 0.1, "active": 0.1, "recover": 0.24, "launch": 7.0, "stun": 0.25},
	{"anim": "headbutt", "damage": 34.0, "reach": 2.0, "windup": 0.16, "active": 0.1, "recover": 0.38, "launch": 4.0, "lift": 3.0, "stun": 0.8},
]

## Short, straight and quick, and a big one at the end (Orbit).
const BUN_FU_COMBO := [
	{"anim": "jab", "damage": 10.0, "reach": 2.2, "windup": 0.03, "active": 0.06, "recover": 0.08, "launch": 1.0},
	{"anim": "cross", "damage": 10.0, "reach": 2.2, "windup": 0.03, "active": 0.06, "recover": 0.08, "launch": 1.0},
	{"anim": "jab", "damage": 11.0, "reach": 2.2, "windup": 0.03, "active": 0.06, "recover": 0.08, "launch": 1.0},
	{"anim": "cross", "damage": 12.0, "reach": 2.2, "windup": 0.03, "active": 0.06, "recover": 0.10, "launch": 1.5},
	{"anim": "palms", "damage": 30.0, "reach": 2.4, "windup": 0.12, "active": 0.1, "recover": 0.30, "launch": 9.0, "lift": 3.0, "stun": 0.4},
]

const WEAPONS := {
	"fists": {"name": "Fists", "slot": 0, "type": "melee", "ammo": "", "combo": FIST_COMBO,
		"block": true, "block_mult": 0.5, "hit_sound": "punch", "organic": 1.0, "synthetic": 0.8},
	"bun_fu": {"name": "Bun-Fu", "slot": 0, "type": "melee", "ammo": "", "combo": BUN_FU_COMBO,
		"block": true, "block_mult": 0.5, "hit_sound": "punch", "organic": 1.0, "synthetic": 0.8},
	"drunken_fist": {"name": "Drunken Fist", "slot": 0, "type": "melee", "ammo": "", "combo": DRUNKEN_COMBO, "cleave": 2,
		"block": true, "block_mult": 0.45, "hit_sound": "punch", "organic": 1.0, "synthetic": 0.8},

	# --- hitscan
	"pistol": {"name": "Sidearm", "pair_name": "Twin Sidearms", "slot": 1, "type": "hitscan",
		"ammo": "bullets", "mag": 12, "damage": 22.0, "pellets": 1, "rate": 0.16, "auto": false,
		"spread": 2.2, "ads_spread": 0.35, "reload": 1.45, "range": 90.0, "kick": 0.06, "reload_cues": MAG,
		"sound": "pistol", "model": "pistol", "model_origin": Vector3(3, 6, 6),
		"hip_r": Vector3(0.19, -0.2, -0.42), "ads_r": Vector3(0.0, -0.085, -0.34),
		"reload_style": "mag", "tracer": "#ffd890"},
	"smg": {"name": "Stinger SMG", "slot": 2, "type": "hitscan", "ammo": "bullets", "mag": 32,
		"damage": 14.0, "rate": 0.075, "auto": true, "spread": 3.4, "ads_spread": 1.1, "reload": 1.6,
		"range": 70.0, "kick": 0.035, "bloom": 0.45, "sound": "smg", "reload_cues": MAG, "model": "smg",
		"model_origin": Vector3(3, 6, 9), "hip_r": Vector3(0.2, -0.21, -0.44),
		"ads_r": Vector3(0.0, -0.1, -0.36), "reload_style": "mag", "tracer": "#ffe0a0"},
	"shotgun": {"name": "Breaker", "pair_name": "Twin Breakers", "slot": 3, "type": "hitscan",
		"ammo": "shells", "mag": 6, "damage": 11.0, "pellets": 9, "rate": 0.85, "auto": false,
		"spread": 6.5, "ads_spread": 4.0, "reload": 0.45, "range": 40.0, "kick": 0.11, "push": 3.0,
		"sound": "shotgun", "model": "shotgun", "model_origin": Vector3(3, 6, 10),
		"hip_r": Vector3(0.2, -0.22, -0.42), "ads_r": Vector3(0.0, -0.105, -0.34),
		"reload_style": "shells", "long": true, "tracer": "#ffcf80"},
	"rifle": {"name": "Lancer Rifle", "slot": 4, "type": "hitscan", "ammo": "bullets", "mag": 30,
		"damage": 19.0, "rate": 0.1, "auto": true, "spread": 2.6, "ads_spread": 0.3, "reload": 2.0,
		"range": 110.0, "kick": 0.045, "bloom": 0.5, "sound": "rifle", "reload_cues": MAG, "model": "rifle",
		"model_origin": Vector3(3, 6, 12), "sight": 18.5, "hip_r": Vector3(0.2, -0.22, -0.44),
		"ads_r": Vector3(0.0, -0.11, -0.34), "ads_fov": 50.0, "reload_style": "mag", "long": true,
		"spiral": true, "no_pair": true, "tracer": "#fff0b0"},
	"rail": {"name": "Rail Lance", "slot": 5, "type": "hitscan", "kind": "energy", "ammo": "cells",
		"mag": 5, "damage": 75.0, "rate": 1.1, "auto": false, "spread": 1.5, "ads_spread": 0.05,
		"reload": 2.6, "range": 160.0, "kick": 0.14, "pierce": 3, "beam": true, "beam_width": 0.07,
		"sound": "rail", "reload_cues": CELL, "model": "rail", "model_origin": Vector3(3, 6, 12), "sight": 18.5,
		"hip_r": Vector3(0.21, -0.22, -0.44), "ads_r": Vector3(0.0, -0.11, -0.32), "ads_fov": 40.0,
		"reload_style": "mag", "long": true, "no_pair": true, "tracer": "#7af0ff", "flash": "#7af0ff"},

	# --- projectiles
	"plasma": {"name": "Plasma Caster", "slot": 6, "type": "projectile", "ammo": "cells", "mag": 40,
		"damage": 16.0, "rate": 0.11, "auto": true, "spread": 1.6, "ads_spread": 0.6, "reload": 1.8,
		"range": 120.0, "kick": 0.03, "sound": "plasma", "reload_cues": CELL, "model": "plasma",
		"model_origin": Vector3(3, 6, 9), "hip_r": Vector3(0.2, -0.21, -0.44),
		"ads_r": Vector3(0.0, -0.1, -0.36), "reload_style": "mag", "flash": "#a070ff",
		"projectile": {"speed": 55.0, "color": "#b080ff", "size": 0.12, "life": 3.0, "kind": "energy"}},
	"crossbow": {"name": "Bolt Thrower", "slot": 7, "type": "projectile", "ammo": "bullets", "mag": 4,
		"damage": 85.0, "rate": 0.7, "auto": false, "spread": 1.2, "ads_spread": 0.05, "reload": 1.9,
		"range": 140.0, "kick": 0.08, "sound": "crossbow", "reload_cues": [[0.2, "bolt"], [0.5, "shell_in"], [0.85, "bolt"]], "model": "crossbow",
		"model_origin": Vector3(8, 5, 10), "hip_r": Vector3(0.2, -0.2, -0.42),
		"ads_r": Vector3(0.0, -0.085, -0.34), "ads_fov": 45.0, "reload_style": "mag", "no_pair": true,
		"projectile": {"speed": 75.0, "gravity": 3.0, "color": "#e8e0c8", "size": 0.05, "pierce": 1, "kind": "bullet"}},
	"grenade_launcher": {"name": "Thumper", "slot": 8, "type": "projectile", "ammo": "rockets", "mag": 4,
		"damage": 0.0, "rate": 0.65, "auto": false, "spread": 1.0, "ads_spread": 0.4, "reload": 2.2,
		"range": 80.0, "kick": 0.12, "sound": "grenade_launch", "reload_cues": DRUM, "model": "grenade_launcher",
		"model_origin": Vector3(4, 6, 9), "hip_r": Vector3(0.21, -0.22, -0.44),
		"ads_r": Vector3(0.0, -0.12, -0.36), "reload_style": "mag", "no_pair": true,
		"projectile": {"speed": 26.0, "gravity": 14.0, "radius": 5.0, "blast": 110.0, "bounces": 2,
			"fuse": 1.8, "color": "#80ff60", "size": 0.14, "kind": "blast"}},
	"rocket": {"name": "Hammerhead", "slot": 9, "type": "projectile", "ammo": "rockets", "mag": 3,
		"damage": 40.0, "rate": 0.9, "auto": false, "spread": 0.6, "ads_spread": 0.2, "reload": 2.3,
		"range": 200.0, "kick": 0.16, "sound": "rocket_fire", "reload_cues": [[0.12, "reload_out"], [0.6, "pump"], [0.88, "reload_in"]], "model": "rocket",
		"model_origin": Vector3(5, 6, 14), "hip_r": Vector3(0.24, -0.22, -0.4),
		"ads_r": Vector3(0.06, -0.14, -0.34), "reload_style": "mag", "no_pair": true, "noise": 60.0,
		"projectile": {"speed": 34.0, "radius": 6.5, "blast": 150.0, "color": "#ffa040", "size": 0.18,
			"life": 6.0, "kind": "blast", "shootable": true}},

	# --- melee (signatures)
	"blade": {"name": "Monoblade", "slot": 0, "type": "melee", "ammo": "", "model": "blade",
		"model_origin": Vector3(2, 3, 5), "block": true, "block_mult": 0.25, "organic": 2.0,
		"synthetic": 0.6, "hit_sound": "blade_hit", "cleave": 2,
		"combo": [
			{"anim": "slash_r", "damage": 30.0, "reach": 2.6, "windup": 0.06, "active": 0.1, "recover": 0.18, "launch": 2.0},
			{"anim": "backhand", "damage": 30.0, "reach": 2.6, "windup": 0.06, "active": 0.1, "recover": 0.2, "launch": 2.0},
			{"anim": "thrust", "damage": 54.0, "reach": 2.9, "windup": 0.1, "active": 0.1, "recover": 0.32, "launch": 5.0, "stun": 0.4},
		],
		"charge": {"time": 0.7, "mult": 2.6}},
	"hammer": {"name": "Pile Driver", "slot": 0, "type": "melee", "ammo": "", "model": "hammer",
		"model_origin": Vector3(4, 3, 4), "block": true, "block_mult": 0.4, "organic": 1.6,
		"synthetic": 1.2, "heavy": true, "hit_sound": "slam", "cleave": 3,
		"mark": {"mult": 1.5, "time": 12.0},
		"combo": [
			{"anim": "slash_r", "damage": 44.0, "reach": 2.9, "windup": 0.08, "active": 0.12, "recover": 0.22, "launch": 7.0, "lift": 2.0},
			{"anim": "backhand", "damage": 44.0, "reach": 2.9, "windup": 0.08, "active": 0.12, "recover": 0.22, "launch": 7.0, "lift": 2.0},
			{"anim": "overhead", "damage": 95.0, "reach": 3.0, "windup": 0.14, "active": 0.12, "recover": 0.34, "launch": 10.0, "lift": 6.0, "stun": 0.8},
		],
		"charge": {"time": 0.9, "mult": 2.5}},
	# --- one of a kind: only battle royales have them, a couple in each (docs/ENGINE.md §16.5). "like" takes everything else from another row
	"magpie": {"like": "smg", "tier": "sss", "name": "Magpie", "desc": "Part of every hit comes back to you as shield.", "model": "magpie", "sound": "smg*1.25",
		"damage": 15.0, "mag": 40, "rate": 0.07, "reload": 1.4, "leech": 0.4, "no_pair": true, "tracer": "#ff8ad0", "flash": "#ff8ad0"},
	"mule_kick": {"like": "shotgun", "tier": "sss", "name": "Mule Kick", "desc": "Throws over whoever it hits, and you too: shoot at the ground and fly.", "model": "mule_kick", "sound": "shotgun*0.8",
		"mag": 4, "pellets": 12, "damage": 12.0, "rate": 0.5, "kick": 0.2, "push": 15.0, "shove": 15.0, "no_pair": true},
	"undertow": {"like": "grenade_launcher", "tier": "sss", "name": "Undertow", "desc": "Drags everybody near to where it lands. Then it bursts.", "model": "undertow", "sound": "grenade_launch*0.72",
		"mag": 3, "projectile": {"pull": 9.0, "bounces": 0, "fuse": 0.0, "blast": 120.0, "color": "#a070ff", "size": 0.2}, "flash": "#a070ff"},
	"stormcaller": {"like": "arc_staff", "tier": "sss", "name": "Stormcaller", "desc": "Lightning that jumps on, from whoever you hit to whoever is near.", "model": "stormcaller",
		"type": "hitscan", "kind": "energy", "beam": true, "beam_width": 0.09, "auto": true, "mag": 14, "damage": 34.0, "rate": 0.38, "sound": "arc_shot*0.85",
		"chain": {"most": 3, "reach": 13.0, "share": 0.6}, "tracer": "#ffe66a", "flash": "#ffe66a"},
	"long_look": {"like": "rail", "tier": "sss", "name": "Long Look", "desc": "Sees and shoots through walls. Aim to know who's behind them.", "model": "long_look", "sound": "rail*1.2",
		"mag": 4, "damage": 80.0, "through": 0.6, "sees": 80.0, "tracer": "#7dffb0", "flash": "#7dffb0"},

	"arc_staff": {"name": "Arc Staff", "slot": 5, "type": "projectile", "ammo": "cells", "mag": 18,
		"damage": 24.0, "rate": 0.32, "auto": true, "spread": 1.0, "ads_spread": 0.2, "reload": 1.6,
		"range": 120.0, "kick": 0.04, "sound": "arc_shot*1.1", "reload_cues": CELL, "model": "arc_staff",
		"model_origin": Vector3(3, 4, 16), "hip_r": Vector3(0.22, -0.24, -0.38),
		"ads_r": Vector3(0.08, -0.17, -0.34), "reload_style": "mag", "no_pair": true, "flash": "#60e0ff",
		"projectile": {"speed": 42.0, "homing": 2.0, "color": "#60e0ff", "size": 0.16, "life": 3.0, "kind": "energy", "stun": 0.25}},
}

## Enemy-only guns (same schema; enemies use damage from their own row).
const ENEMY_WEAPONS := {
	"enemy_pistol": {"name": "Pistol", "type": "hitscan", "rate": 0.25, "range": 50.0, "sound": "pistol*0.88", "model": "pistol", "tracer": "#ff9a6a"},
	"enemy_smg": {"name": "SMG", "type": "hitscan", "rate": 0.09, "range": 40.0, "sound": "smg*0.85", "model": "smg", "tracer": "#ff9a6a"},
	"enemy_rifle": {"name": "Rifle", "type": "hitscan", "rate": 0.13, "range": 70.0, "sound": "rifle*0.86", "model": "rifle", "tracer": "#ff8a5a"},
	"enemy_shotgun": {"name": "Shotgun", "type": "hitscan", "rate": 0.9, "range": 25.0, "pellets": 6, "sound": "shotgun*0.9", "model": "shotgun", "tracer": "#ffb07a"},
	"enemy_marksman": {"name": "Marksman rifle", "type": "hitscan", "rate": 1.0, "range": 90.0, "sound": "rail*0.8", "model": "rail", "tracer": "#ff4040"},
	"enemy_plasma": {"name": "Plasma", "type": "projectile", "rate": 0.25, "range": 80.0, "sound": "plasma*0.75", "model": "plasma",
		"projectile": {"speed": 26.0, "color": "#ff50a0", "size": 0.18, "life": 4.0, "kind": "energy"}},
	"enemy_mortar": {"name": "Mortar", "type": "projectile", "rate": 1.5, "range": 60.0, "sound": "grenade_launch*0.8", "model": "grenade_launcher",
		"projectile": {"speed": 20.0, "gravity": 12.0, "radius": 4.0, "blast": 45.0, "bounces": 0, "color": "#ff7030", "size": 0.2, "kind": "blast", "lob": true}},
	"turret_gun": {"name": "Turret gun", "type": "hitscan", "rate": 0.12, "range": 60.0, "sound": "turret", "tracer": "#ffd060"},
	"enemy_claws": {"name": "Claws", "type": "melee"},
	"enemy_cleaver": {"name": "Cleaver", "type": "melee", "model": "cleaver"},
	# a bottle of something for stubborn stains, thrown in a high arc
	"enemy_bleach": {"name": "Bleach", "type": "projectile", "rate": 1.2, "range": 40.0, "sound": "swing", "model": "bleach",
		"projectile": {"speed": 15.0, "gravity": 13.0, "radius": 2.8, "blast": 26.0, "bounces": 0, "color": "#c9ff6a", "size": 0.17, "kind": "blast", "lob": true}},
}

## Wheel order (mouse wheel cycles in this order).
const ORDER := ["fists", "blade", "hammer", "pistol", "smg", "shotgun", "rifle", "rail", "arc_staff", "plasma", "crossbow", "grenade_launcher", "rocket"]
