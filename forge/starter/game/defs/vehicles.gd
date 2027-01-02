extends RefCounted
## What can be driven (docs/ENGINE.md §4.14, which lists every key). They're placed like props: in a level's "props" by these
## names, or with the editor's brush under Decor > Vehicles. Metres, front towards +z. The model is
## game/assets/vox/props/<name>.vox or a recipe in sculpts.gd, with one more for a wheel, <name>_wheel.
##   "cart": {"name": "Cart", "size": 0.05, "color": "#d97a2e", "hp": 400.0,
##   	"top": 24.0, "back": 6.0, "accel": 8.0, "brake": 20.0, "steer": 32.0, "corner": 11.0, "bite": 9.0, "rough": 0.8, "wade": 0.6, "weight": 0.8, "lean": -0.05,
##   	"roll": [0.6, 3.4], "hull": [[[0, 0.6, 0], [1.6, 0.7, 3.4]]],
##   	"wheels": [{"at": [0.7, 0.35, 1.1], "r": 0.35, "steers": true}, {"at": [-0.7, 0.35, 1.1], "r": 0.35, "steers": true}, {"at": [0.7, 0.35, -1.1], "r": 0.35}, {"at": [-0.7, 0.35, -1.1], "r": 0.35}],
##   	"seats": [{"at": [0.35, 0.5, 0], "eye": [0.35, 1.4, 0.1], "pose": "sit", "drives": true, "open": true}, {"at": [-0.35, 0.5, 0], "eye": [-0.35, 1.45, 0.1], "pose": "sit", "shoots": true, "open": true}],
##   	"camera": [6.0, 1.8], "sound": "engine_car", "horn": "horn", "boom": {"radius": 6.0, "damage": 85.0, "riders": 75.0}, "common": 10},
## One that flies any way it likes, with arms and guns, has "flies": true and other keys: §4.16, and the engine's sample game has one.

const VEHICLES := {
}
