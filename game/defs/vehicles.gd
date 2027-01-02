extends RefCounted
## What can be driven (docs/ENGINE.md §4.14; Vehicle lists all the keys). They're placed like props, by these names: in a
## level's "props", or with the editor's brush under Decor > Vehicles. Metres, front towards +z. The models are
## game/assets/vox/props/<name>.vox with <name>_wheel.vox (painted by game/tools/gen_vehicles.gd) and the sculpts of the
## same names; which of them it is goes by the level's look.

const VEHICLES := {
	# quick, narrow enough for a gate, and nothing between you and everybody else
	"motorcycle": {"name": "Motorcycle", "size": 0.04, "color": "#2f6fd0", "hp": 240.0, "closed": false,
		"top": 36.0, "back": 3.5, "accel": 10.5, "brake": 24.0, "steer": 34.0, "corner": 16.0, "bite": 14.0, "rough": 0.86, "wade": 0.55, "weight": 0.35, "gears": 5,
		"lean": 0.75, "roll": [0.36, 2.0], "hull": [[[0, 0.52, 0], [0.42, 0.72, 1.9]]],
		"wheels": [{"at": [0, 0.34, 0.74], "r": 0.34, "steers": true}, {"at": [0, 0.34, -0.70], "r": 0.34}],
		"seats": [
			{"at": [0, 0.84, -0.18], "eye": [0, 1.52, 0.12], "pose": "ride", "drives": true, "open": true},
			{"at": [0, 0.92, -0.62], "eye": [0, 1.66, -0.55], "pose": "ride", "shoots": true, "open": true}],
		"camera": [4.4, 1.55], "sound": "engine_bike", "horn": "horn_bike", "noise": 34.0, "boom": {"radius": 4.5, "damage": 60.0, "riders": 60.0}, "common": 45},
	# the fastest there is on a road, and not much use anywhere else
	"sports_car": {"name": "Sports car", "size": 0.05, "color": "#d8413c", "hp": 480.0,
		"top": 42.0, "back": 8.0, "accel": 10.0, "brake": 26.0, "steer": 30.0, "corner": 14.0, "bite": 8.0, "rough": 0.55, "wade": 0.5, "weight": 1.0, "gears": 5,
		"lean": -0.045, "roll": [0.62, 4.2], "hull": [[[0, 0.56, 0], [1.86, 0.62, 4.3]]],
		"wheels": [{"at": [0.82, 0.37, 1.32], "r": 0.37, "steers": true}, {"at": [-0.82, 0.37, 1.32], "r": 0.37, "steers": true}, {"at": [0.82, 0.37, -1.28], "r": 0.37}, {"at": [-0.82, 0.37, -1.28], "r": 0.37}],
		"seats": [
			{"at": [0.38, 0.42, -0.34], "eye": [0.38, 1.34, -0.22], "pose": "sit", "drives": true, "open": true},
			{"at": [-0.38, 0.42, -0.34], "eye": [-0.38, 1.40, -0.22], "pose": "sit", "shoots": true, "open": true}],
		"camera": [6.4, 1.75], "sound": "engine_car", "horn": "horn", "noise": 32.0, "boom": {"radius": 6.0, "damage": 85.0, "riders": 75.0}, "common": 30, "road": true},
	# slow to get going and hard to stop: it takes four, a lot of lead, and whatever stands in its way
	"exoframe": {"name": "Exoframe", "flies": true, "size": 0.05, "color": "#e6e2d6", "hp": 420.0, "shield": 180.0, "mend": 30.0, "base": -1.25, "radius": 1.4,
		"top": 24.0, "fast": 42.0, "eager": 1.8, "turn": 3.2, "weight": 1.2, "glow": "#5fe6ff", "sound": "engine_frame",
		"hull": [[[0, 0.0, -0.1], [1.95, 1.9, 2.9]], [[0, 0.1, -1.0], [2.75, 1.5, 1.4]]], "glass": "exoframe_glass", "cage": "exoframe_cage", "glass_color": "#9fe4ff", "room": [[0, 0.15, 0.1], [1.36, 1.62, 1.7]],
		"seats": [{"at": [0, -0.48, -0.15], "eye": [0, 0.36, 0.35], "pose": "sit", "drives": true}],
		"camera": [7.2, 2.3], "loud": {"idle": 0.35, "thrust": 1.0, "boost": 1.7, "cold": 0.12},
		"lamp": {"at": [0, -0.65, 1.3], "color": "#fff2d6", "energy": 9.0, "far": 110.0, "wide": 30.0}, "jets": [[0.875, 0.1, -1.75, 0.27], [-0.875, 0.1, -1.75, 0.27], [0, -0.15, -1.9, 0.34]],
		"arms": {"model": "exoframe", "at": [1.15, -0.25, 0.0], "long": [0.95, 1.05], "reach": 24.0, "punch": 75.0, "squeeze": 110.0, "throw": 36.0, "hold": 1.9},
		"laser": {"at": [0.5, -0.82, 1.5], "speed": 260.0, "every": 0.095, "cost": 2.5, "refill": 34.0, "damage": 16.0, "size": 0.11, "long": 3.2, "light": false, "life": 1.3, "color": "#7df0ff", "kind": "energy", "sound": "frame_laser"},
		"rockets": {"at": [1.03, 0.85, 0.5], "count": 16, "locks": 4, "lock_time": 0.4, "sight": 240.0, "cone": 12.0, "every": 0.8, "speed": 46.0, "homing": 3.4, "life": 7.0, "size": 0.16,
			"damage": 40.0, "blast": 95.0, "radius": 5.0, "color": "#ffb060", "kind": "blast", "sound": "frame_rocket"},
		"boom": {"radius": 7.0, "damage": 90.0, "riders": 18.0, "spares": true}, "group": "Space"},
	"diesel_truck": {"name": "Diesel truck", "size": 0.05, "color": "#d97a2e", "hp": 950.0,
		"top": 27.0, "back": 6.0, "accel": 5.5, "brake": 17.0, "steer": 33.0, "corner": 9.0, "bite": 9.0, "rough": 0.84, "wade": 1.1, "weight": 2.6, "gears": 6,
		"lean": -0.06, "roll": [0.85, 5.8], "hull": [[[0, 1.02, 0], [2.24, 0.92, 5.9]], [[0, 1.86, 0.78], [2.0, 0.84, 1.6]]], "glass": 1.45, "room": [[0, 1.5, 0.78], [1.72, 1.42, 1.56]],
		"wheels": [{"at": [0.98, 0.53, 1.95], "r": 0.53, "steers": true}, {"at": [-0.98, 0.53, 1.95], "r": 0.53, "steers": true}, {"at": [0.98, 0.53, -1.75], "r": 0.53}, {"at": [-0.98, 0.53, -1.75], "r": 0.53}],
		"seats": [
			{"at": [0.46, 1.10, 0.62], "eye": [0.46, 1.98, 1.55], "pose": "sit", "drives": true},
			{"at": [-0.46, 1.10, 0.62], "eye": [-0.46, 2.45, 0.6], "pose": "sit", "shoots": true},
			{"at": [0.5, 1.02, -0.75], "eye": [0.5, 2.72, -0.6], "pose": "stand", "shoots": true, "open": true},
			{"at": [-0.5, 1.02, -0.75], "eye": [-0.5, 2.72, -0.6], "pose": "stand", "shoots": true, "open": true}],
		"camera": [8.6, 2.5], "sound": "engine_diesel", "horn": "horn_truck", "noise": 40.0, "boom": {"radius": 7.0, "damage": 110.0, "riders": 80.0}, "common": 30},
}
