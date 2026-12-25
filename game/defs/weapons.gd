extends RefCounted
## Weapon rows (BERT-FORGE §6.1). "type": hitscan | projectile | melee.
## Positions: hip_r / ads_r are the grip point in camera space; model_origin is the grip in voxels
## (0.012 m each). "sight" is the height, in voxels, the eye looks along when aiming; leave it out and
## the gun drops until its top is just under the crosshair.

const MAX_RESERVE := {"bullets": 300, "shells": 48, "rockets": 12, "cells": 200}

const FIST_COMBO := [
	{"anim": "jab", "damage": 14.0, "reach": 2.2, "windup": 0.05, "active": 0.08, "recover": 0.16, "launch": 2.0},
	{"anim": "cross", "damage": 18.0, "reach": 2.2, "windup": 0.06, "active": 0.08, "recover": 0.2, "launch": 3.0},
	{"anim": "hook", "damage": 20.0, "reach": 2.0, "windup": 0.09, "active": 0.1, "recover": 0.24, "launch": 4.0},
	{"anim": "uppercut", "damage": 30.0, "reach": 2.0, "windup": 0.12, "active": 0.1, "recover": 0.35, "launch": 5.0, "lift": 7.0},
]

const WEAPONS := {
	"fists": {"name": "Fists", "slot": 0, "type": "melee", "ammo": "", "combo": FIST_COMBO,
		"block": true, "block_mult": 0.5, "hit_sound": "punch", "organic": 1.0, "synthetic": 0.8},

	# --- hitscan
	"pistol": {"name": "Sidearm", "pair_name": "Twin Sidearms", "slot": 1, "type": "hitscan",
		"ammo": "bullets", "mag": 12, "damage": 22.0, "pellets": 1, "rate": 0.16, "auto": false,
		"spread": 2.2, "ads_spread": 0.35, "reload": 1.45, "range": 90.0, "kick": 0.06,
		"sound": "pistol", "model": "pistol", "model_origin": Vector3(3, 6, 6),
		"hip_r": Vector3(0.19, -0.2, -0.42), "ads_r": Vector3(0.0, -0.085, -0.34),
		"reload_style": "mag", "tracer": "#ffd890"},
	"smg": {"name": "Stinger SMG", "slot": 2, "type": "hitscan", "ammo": "bullets", "mag": 32,
		"damage": 14.0, "rate": 0.075, "auto": true, "spread": 3.4, "ads_spread": 1.1, "reload": 1.6,
		"range": 70.0, "kick": 0.035, "bloom": 0.45, "sound": "smg", "model": "smg",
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
		"range": 110.0, "kick": 0.045, "bloom": 0.5, "sound": "rifle", "model": "rifle",
		"model_origin": Vector3(3, 6, 12), "sight": 18.5, "hip_r": Vector3(0.2, -0.22, -0.44),
		"ads_r": Vector3(0.0, -0.11, -0.34), "ads_fov": 50.0, "reload_style": "mag", "long": true,
		"spiral": true, "no_pair": true, "tracer": "#fff0b0"},
	"rail": {"name": "Rail Lance", "slot": 5, "type": "hitscan", "kind": "energy", "ammo": "cells",
		"mag": 5, "damage": 75.0, "rate": 1.1, "auto": false, "spread": 1.5, "ads_spread": 0.05,
		"reload": 2.6, "range": 160.0, "kick": 0.14, "pierce": 3, "beam": true, "beam_width": 0.07,
		"sound": "rail", "model": "rail", "model_origin": Vector3(3, 6, 12), "sight": 18.5,
		"hip_r": Vector3(0.21, -0.22, -0.44), "ads_r": Vector3(0.0, -0.11, -0.32), "ads_fov": 40.0,
		"reload_style": "mag", "long": true, "no_pair": true, "tracer": "#7af0ff", "flash": "#7af0ff"},

	# --- projectiles
	"plasma": {"name": "Plasma Caster", "slot": 6, "type": "projectile", "ammo": "cells", "mag": 40,
		"damage": 16.0, "rate": 0.11, "auto": true, "spread": 1.6, "ads_spread": 0.6, "reload": 1.8,
		"range": 120.0, "kick": 0.03, "sound": "plasma", "model": "plasma",
		"model_origin": Vector3(3, 6, 9), "hip_r": Vector3(0.2, -0.21, -0.44),
		"ads_r": Vector3(0.0, -0.1, -0.36), "reload_style": "mag", "flash": "#a070ff",
		"projectile": {"speed": 55.0, "color": "#b080ff", "size": 0.12, "life": 3.0, "kind": "energy"}},
	"crossbow": {"name": "Bolt Thrower", "slot": 7, "type": "projectile", "ammo": "bullets", "mag": 4,
		"damage": 85.0, "rate": 0.7, "auto": false, "spread": 1.2, "ads_spread": 0.05, "reload": 1.9,
		"range": 140.0, "kick": 0.08, "sound": "crossbow", "model": "crossbow",
		"model_origin": Vector3(8, 5, 10), "hip_r": Vector3(0.2, -0.2, -0.42),
		"ads_r": Vector3(0.0, -0.085, -0.34), "ads_fov": 45.0, "reload_style": "mag", "no_pair": true,
		"projectile": {"speed": 75.0, "gravity": 3.0, "color": "#e8e0c8", "size": 0.05, "pierce": 1, "kind": "bullet"}},
	"grenade_launcher": {"name": "Thumper", "slot": 8, "type": "projectile", "ammo": "rockets", "mag": 4,
		"damage": 0.0, "rate": 0.65, "auto": false, "spread": 1.0, "ads_spread": 0.4, "reload": 2.2,
		"range": 80.0, "kick": 0.12, "sound": "grenade_launch", "model": "grenade_launcher",
		"model_origin": Vector3(4, 6, 9), "hip_r": Vector3(0.21, -0.22, -0.44),
		"ads_r": Vector3(0.0, -0.12, -0.36), "reload_style": "mag", "no_pair": true,
		"projectile": {"speed": 26.0, "gravity": 14.0, "radius": 5.0, "blast": 110.0, "bounces": 2,
			"fuse": 1.8, "color": "#80ff60", "size": 0.14, "kind": "blast"}},
	"rocket": {"name": "Hammerhead", "slot": 9, "type": "projectile", "ammo": "rockets", "mag": 3,
		"damage": 40.0, "rate": 0.9, "auto": false, "spread": 0.6, "ads_spread": 0.2, "reload": 2.3,
		"range": 200.0, "kick": 0.16, "sound": "rocket_fire", "model": "rocket",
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
	"arc_staff": {"name": "Arc Staff", "slot": 5, "type": "projectile", "ammo": "cells", "mag": 18,
		"damage": 24.0, "rate": 0.32, "auto": true, "spread": 1.0, "ads_spread": 0.2, "reload": 1.6,
		"range": 120.0, "kick": 0.04, "sound": "plasma", "model": "arc_staff",
		"model_origin": Vector3(3, 4, 16), "hip_r": Vector3(0.22, -0.24, -0.38),
		"ads_r": Vector3(0.08, -0.17, -0.34), "reload_style": "mag", "no_pair": true, "flash": "#60e0ff",
		"projectile": {"speed": 42.0, "homing": 2.0, "color": "#60e0ff", "size": 0.16, "life": 3.0, "kind": "energy", "stun": 0.25}},
}

## Enemy-only guns (same schema; enemies use damage from their own row).
const ENEMY_WEAPONS := {
	"enemy_pistol": {"name": "Pistol", "type": "hitscan", "rate": 0.25, "range": 50.0, "sound": "pistol", "model": "pistol", "tracer": "#ff9a6a"},
	"enemy_smg": {"name": "SMG", "type": "hitscan", "rate": 0.09, "range": 40.0, "sound": "smg", "model": "smg", "tracer": "#ff9a6a"},
	"enemy_rifle": {"name": "Rifle", "type": "hitscan", "rate": 0.13, "range": 70.0, "sound": "rifle", "model": "rifle", "tracer": "#ff8a5a"},
	"enemy_shotgun": {"name": "Shotgun", "type": "hitscan", "rate": 0.9, "range": 25.0, "pellets": 6, "sound": "shotgun", "model": "shotgun", "tracer": "#ffb07a"},
	"enemy_marksman": {"name": "Marksman rifle", "type": "hitscan", "rate": 1.0, "range": 90.0, "sound": "rail", "model": "rail", "tracer": "#ff4040"},
	"enemy_plasma": {"name": "Plasma", "type": "projectile", "rate": 0.25, "range": 80.0, "sound": "plasma", "model": "plasma",
		"projectile": {"speed": 26.0, "color": "#ff50a0", "size": 0.18, "life": 4.0, "kind": "energy"}},
	"enemy_mortar": {"name": "Mortar", "type": "projectile", "rate": 1.5, "range": 60.0, "sound": "grenade_launch", "model": "grenade_launcher",
		"projectile": {"speed": 20.0, "gravity": 12.0, "radius": 4.0, "blast": 45.0, "bounces": 0, "color": "#ff7030", "size": 0.2, "kind": "blast", "lob": true}},
	"turret_gun": {"name": "Turret gun", "type": "hitscan", "rate": 0.12, "range": 60.0, "sound": "turret", "tracer": "#ffd060"},
	"enemy_claws": {"name": "Claws", "type": "melee"},
}

## Wheel order (mouse wheel cycles in this order).
const ORDER := ["fists", "blade", "hammer", "pistol", "smg", "shotgun", "rifle", "rail", "arc_staff", "plasma", "crossbow", "grenade_launcher", "rocket"]
