extends RefCounted
## Decor props (models: game/tools/gen_assets.gd, 0.05 m per voxel unless "size" says otherwise).
## "group" files them into folders in the editor palette (GROUPS sets the folder order).
## Keys: name, group, model, size, collide, solid, cover, hp, metal, color, light, interact.

const GROUPS := ["Diner", "Roadside", "Furniture", "Lab & Tech", "Industrial", "Life-sim", "Lights", "Nature", "Other"]

const PROPS := {
	# Furniture
	"desk": {"name": "Desk", "group": "Furniture", "hp": 60.0, "color": "#8a7a68", "cover": true},
	"chair": {"name": "Office chair", "group": "Furniture", "hp": 20.0, "color": "#3a3f4c"},
	"couch": {"name": "Couch", "group": "Furniture", "hp": 80.0, "color": "#5a6a9a", "cover": true,
		"interact": {"prompt": "Sit and rest an hour", "action": "rest"}},
	"table": {"name": "Table", "group": "Furniture", "hp": 50.0, "color": "#a08060"},
	"shelf": {"name": "Shelving", "group": "Furniture", "hp": 90.0, "color": "#7a7e88", "metal": true, "cover": true},
	"locker": {"name": "Locker", "group": "Furniture", "hp": 120.0, "color": "#5a7a9a", "metal": true, "cover": true},
	# Lab & tech
	"server_rack": {"name": "Server rack", "group": "Lab & Tech", "hp": 150.0, "color": "#2a2e38", "metal": true, "cover": true,
		"light": {"color": "#3de0ff", "energy": 0.6, "range": 3.0, "y": 1.2}},
	"monitor_bank": {"name": "Monitor bank", "group": "Lab & Tech", "hp": 40.0, "color": "#22252a",
		"light": {"color": "#60e0ff", "energy": 0.5, "range": 3.0, "y": 1.3}},
	"terminal": {"name": "Terminal console", "group": "Lab & Tech", "hp": 0.0, "color": "#3a3f4c"},
	"reactor_core": {"name": "Reactor core", "group": "Lab & Tech", "hp": 0.0, "color": "#5a5e6a",
		"light": {"color": "#ff8a30", "energy": 1.4, "range": 6.0, "y": 2.5}},
	"specimen_tank": {"name": "Specimen tank", "group": "Lab & Tech", "hp": 60.0, "color": "#60c0a0",
		"light": {"color": "#60ffc0", "energy": 0.8, "range": 4.0, "y": 1.2}},
	"training_dummy": {"name": "Training dummy", "group": "Lab & Tech", "hp": 0.0, "color": "#c0a070"},
	# Industrial
	"crate": {"name": "Crate", "group": "Industrial", "hp": 70.0, "color": "#a0804a", "cover": true},
	"crate_stack": {"name": "Crate stack", "group": "Industrial", "hp": 0.0, "color": "#a0804a", "solid": true, "cover": true},
	"explosive_barrel": {"name": "Explosive barrel (decor)", "group": "Industrial", "hp": 0.0, "color": "#c03020"},
	# water running out of a wall for ever ("water": docs/ENGINE.md §10.9)
	"outlet": {"name": "Outlet pipe", "group": "Industrial", "model": "pipes", "hp": 0.0, "color": "#7a8088", "metal": true,
		"water": {"pour": [0.0, 0.2, -0.5], "wide": 0.5, "push": [0, 0, -1.6]}},
	"pipes": {"name": "Pipe run", "group": "Industrial", "hp": 0.0, "color": "#7a8088", "metal": true},
	"cone": {"name": "Traffic cone", "group": "Industrial", "hp": 5.0, "color": "#ff7a20", "collide": false},
	"barrier": {"name": "Jersey barrier", "group": "Industrial", "hp": 0.0, "color": "#b0b0a8", "cover": true},
	"forklift": {"name": "Forklift", "group": "Industrial", "hp": 0.0, "color": "#ffc030", "metal": true, "cover": true},
	# Life-sim
	"bed": {"name": "Bed", "group": "Life-sim", "hp": 0.0, "color": "#7a8ac8",
		"interact": {"prompt": "Sleep until morning", "action": "sleep", "id": "bed"}},
	"fridge": {"name": "Fridge", "group": "Life-sim", "hp": 0.0, "color": "#e0e4ea", "metal": true,
		"interact": {"prompt": "Grab a snack", "action": "eat:sandwich", "id": "fridge"}},
	"vending_machine": {"name": "Vending machine", "group": "Life-sim", "hp": 0.0, "color": "#c03050",
		"light": {"color": "#ff6080", "energy": 0.8, "range": 3.0, "y": 1.4},
		"interact": {"prompt": "Vending machine", "action": "shop:vending", "id": "vending"}},
	"counter": {"name": "Shop counter", "group": "Life-sim", "hp": 0.0, "color": "#8a6a48", "solid": true},
	"job_board": {"name": "Job board", "group": "Life-sim", "hp": 0.0, "color": "#3a4a6a",
		"light": {"color": "#3de0ff", "energy": 0.7, "range": 3.0, "y": 1.6},
		"interact": {"prompt": "Check the job board", "action": "job_board", "id": "job_board"}},
	"save_terminal": {"name": "Save terminal", "group": "Life-sim", "hp": 0.0, "color": "#3a6a5a",
		"light": {"color": "#60ffa0", "energy": 0.6, "range": 2.5, "y": 1.2},
		"interact": {"prompt": "Save game", "action": "save", "id": "save"}},
	# Lights
	"floor_lamp": {"name": "Floor lamp", "group": "Lights", "hp": 10.0, "color": "#e0d0a0", "collide": false,
		"light": {"color": "#ffe0a0", "energy": 1.6, "range": 6.0, "y": 1.7}},
	"neon_sign": {"name": "Neon sign", "group": "Lights", "hp": 0.0, "color": "#ff4fa3", "collide": false,
		"light": {"color": "#ff4fa3", "energy": 1.4, "range": 5.0, "y": 0.5}},
	"light_post": {"name": "Light post", "group": "Lights", "hp": 0.0, "color": "#5a5e68",
		"light": {"color": "#fff0d0", "energy": 2.4, "range": 12.0, "y": 3.4}},
	# Nature
	"planter": {"name": "Planter", "group": "Nature", "hp": 30.0, "color": "#4a8a3a"},
	"tree": {"name": "Tree", "group": "Nature", "hp": 0.0, "color": "#3a7a30", "solid": true},
	"rock": {"name": "Boulder", "group": "Nature", "hp": 0.0, "color": "#8a8680", "cover": true},
	# Chibi no Americano: drawn by sculpts.gd instead of a .vox file. They fit any level, and the look
	# of a level (its sidecar's "look") decides how the rest of the room is drawn around them.
	"diner_counter": {"name": "Diner counter", "group": "Diner", "color": "#d8413c", "solid": true, "cover": true},
	"diner_stool": {"name": "Diner stool", "group": "Diner", "hp": 25.0, "color": "#d8413c", "metal": true},
	"diner_booth": {"name": "Booth seat", "group": "Diner", "hp": 80.0, "color": "#d8413c", "cover": true},
	"diner_table": {"name": "Diner table", "group": "Diner", "hp": 40.0, "color": "#f6ead2"},
	"jukebox": {"name": "Jukebox", "group": "Diner", "color": "#a8503c", "solid": true,
		"light": {"color": "#ffb35a", "energy": 0.9, "range": 4.0, "y": 1.1}},
	"coffee_urn": {"name": "Coffee urn", "group": "Diner", "hp": 20.0, "color": "#c6ced8", "metal": true, "collide": false},
	"pie_case": {"name": "Pie stand", "group": "Diner", "hp": 5.0, "color": "#e0a35c", "collide": false},
	"menu_board": {"name": "Menu board", "group": "Diner", "color": "#33424a", "collide": false},
	"pendant_lamp": {"name": "Pendant lamp", "group": "Diner", "color": "#d8413c", "collide": false,
		"light": {"color": "#ffd9a0", "energy": 1.5, "range": 6.0, "y": 2.3}},
	"diner_awning": {"name": "Striped awning", "group": "Diner", "color": "#d8413c", "collide": false},
	"diner_sign": {"name": "Diner roof sign", "group": "Diner", "color": "#d8413c", "collide": false,
		"light": {"color": "#ffcf80", "energy": 1.6, "range": 8.0, "y": 1.0}},
	"road_sign": {"name": "Roadside sign", "group": "Roadside", "color": "#d8413c", "collide": false,
		"light": {"color": "#ffcf80", "energy": 1.2, "range": 8.0, "y": 5.0}},
	"gas_pump": {"name": "Gas pump", "group": "Roadside", "color": "#d8413c", "metal": true, "solid": true, "cover": true},
	"mint_sedan": {"name": "Sedan (mint)", "group": "Roadside", "color": "#8fd3b6", "metal": true, "solid": true, "cover": true},
	"repo_car": {"name": "Sedan (repo crew)", "group": "Roadside", "color": "#575c70", "metal": true, "solid": true, "cover": true},
	"cactus": {"name": "Cactus", "group": "Roadside", "color": "#6fa65a", "solid": true},
	"sagebrush": {"name": "Sagebrush", "group": "Roadside", "color": "#a7b77f", "collide": false},
	"red_rock": {"name": "Red rock", "group": "Roadside", "color": "#d98a58", "solid": true, "cover": true},
	"mesa": {"name": "Mesa (scenery)", "group": "Roadside", "color": "#d98a58", "collide": false},
	"telephone_pole": {"name": "Telephone pole", "group": "Roadside", "color": "#b07a4a", "collide": false},
	"ranch_fence": {"name": "Ranch fence", "group": "Roadside", "hp": 30.0, "color": "#b07a4a"},
	"road": {"name": "Road (30 m)", "group": "Roadside", "color": "#6f6a7a", "collide": false},
	"parking_lot": {"name": "Parking lot (24 m)", "group": "Roadside", "color": "#837b88", "collide": false},
}
