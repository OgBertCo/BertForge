extends RefCounted
## Decor props (models: game/tools/gen_assets.gd, 0.05 m per voxel unless "size" says otherwise).
## "group" files them into folders in the editor palette (GROUPS sets the folder order).
## Keys: name, group, model, size, collide, solid, cover, hp, metal, color, light, interact.

const GROUPS := ["Furniture", "Lab & Tech", "Industrial", "Life-sim", "Lights", "Nature", "Other"]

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
}
