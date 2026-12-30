extends RefCounted
## Ability rows (BERT-FORGE §8.2). Behaviour lives in the script (extends AbilityBase).
## "glyph" and "color" draw the HUD slot when no icon file exists.

const ICON_DIR := "res://game/assets/ui/abilities/"

const ABILITIES := {
	# perks: bought in upgrades.gd, and running without a slot
	"second_wind": {"name": "Second Wind", "passive": true, "back": 0.33, "script": "res://game/abilities/second_wind.gd"},
	"scavenger": {"name": "Waste Not", "passive": true, "share": 0.2, "script": "res://game/abilities/scavenger.gd"},
	# Nova (Vanguard)
	"frag_grenade": {"name": "Frag Grenade", "glyph": "FG", "color": "#ff9a3d", "cooldown": 10.0,
		"script": "res://game/abilities/frag_grenade.gd"},
	"dash": {"name": "Burst Dash", "glyph": ">>", "color": "#3de0ff", "cooldown": 4.0, "charges": 2,
		"script": "res://game/abilities/dash.gd"},
	"adrenaline": {"name": "Adrenaline", "glyph": "AD", "color": "#ff4a5a", "cooldown": 25.0, "active": 6.0,
		"script": "res://game/abilities/adrenaline.gd"},
	"incendiary_flask": {"name": "Incendiary Flask", "glyph": "IF", "color": "#ff7a20", "cooldown": 8.0,
		"script": "res://game/abilities/incendiary_flask.gd"},
	"overwatch": {"name": "Overwatch", "glyph": "OW", "color": "#ffc94a", "passive": true,
		"script": "res://game/abilities/overwatch.gd"},
	# Silas (Phantom)
	"throwing_knives": {"name": "Throwing Knives", "glyph": "TK", "color": "#ff4fa3", "cooldown": 7.0,
		"script": "res://game/abilities/throwing_knives.gd"},
	"cloak": {"name": "Cloak", "glyph": "CL", "color": "#b080ff", "toggle": true, "cost": 5.0,
		"script": "res://game/abilities/cloak.gd"},
	"kill_streak": {"name": "Kill Streak", "glyph": "KS", "color": "#ffc94a", "passive": true,
		"script": "res://game/abilities/kill_streak.gd"},
	"blade_ward": {"name": "Blade Ward", "glyph": "BW", "color": "#e0e0ff", "passive": true,
		"script": "res://game/abilities/blade_ward.gd"},
	# Pip (Striker)
	"bull_rush": {"name": "Bull Rush", "glyph": "BU", "color": "#ffb060", "cooldown": 5.0, "active": 0.35, "damage": 45.0,
		"script": "res://game/abilities/bull_rush.gd"},
	"ground_slam": {"name": "Ground Slam", "glyph": "GS", "color": "#ff9a3d", "cooldown": 6.0,
		"script": "res://game/abilities/ground_slam.gd"},
	"bloodrush": {"name": "Bloodrush", "glyph": "BR", "color": "#ff4a5a", "passive": true,
		"script": "res://game/abilities/bloodrush.gd"},
	"instinct": {"name": "Instinct", "glyph": "IN", "color": "#ffc94a", "passive": true, "cooldown": 12.0,
		"script": "res://game/abilities/instinct.gd"},
	# Juniper (Engineer)
	"emp_grenade": {"name": "EMP Grenade", "glyph": "EM", "color": "#60e0ff", "cooldown": 30.0,
		"script": "res://game/abilities/emp_grenade.gd"},
	"deploy_turret": {"name": "Sentry Kit", "glyph": "ST", "color": "#8cf05a", "cooldown": 30.0, "active": 20.0,
		"script": "res://game/abilities/deploy_turret.gd"},
	"barrier": {"name": "Barrier", "glyph": "BA", "color": "#60a0ff", "cooldown": 18.0, "active": 8.0,
		"script": "res://game/abilities/barrier.gd"},
	"haymaker": {"name": "Haymaker", "glyph": "HM", "color": "#ffc94a", "passive": true,
		"script": "res://game/abilities/haymaker.gd"},
	# Bert (Drunken Master). "drink": how much drunker it makes him, 0 to 1 (§4.15); "model" is what he drinks from
	"gourd": {"name": "Gourd", "glyph": "GO", "color": "#e8973f", "cooldown": 1.0, "active": 1.1, "drink": 0.2, "heal": 8.0,
		"model": "gourd", "script": "res://game/abilities/gourd.gd"},
	"stagger_step": {"name": "Stagger Step", "glyph": "ST", "color": "#8fd0c0", "cooldown": 5.0, "charges": 2, "counter": 1.5,
		"script": "res://game/abilities/stagger_step.gd"},
	"fire_breath": {"name": "Fire Breath", "glyph": "FB", "color": "#ff7a20", "cooldown": 7.0, "active": 0.5, "damage": 24.0,
		"script": "res://game/abilities/fire_breath.gd"},
	"tumble": {"name": "Barrel Roll", "glyph": "BR", "color": "#e0b060", "cooldown": 7.0, "active": 0.55, "damage": 32.0,
		"script": "res://game/abilities/tumble.gd"},
	# Orbit (Bun-Fu Master)
	"quick_smoke": {"name": "Quick Smoke", "glyph": "QS", "color": "#c9bfb2", "cooldown": 14.0, "active": 1.7, "heal": 45.0,
		"model": "lighter", "lips": "cigarette", "tip": 0.0, "body_scale": 1.5, "script": "res://game/abilities/quick_smoke.gd"},
	"moon_hop": {"name": "Moon Hop", "glyph": "MH", "color": "#ffe9a8", "cooldown": 5.0, "charges": 2,
		"script": "res://game/abilities/moon_hop.gd"},
	"bun_fu_flurry": {"name": "Bun-Fu Fury Flurry", "glyph": "BF", "color": "#ff5a4a", "cooldown": 18.0, "active": 5.0, "damage": 7.0, "last": 45.0, "reach": 3.4,
		"script": "res://game/abilities/bun_fu_flurry.gd"},
	"multiply": {"name": "Multiply", "glyph": "X3", "color": "#b9d8e8", "cooldown": 20.0, "active": 1.2, "count": 3, "life": 8.0, "damage": 25.0,
		"script": "res://game/abilities/multiply.gd"},
	"springheel": {"name": "Springheel", "glyph": "SH", "color": "#8fd3b6", "passive": true, "shove": 5.0,
		"script": "res://game/abilities/springheel.gd"},
	"drunken_fist": {"name": "Drunken Fist", "glyph": "DF", "color": "#e5483a", "passive": true, "per_cup": 0.2, "numb": 0.05,
		"script": "res://game/abilities/drunken_fist.gd"},
}
