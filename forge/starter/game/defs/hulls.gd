extends RefCounted
## What's built out in space (docs/ENGINE.md §10.19): stations, wrecks, ships. A level puts one there with
## "space": {"hulls": [{"hull": "depot", "pos": [0, 0, 0]}]}. Every kind of part is listed in forge/level/hull_kit.gd. Metres, `at`
## is always a middle, and "look" is a surface of the theme.
##   "depot": {"name": "Depot", "theme": "station", "parts": [
##   	{"room": [[0, 0, 0], [24, 12, 30]], "walls": 1.0, "look": "wall", "inside": "wall", "holes": [{"side": "-z", "at": [0, 0], "size": [12, 8]}]},
##   	{"ring": [[0, 0, 8], [25.2, 13.2, 1.5]], "along": "z", "look": "low_wall"},
##   	{"light": [0, 4, 0], "color": "#ffd0a0", "energy": 4.0, "range": 20},
##   	{"bits": 20, "on": [[0, 0, 0], [24, 12, 30]], "seed": 3, "look": "low_wall", "sides": ["+y", "-y"]}]},

const HULLS := {
}
