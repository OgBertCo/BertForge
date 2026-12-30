extends RefCounted
## Playable characters (BERT-FORGE §8.1). Two are drawn in the realistic neon style
## (realistic.rig.json, 36 x 66 x 20 voxels at 0.03 m), two in the big-head chibi style
## (chibi.rig.json, 34 x 64 x 22 voxels at 0.031 m) and four in Chibi no Americano (bodies.gd, no
## voxels at all). Voxel models: game/tools/gen_assets.gd.

const PROFILES := {
	"nova": {
		"name": "Nova Reyes", "role": "Vanguard", "style": "realistic", "color": "#3de0ff",
		"body": "nova", "rig": "realistic.rig.json",
		"desc": "The baseline operator. Twin sidearms from the start, a frag grenade, a burst dash and an incendiary flask (shoot it mid-air for a fireball). Every other operator is tuned against her.",
		"gauge": 100.0, "hp": 100.0, "armor": 1.0, "speed": 1.0, "melee": 1.0, "kick": 16.0,
		"signature": "pistol", "start_weapons": ["fists", "pistol", "pistol"], "start_weapon": "pistol",
		"start_pair": {"pistol": "pistol"},
		"abilities": ["frag_grenade", "dash", "adrenaline", "incendiary_flask", "overwatch"],
	},
	"silas": {
		"name": "Silas Crane", "role": "Phantom", "style": "realistic", "color": "#ff4fa3",
		"body": "silas", "rig": "realistic.rig.json",
		"desc": "Stealth assassin. A monoblade that deflects rounds, throwing knives and a cloak. A little frailer, a little quicker, and can dodge-roll (double-tap a direction).",
		"gauge": 100.0, "hp": 100.0, "armor": 1.1, "speed": 1.12, "melee": 1.0, "kick": 20.0,
		"dodge_roll": true,
		"signature": "blade", "start_weapons": ["fists", "blade", "smg"], "start_weapon": "blade",
		"abilities": ["throwing_knives", "cloak", "", "kill_streak", "blade_ward"],
	},
	"pip": {
		"name": "Pip Thistle", "role": "Striker", "style": "chibi", "color": "#ff9a3d",
		"body": "pip", "rig": "chibi.rig.json",
		"desc": "Momentum brawler. Tough, with a pile-driver hammer that marks what it hits, a shoulder-charge Bull Rush, a charged jump (hold {key:jump}), a boot that sends people flying, and a ground slam.",
		"gauge": 100.0, "hp": 140.0, "armor": 0.9, "speed": 1.18, "melee": 1.4, "kick": 48.0,
		"kick_push": 1.4, "melee_armor": 0.6, "charge_jump": true,
		"signature": "hammer", "start_weapons": ["fists", "hammer", "shotgun"], "start_weapon": "hammer",
		"abilities": ["ground_slam", "bull_rush", "bloodrush", "instinct", ""],
	},
	"juniper": {
		"name": "Juniper Vale", "role": "Engineer", "style": "chibi", "color": "#8cf05a",
		"body": "juniper", "rig": "chibi.rig.json",
		"desc": "Anti-machine specialist. +50% against synthetics, an arc staff that seeks targets, an EMP grenade, a deployable turret and barrier, and a haymaker instead of a kick.",
		"gauge": 50.0, "hp": 100.0, "armor": 0.9, "speed": 1.0, "melee": 1.0, "kick": 16.0,
		"synth_bonus": 1.5,
		"signature": "arc_staff", "start_weapons": ["fists", "arc_staff", "pistol"], "start_weapon": "arc_staff",
		"abilities": ["emp_grenade", "deploy_turret", "barrier", "haymaker", ""],
	},
	"mox": {
		"name": "Mox Okafor", "role": "Courier", "style": "americano", "color": "#f2b632",
		"body": "mox",
		"desc": "Delivers anything, anywhere, usually through a window. The quickest feet in the roster: a dash, a dodge-roll, throwing knives and a flask that shouldn't be shaken. Light on armour, so keep moving.",
		"gauge": 100.0, "hp": 90.0, "armor": 1.1, "speed": 1.16, "melee": 1.0, "kick": 22.0,
		"dodge_roll": true,
		"signature": "smg", "start_weapons": ["fists", "smg", "pistol"], "start_weapon": "smg",
		"abilities": ["throwing_knives", "dash", "adrenaline", "incendiary_flask", ""],
	},
	"ida": {
		"name": "Sheriff Ida Quill", "role": "Marshal", "style": "americano", "color": "#e0b060",
		"body": "ida",
		"desc": "The county's one sheriff. Steady hands, a long rifle and a scattergun for conversations up close. Overwatch marks targets, and the barrier is there for people who don't listen.",
		"gauge": 100.0, "hp": 120.0, "armor": 0.9, "speed": 0.98, "melee": 1.0, "kick": 24.0,
		"signature": "rifle", "start_weapons": ["fists", "rifle", "shotgun"], "start_weapon": "rifle",
		"abilities": ["overwatch", "dash", "barrier", "instinct", ""],
	},
	"bert": {
		"name": "Bert", "role": "Drunken Master", "style": "americano", "color": "#e5483a",
		"body": "bert",
		"desc": "An old oni with a gourd that never runs dry. Every drink makes his fists hit harder and the room spin faster. He staggers out of the way, rolls through people like a barrel, and what he can't punch he breathes fire on.",
		"gauge": 100.0, "hp": 130.0, "armor": 0.95, "speed": 1.04, "melee": 1.3, "kick": 30.0,
		"fists": "drunken_fist",
		"signature": "fists", "start_weapons": ["fists", "shotgun"], "start_weapon": "fists",
		"abilities": ["gourd", "stagger_step", "fire_breath", "tumble", "drunken_fist"],
	},
	"orbit": {
		"name": "Orbit", "role": "Bun-Fu Master", "style": "americano", "color": "#e0705c",
		"body": "orbit",
		"desc": "A white rabbit with a short temper and a long reach. He bounces off the ground, off walls and off people, stops for a quick smoke when it hurts, and settles arguments with a few hundred fists at once. If that isn't enough, there are suddenly four of him.",
		"gauge": 100.0, "hp": 95.0, "armor": 1.0, "speed": 1.14, "melee": 1.15, "kick": 22.0,
		"fists": "bun_fu",
		"signature": "fists", "start_weapons": ["fists", "smg"], "start_weapon": "fists",
		"abilities": ["quick_smoke", "moon_hop", "bun_fu_flurry", "multiply", "springheel"],
	},
}

const ORDER := ["nova", "silas", "pip", "juniper", "mox", "ida", "bert", "orbit"]
