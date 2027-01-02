extends RefCounted
## Big things out in space (docs/ENGINE.md §10.19): a level's "space": {"hulls": [{"hull": "freighter", "pos": [0, 0, 0]}]}.
## What a part can be is in forge/level/hull_kit.gd. Metres, `at` is a middle; "look" is a surface of the theme.

## The Grey Heron, fourteen hundred metres from the tip of her boom to the rim of her bell. x is her length (the bow is at the low end),
## y up, z across: her middle is at z 60, and everybody comes from the side where z is low. The deck in her hangar is at y 0, over the
## level's own floor (x 0..90, z 0..60).
## She's as big as that so that there's room inside for the rest of it: her crew's decks in the block behind the bow (x -400..-220: eleven
## floors of 170 by 170 metres), and her spine, the back of the hangar block and the engine hall for somebody who still flies
## (x -220..640, shafts of 15 to 50 metres).
const BOXES := ["cargo_a", "cargo_b", "cargo_c", "cargo_d", "cargo_a", "cargo_b"]

const BOW := [
	{"taper": [[-480, 8, 60], [160, 44, 66]], "end": [100, 160], "look": "plate"},
	{"taper": [[-470, -30, 60], [140, 12, 40]], "end": [26, 120], "shift": [-8, 0], "look": "dark"},
	{"box": [[-562, 8, 60], [6, 30, 48]], "look": "dark"},
	{"glow": [[-565.2, 8, 60], [0.4, 2.0, 36]], "color": "#8fd8ff", "energy": 1.0},
	{"tube": [[-625, 8, 60], 2.4, 124], "along": "x", "sides": 8, "look": "dark"},
	{"ring": [[-588, 8, 60], [2, 18, 18]], "copies": [[-30, 0, 0], 3], "thick": 1.4, "look": "stripe"},
	{"glow": [[-688, 8, 60], [2.4, 2.4, 2.4]], "color": "#ff3a2a", "energy": 6.0, "blink": 2.6},
	# the block behind it, where eighty people lived
	{"box": [[-310, 10, 60], [180, 110, 180]], "look": "plate"},
	{"box": [[-310, -34, 60], [180.8, 6, 180.8]], "look": "stripe"},
	{"ring": [[-394, 10, 60], [7, 118, 188]], "copies": [[168, 0, 0], 2], "thick": 5, "look": "dark"},
	{"text": "GREY HERON", "at": [-322, 36, -30], "side": "-z", "high": 17, "look": "dark"},
	{"text": "GREY HERON", "at": [-322, 36, 150], "side": "+z", "high": 17, "look": "dark"},
	{"windows": [[-310, -2, 60], [160, 34, 180]], "sides": ["-z", "+z"], "rows": 6, "every": 5, "pane": [2.0, 1.1], "lit": 0.16, "seed": 2},
	{"box": [[-408, 10, 60], [5, 104, 166]], "look": "paint"},
	{"box": [[-238, 10, 60], [11, 110.8, 180.8]], "look": "paint"},
	{"box": [[-360, 65.2, 20], [44, 0.5, 30]], "look": "rust"},
	{"box": [[-350, 20, 150.2], [40, 26, 0.5]], "look": "rust"},
	# three steps up to the bridge
	{"box": [[-290, 82, 60], [124, 34, 132]], "look": "pale"},
	{"box": [[-282, 112, 60], [84, 26, 100]], "look": "pale"},
	{"box": [[-296, 134, 60], [44, 18, 156]], "look": "dark"},
	{"box": [[-288, 148, 60], [30, 10, 60]], "look": "pale"},
	{"box": [[-290, 97.6, 60], [124.8, 2.4, 132.8]], "look": "paint"},
	{"box": [[-282, 123.6, 60], [84.8, 2.4, 100.8]], "look": "paint"},
	{"glow": [[-318.3, 136, 60], [0.5, 4, 148]], "color": "#8fd8ff", "energy": 0.9},
	{"glow": [[-296, 136, -18.2], [36, 3, 0.5]], "color": "#8fd8ff", "energy": 0.7},
	{"glow": [[-296, 136, 138.2], [36, 3, 0.5]], "color": "#8fd8ff", "energy": 0.7},
	{"windows": [[-290, 82, 60], [116, 26, 132]], "sides": ["-z", "+z", "-x"], "rows": 5, "every": 4.5, "pane": [1.8, 1.1], "lit": 0.24, "seed": 4},
	{"windows": [[-282, 112, 60], [78, 18, 100]], "sides": ["-z", "+z", "-x"], "rows": 4, "every": 4.5, "pane": [1.8, 1.1], "lit": 0.2, "seed": 5},
	{"tube": [[-284, 186, 40], 1.6, 68], "along": "y", "sides": 8, "look": "dark"},
	{"tube": [[-292, 176, 84], 1.2, 46], "along": "y", "sides": 8, "look": "dark"},
	{"tube": [[-284, 204, 40], 0.8, 30], "along": "z", "sides": 6, "look": "dark"},
	{"tube": [[-284, 192, 40], 0.8, 44], "along": "z", "sides": 6, "look": "dark"},
	{"glow": [[-284, 221.5, 40], [2.6, 2.6, 2.6]], "color": "#ff3a2a", "energy": 6.0, "blink": 2.6},
	{"glow": [[-292, 200, 84], [2, 2, 2]], "color": "#ff3a2a", "energy": 5.0, "blink": 2.6},
	{"tube": [[-250, 134, 60], 4, 18], "along": "y", "sides": 10, "look": "dark"},
	{"tube": [[-250, 150, 60], 5, 14], "along": "y", "sides": 20, "end": 26, "hollow": 3.6, "look": "pale", "inside": "dark"},
	{"tube": [[-250, 160, 60], 0.7, 30], "along": "y", "sides": 6, "look": "dark"},
	{"bits": 190, "on": [[-310, 10, 60], [180, 110, 180]], "seed": 3, "looks": ["dark", "plate"], "sides": ["+y", "-y", "-z", "+z"], "wide": [4, 15], "deep": [0.6, 3.2]},
	{"bits": 620, "on": [[-310, 10, 60], [180, 110, 180]], "seed": 13, "wide": [0.8, 4], "looks": ["dark", "plate", "dark"], "sides": ["+y", "-y", "-z", "+z"]},
	{"bits": 200, "on": [[-290, 82, 60], [124, 34, 132]], "seed": 8, "look": "dark"},
	{"bits": 120, "on": [[-282, 112, 60], [84, 26, 100]], "seed": 9, "look": "dark"},
	{"bits": 70, "on": [[-296, 134, 60], [44, 18, 156]], "seed": 10, "look": "plate", "sides": ["+y", "-y", "+x"]},
]

const NECK := [
	# the spine, all the way from the crew to the engines, and what hangs on it in front of the hangar
	{"box": [[-155, 0, 60], [130, 50, 50]], "look": "dark"},
	{"box": [[285, 0, 60], [310, 50, 50]], "look": "dark"},
	{"tube": [[-155, 28, 46], 2.4, 130], "along": "x", "sides": 8, "look": "pale"},
	{"ring": [[-205, 0, 60], [5, 146, 156]], "copies": [[33, 0, 0], 4], "thick": 5, "look": "plate"},
	{"stack": [[-155, 0, 17], [8, 16, 5]], "looks": BOXES, "missing": 0.14, "seed": 1},
	{"stack": [[-155, -8, 103], [8, 13, 5]], "looks": BOXES, "missing": 0.3, "seed": 2},
	{"stack": [[-155, 42, 60], [8, 5, 7]], "looks": BOXES, "missing": 0.2, "seed": 3},
	{"stack": [[-155, -38, 60], [8, 3, 7]], "looks": BOXES, "missing": 0.1, "seed": 4},
]

const HANGAR := [
	# the bay: a hall a hundred and twenty metres wide, open on one side, in the middle of a block that's solid all round it
	{"room": [[35, 22, 12.5], [130, 58, 115]], "walls": 5, "look": "plate", "inside": "inside", "holes": [{"side": "-z", "at": [0, -4], "size": [100, 36]}]},
	{"box": [[-60, 25, 60], [60, 140, 210]], "look": "plate"},
	{"box": [[115, 25, 60], [30, 140, 210]], "look": "plate"},
	{"box": [[35, 73, 60], [130, 44, 210]], "look": "plate"},
	{"box": [[35, -26, 60], [130, 38, 210]], "look": "plate"},
	{"box": [[35, 22, 117.5], [130, 58, 95]], "look": "plate"},
	{"box": [[-72, 25, 60], [13, 140.8, 210.8]], "look": "paint"},
	{"ring": [[-86, 25, 60], [7, 148, 218]], "copies": [[212, 0, 0], 2], "thick": 5, "look": "dark"},
	{"box": [[35, -1.15, 12.5], [120, 2, 105]], "look": "deck"},
	{"box": [[35, 38, -46.5], [108, 4, 3]], "look": "stripe"},
	{"box": [[35, -2.4, -46.5], [108, 4, 3]], "look": "stripe"},
	{"box": [[-17, 18, -46.5], [4, 37, 3]], "look": "stripe"},
	{"box": [[87, 18, -46.5], [4, 37, 3]], "look": "stripe"},
	{"glow": [[35, 35.7, -46], [98, 0.5, 1.2]], "color": "#ffb13c", "energy": 2.4},
	{"box": [[35, 58, -46.2], [112, 30, 2.6]], "look": "dark"},                              # its door, drawn up and stuck there
	{"box": [[35, 48, -47.6], [112, 3, 0.8]], "look": "stripe"},
	{"text": "BAY 4", "at": [-44, 20, -45], "side": "-z", "high": 7, "look": "dark"},
	{"text": "GH-07", "at": [20, 95, 60], "side": "+y", "high": 44, "look": "dark"},
	{"windows": [[35, 82, 60], [200, 14, 210]], "sides": ["-z", "+z"], "rows": 3, "every": 5, "pane": [2.0, 1.1], "lit": 0.14, "seed": 6},
	{"windows": [[20, 10, 60], [200, 50, 210]], "sides": ["+z"], "rows": 6, "every": 5, "pane": [2.0, 1.1], "lit": 0.1, "seed": 7},
	{"box": [[-52, 60, -45.2], [30, 44, 0.5]], "look": "rust"},
	{"box": [[80, 95.2, 100], [36, 0.5, 40]], "look": "rust"},
	# inside: a crane, what the salvagers came in, and the door behind which it goes on
	{"box": [[35, 43.5, -18], [120, 2, 2]], "copies": [[0, 0, 60], 2], "look": "stripe"},
	{"box": [[2, 41.5, 12.5], [5, 3, 104]], "look": "stripe"},
	{"tube": [[2, 33, 20], 0.35, 14], "along": "y", "sides": 6, "look": "dark"},
	{"box": [[2, 25.5, 20], [3, 2, 3]], "look": "dark"},
	{"ring": [[35, 19, 64.2], [46, 44, 3]], "along": "z", "thick": 3.5, "look": "stripe"},
	{"text": "HOLD 1", "at": [-8, 34, 65], "side": "-z", "high": 7, "look": "pale"},
	{"text": "BAY 4", "at": [78, 34, 65], "side": "-z", "high": 7, "look": "pale"},
	{"box": [[72, 4.5, 50], [24, 7, 10]], "look": "cargo_c"},
	{"taper": [[54, 4.5, 50], [12, 3, 6]], "end": [7, 10], "look": "cargo_c"},
	{"box": [[78, 10, 50], [8, 4, 6]], "look": "dark"},
	{"tube": [[86, 4.5, 50], 2.6, 6], "along": "x", "sides": 12, "hollow": 2.0, "look": "bell", "inside": "burnt"},
	{"glow": [[48.2, 5, 50], [0.5, 1, 4]], "color": "#8fd8ff", "energy": 1.4},
	{"stack": [[-12, 6.8, 46], [1, 2, 3]], "of": [14, 6, 6], "looks": BOXES, "missing": 0.0, "seed": 5},
	{"stack": [[-14, 6.8, 5], [1, 2, 2]], "of": [14, 6, 6], "looks": BOXES, "missing": 0.0, "seed": 9},
	{"glow": [[5, 45.6, 10], [1.2, 0.5, 60]], "copies": [[30, 0, 0], 3], "color": "#ffd9a0", "energy": 2.0},
	{"light": [35, 34, 0], "color": "#ffc890", "energy": 44.0, "range": 90},
	{"light": [-10, 26, 40], "color": "#ff9a6c", "energy": 30.0, "range": 60},
	{"light": [80, 26, 40], "color": "#9fd8ff", "energy": 30.0, "range": 60},
	{"light": [35, 20, 52], "color": "#ff7a5a", "energy": 9.0, "range": 40},
	{"bits": 260, "on": [[20, 25, 60], [220, 140, 210]], "seed": 5, "looks": ["dark", "plate"], "sides": ["+y", "-y", "+z", "-z"], "wide": [4, 16], "deep": [0.6, 3.4]},
	{"bits": 800, "on": [[20, 25, 60], [220, 140, 210]], "seed": 6, "looks": ["dark", "plate", "dark"], "sides": ["+y", "-y", "+z", "-z"]},
]

const CARGO := [
	{"ring": [[137, -2, 60], [6, 152, 176]], "copies": [[75, 0, 0], 5], "thick": 5, "look": "plate"},
	{"stack": [[212, -6, 14.5], [10, 15, 6]], "looks": BOXES, "missing": 0.12, "seed": 11},
	{"stack": [[364, -12, 14.5], [10, 12, 6]], "looks": BOXES, "missing": 0.22, "seed": 12},
	{"stack": [[190, -6, 104], [6, 14, 5]], "looks": BOXES, "missing": 0.16, "seed": 13},
	{"stack": [[420, -10, 104], [2, 12, 5]], "looks": BOXES, "missing": 0.2, "seed": 14},
	{"stack": [[285, -42, 60], [20, 4, 7]], "looks": BOXES, "missing": 0.14, "seed": 15},
	# a canyon of containers along her back, and at the bottom of it the module with the lock
	{"stack": [[245, 69.5, 12], [12, 8, 5]], "looks": BOXES, "missing": 0.12, "seed": 16},
	{"stack": [[245, 69.5, 110], [12, 8, 5]], "looks": BOXES, "missing": 0.12, "seed": 17},
	{"stack": [[392, 54, 60], [6, 9, 8]], "looks": BOXES, "missing": 0.18, "seed": 18},
	{"stack": [[165, 35, 60], [4, 3, 8]], "looks": BOXES, "missing": 0.1, "seed": 19},
	{"stack": [[319, 35, 60], [3, 3, 8]], "looks": BOXES, "missing": 0.1, "seed": 20},
	{"room": [[245, 47, 60], [90, 50, 62]], "walls": 3, "look": "plate", "inside": "inside", "holes": [{"side": "+y", "at": [-20, 0], "size": [14, 14]}]},
	{"box": [[225, 73, 52], [20, 2, 2]], "look": "stripe"},
	{"box": [[225, 73, 68], [20, 2, 2]], "look": "stripe"},
	{"box": [[217, 73, 60], [2, 2, 14]], "look": "stripe"},
	{"box": [[233, 73, 60], [2, 2, 14]], "look": "stripe"},
	{"text": "LOCK 2", "at": [264, 72, 60], "side": "+y", "high": 9, "look": "dark"},
	{"box": [[262, 44, 60], [50, 1.4, 56]], "look": "deck"},
	{"box": [[237, 44.2, 60], [0.8, 2.2, 56]], "look": "stripe"},
	{"tube": [[272, 47, 46], 5, 43], "along": "y", "sides": 12, "look": "cargo_b"},
	{"tube": [[272, 47, 74], 5, 43], "along": "y", "sides": 12, "look": "cargo_b"},
	{"glow": [[203.3, 50, 60], [0.5, 0.7, 44]], "color": "#9fe0ff", "energy": 2.4},
	{"light": [220, 54, 60], "color": "#b8dcff", "energy": 26.0, "range": 56},
	{"light": [262, 36, 60], "color": "#ffb878", "energy": 22.0, "range": 50},
	{"light": [262, 60, 60], "color": "#b8dcff", "energy": 14.0, "range": 44},
	{"light": [225, 86, 60], "color": "#ffc890", "energy": 9.0, "range": 40},
	{"bits": 110, "on": [[245, 47, 60], [90, 50, 62]], "seed": 21, "look": "dark", "sides": ["+y", "+x", "-x"]},
	{"glow": [[165, 97, 12], [1.6, 1.6, 1.6]], "copies": [[160, 0, 0], 2], "color": "#ffb13c", "energy": 5.0, "blink": 3.4},
	{"glow": [[165, 97, 110], [1.6, 1.6, 1.6]], "copies": [[160, 0, 0], 2], "color": "#ffb13c", "energy": 5.0, "blink": 3.4},
]

const WOUND := [
	# what tore her open on the far side went through ten floors
	{"room": [[320, -2, 153], [150, 96, 54]], "walls": 4, "look": "plate", "inside": "burnt", "holes": [
		{"side": "+z", "at": [-5, 0], "size": [92, 54], "ragged": true, "teeth": 5.0}, {"side": "-z", "at": [25, -6], "size": [20, 15], "ragged": true, "teeth": 2.0}]},
	{"decks": [[320, -2, 150], [142, 88, 40]], "side": "+z", "every": 8, "strip": 9, "torn": 0.8, "thick": 1.0, "look": "deck", "walls": "inside", "beams": "rust", "seed": 4, "clear": [[342, -6, 156], [34, 27, 60]]},
	{"room": [[335, -6, 107], [70, 36, 42]], "walls": 3, "look": "plate", "inside": "inside", "holes": [{"side": "+z", "at": [10, -2], "size": [20, 15]}]},
	{"box": [[272, -2, 105.5], [54, 96, 41]], "look": "plate"},
	{"box": [[383, -2, 105.5], [24, 96, 41]], "look": "plate"},
	{"box": [[335, 29, 105.5], [72, 34, 41]], "look": "plate"},
	{"box": [[335, -37, 105.5], [72, 26, 41]], "look": "plate"},
	{"light": [300, 8, 160], "color": "#ff7a58", "energy": 34.0, "range": 70},
	{"light": [352, -18, 158], "color": "#ffb878", "energy": 26.0, "range": 55},
	{"light": [270, -20, 160], "color": "#ff9a68", "energy": 18.0, "range": 50},
	{"light": [330, 2, 106], "color": "#ffcf98", "energy": 22.0, "range": 50},
	{"glow": [[303.3, 6, 106], [0.5, 0.7, 26]], "color": "#ff6a4a", "energy": 2.4},
	{"bits": 110, "on": [[320, -2, 153], [150, 96, 54]], "seed": 31, "looks": ["dark", "plate"], "sides": ["+y", "-y", "+z", "-x", "+x"], "wide": [4, 13], "deep": [0.6, 3]},
	{"bits": 340, "on": [[320, -2, 153], [150, 96, 54]], "seed": 32, "look": "dark", "sides": ["+y", "-y", "+z", "-x", "+x"]},
]

const STERN := [
	# the engine hall, and the block round it
	{"room": [[570, 15, 60], [140, 80, 100]], "walls": 5, "look": "plate", "inside": "inside", "holes": [{"side": "+x", "at": [0, 0], "size": [18, 18]}]},
	{"box": [[570, 85, 60], [140, 60, 260]], "look": "plate"},
	{"box": [[570, -55, 60], [140, 60, 260]], "look": "plate"},
	{"box": [[570, 15, -30], [140, 80, 80]], "look": "plate"},
	{"box": [[570, 15, 150], [140, 80, 80]], "look": "plate"},
	{"box": [[470, 15, 60], [60, 200, 260]], "look": "plate"},
	{"ring": [[446, 15, 60], [7, 208, 268]], "copies": [[94, 0, 0], 3], "thick": 5, "look": "dark"},
	{"box": [[540, -62, 60], [200.8, 7, 260.8]], "look": "stripe"},
	{"ring": [[616, 15, 60], [15, 201.2, 261.2]], "thick": 1.2, "look": "paint"},
	{"text": "GH-07", "at": [494, 78, -70], "side": "-z", "high": 20, "look": "dark"},
	{"text": "GH-07", "at": [494, 78, 190], "side": "+z", "high": 20, "look": "dark"},
	{"windows": [[540, 24, 60], [180, 16, 260]], "sides": ["-z", "+z"], "rows": 3, "every": 6, "pane": [2.0, 1.1], "lit": 0.1, "seed": 41},
	{"box": [[586, 40, -70.2], [44, 50, 0.5]], "look": "rust"},
	{"box": [[520, 115.2, 130], [50, 0.5, 60]], "look": "rust"},
	# tanks in front of it
	{"tube": [[408, 74, -2], 20, 56], "along": "x", "sides": 18, "copies": [[0, 0, 124], 2], "look": "pale"},
	{"tube": [[374, 74, -2], 11, 12], "along": "x", "sides": 18, "end": 20, "copies": [[0, 0, 124], 2], "look": "pale"},
	{"tube": [[408, -76, -2], 20, 56], "along": "x", "sides": 18, "copies": [[0, 0, 124], 2], "look": "pale"},
	{"tube": [[374, -76, -2], 11, 12], "along": "x", "sides": 18, "end": 20, "copies": [[0, 0, 124], 2], "look": "pale"},
	{"tube": [[398, 74, -2], 20.6, 4], "along": "x", "sides": 18, "copies": [[0, 0, 124], 2], "look": "stripe"},
	{"tube": [[398, -76, -2], 20.6, 4], "along": "x", "sides": 18, "copies": [[0, 0, 124], 2], "look": "stripe"},
	# the big bell, which goes all the way in, and four that don't
	{"tube": [[657, 15, 60], 13, 40], "along": "x", "sides": 24, "hollow": 8, "look": "dark", "inside": "burnt"},
	{"tube": [[735, 15, 60], 13, 118], "along": "x", "sides": 32, "hollow": 8, "end": 54, "look": "bell", "inside": "burnt"},
	{"tube": [[791, 15, 60], 54.6, 6], "along": "x", "sides": 32, "hollow": 51, "look": "dark", "inside": "burnt"},
	{"tube": [[654, 80, -2], 11, 30], "along": "x", "sides": 16, "copies": [[0, 0, 124], 2], "look": "dark"},
	{"tube": [[705, 80, -2], 10, 72], "along": "x", "sides": 20, "hollow": 8, "end": 27, "copies": [[0, 0, 124], 2], "look": "bell", "inside": "burnt"},
	{"tube": [[654, -50, -2], 11, 30], "along": "x", "sides": 16, "copies": [[0, 0, 124], 2], "look": "dark"},
	{"tube": [[705, -50, -2], 10, 72], "along": "x", "sides": 20, "hollow": 8, "end": 27, "copies": [[0, 0, 124], 2], "look": "bell", "inside": "burnt"},
	# fins that got rid of the heat. One of them went wherever her wound came from
	{"box": [[545, 170, 60], [160, 110, 3]], "look": "fin"},
	{"box": [[545, -140, 60], [160, 110, 3]], "look": "fin"},
	{"box": [[545, 15, -125], [160, 3, 110]], "look": "fin"},
	{"box": [[520, 15, 212], [90, 3, 44]], "look": "fin"},
	{"box": [[580, 15, 202], [30, 3, 24]], "look": "fin"},
	{"box": [[610, 15, 207], [20, 3, 34]], "look": "fin"},
	{"box": [[470, 172, 60], [5, 116, 9]], "copies": [[37.5, 0, 0], 5], "look": "dark"},
	{"box": [[470, -142, 60], [5, 116, 9]], "copies": [[37.5, 0, 0], 5], "look": "dark"},
	{"box": [[470, 15, -127], [5, 9, 116]], "copies": [[37.5, 0, 0], 5], "look": "dark"},
	{"glow": [[470, 231, 60], [2.2, 2.2, 2.2]], "copies": [[150, 0, 0], 2], "color": "#ff3a2a", "energy": 6.0, "blink": 2.6},
	{"glow": [[470, 15, -186], [2.2, 2.2, 2.2]], "copies": [[150, 0, 0], 2], "color": "#ff3a2a", "energy": 6.0, "blink": 2.6},
	# in the hall: what's left of the drive, to go round
	{"tube": [[590, 15, 24], 7, 70], "along": "y", "sides": 14, "copies": [[0, 0, 72], 2], "look": "cargo_b"},
	{"tube": [[540, 15, 24], 7, 70], "along": "y", "sides": 14, "copies": [[0, 0, 72], 2], "look": "cargo_b"},
	{"box": [[565, 40, 60], [6, 5, 90]], "look": "stripe"},
	{"box": [[565, -12, 60], [6, 5, 90]], "look": "dark"},
	{"ring": [[506.5, 15, 60], [3, 38, 38]], "thick": 4, "look": "stripe"},
	{"light": [600, 36, 60], "color": "#8fd8ff", "energy": 24.0, "range": 70},
	{"light": [530, 0, 60], "color": "#ffb878", "energy": 20.0, "range": 60},
	{"light": [650, 15, 60], "color": "#8fc8ff", "energy": 6.0, "range": 22},
	{"light": [690, 26, 60], "color": "#7fb8ff", "energy": 24.0, "range": 90},
	{"glow": [[505.2, 48, 60], [0.5, 0.8, 80]], "color": "#9fe0ff", "energy": 2.2},
	{"glow": [[540, 62, -70.4], [180, 0.8, 0.5]], "color": "#ff7a3c", "energy": 1.4},
	{"glow": [[540, 62, 190.4], [180, 0.8, 0.5]], "color": "#ff7a3c", "energy": 1.4},
	{"bits": 300, "on": [[540, 15, 60], [200, 200, 260]], "seed": 51, "looks": ["dark", "plate"], "wide": [4, 17], "deep": [0.6, 3.6]},
	{"bits": 900, "on": [[540, 15, 60], [200, 200, 260]], "seed": 52, "looks": ["dark", "plate", "dark"]},
]

## What her rooms and tunnels look like. Each part of the ship has a colour of its own, on the edges of its walls and in its lamps:
## amber for the spine, blue for the holds, green below, white above, violet round the reactor, red in front of the crew's decks.
## Until the reactor runs again there's only what the batteries give: a few red lamps.
const DARK := {"color": "#ff4a30", "energy": 9.0, "every": 46, "shine": 1.1, "on": "!reactor"}
const RIBS := {"every": 13, "thick": 0.6, "look": "dark"}

const KINDS := {
	"tunnel": {"look": "duct", "floor": "grid", "bevel": 3.0, "ribs": [{"every": 9, "thick": 0.5, "look": "dark"}]},
	"spine": {"look": "duct", "floor": "tread", "bevel": 7.0, "edge": "paint_spine", "ribs": [RIBS], "strips": [{"color": "#ffb13c", "energy": 2.2, "on": "reactor", "up": 0.5}, {"color": "#ff3a24", "energy": 1.0, "on": "!reactor", "up": 0.44, "high": 0.2}],
		"lamps": [DARK, {"color": "#ffdca8", "energy": 34.0, "every": 32, "range": 46, "on": "reactor"}]},
	"hold": {"look": "hold", "floor": "tread", "ceiling": "hold", "bevel": 7.0, "edge": "paint_hold", "ribs": [{"every": 19, "thick": 0.7, "wide": 2.0, "look": "dark"}], "strips": [{"color": "#6fc4ff", "energy": 2.4, "on": "reactor", "up": 0.72}, {"color": "#ff3a24", "energy": 1.0, "on": "!reactor", "up": 0.68, "high": 0.2}],
		"lamps": [{"color": "#ff4a30", "energy": 16.0, "every": 60, "shine": 1.1, "on": "!reactor"}, {"color": "#cfe6ff", "energy": 60.0, "every": 38, "range": 80, "on": "reactor"}]},
	"below": {"look": "rusty", "floor": "grid", "bevel": 5.0, "edge": "paint_below", "ribs": [RIBS], "strips": [{"color": "#7dff8a", "energy": 1.8, "on": "reactor", "up": 0.3}],
		"lamps": [{"color": "#ff6a3a", "energy": 11.0, "every": 50, "shine": 1.1, "on": "!reactor"}, {"color": "#c8ffcc", "energy": 40.0, "every": 34, "range": 66, "on": "reactor"}]},
	"above": {"look": "crew", "floor": "tread", "bevel": 4.0, "edge": "paint_above", "ribs": [RIBS], "strips": [{"color": "#dff4ff", "energy": 2.2, "on": "reactor", "up": 0.85}],
		"lamps": [DARK, {"color": "#eef6ff", "energy": 26.0, "every": 34, "range": 60, "on": "reactor"}]},
	"core": {"look": "duct", "floor": "grid"},
	"drop": {"look": "crew", "bevel": 1.6, "edge": "pale", "ribs": [{"every": 9, "thick": 0.35, "look": "stripe"}], "strips": [{"color": "#6fe0ff", "energy": 2.6, "up": 0.5}], "lamps": [{"color": "#bfeaff", "energy": 9.0, "every": 18, "range": 22}]},
	"fore": {"look": "crew", "floor": "tread", "bevel": 7.0, "edge": "paint_fore", "ribs": [{"every": 13, "thick": 0.6, "look": "stripe"}], "strips": [{"color": "#ff5a4a", "energy": 2.0, "up": 0.5}], "lamps": [{"color": "#ffb0a0", "energy": 14.0, "every": 36}]},
}

## Everything one can fly through in her, from the crew's airlock (x -285) to the throat of her engine (x 640).
const HALLS := [
	# what has been open all along
	{"hall": [[35, 22, 12.5], [120, 48, 105]], "id": "hangar", "name": "Hangar bay", "open": true},
	{"hall": [[320, -2, 153], [142, 88, 46]], "id": "wound", "name": "Torn hull", "open": true},
	{"hall": [[345, -8, 127], [20, 15, 12]], "id": "gash", "open": true},
	{"hall": [[335, -6, 107], [64, 30, 36]], "id": "breach", "name": "Torn hull", "open": true},
	{"hall": [[245, 47, 60], [84, 44, 56]], "id": "lock", "name": "Cargo lock", "open": true},
	{"hall": [[570, 15, 60], [130, 70, 90]], "id": "engine", "name": "Engine hall", "open": true},

	# the holds behind the hangar
	{"hall": [[35, 19, 70], [38, 36, 20]], "id": "hold_gate", "like": "tunnel"},
	{"hall": [[35, 21, 117], [114, 50, 82]], "id": "hold", "name": "Hold 1", "like": "hold"},
	{"hall": [[98, 4, 92], [20, 16, 16]], "id": "hold_aft", "like": "tunnel"},
	{"hall": [[118, 0, 75], [28, 28, 58]], "id": "aft_junction", "name": "Aft junction", "like": "spine"},

	# the spine, from the hangar to the reactor
	{"hall": [[133, 0, 60], [14, 16, 16]], "id": "gate_1", "like": "tunnel"},
	{"hall": [[167, 0, 60], [58, 28, 28]], "id": "spine_1", "name": "Spine 1", "like": "spine"},
	{"hall": [[200, 0, 60], [14, 16, 16]], "id": "gate_2", "like": "tunnel"},
	{"hall": [[252.5, 0, 60], [95, 28, 28]], "id": "spine_2", "name": "Spine 2", "like": "spine"},
	{"hall": [[218, 18, 60], [16, 20, 16]], "id": "lock_shaft", "like": "tunnel"},
	{"hall": [[304, 0, 60], [14, 16, 16]], "id": "gate_3", "like": "tunnel"},
	{"hall": [[372.5, 0, 60], [127, 28, 28]], "id": "spine_3", "name": "Spine 3", "like": "spine"},
	{"hall": [[335, -4, 81], [18, 18, 26]], "id": "breach_way", "like": "tunnel"},
	{"hall": [[442, 0, 60], [18, 18, 18]], "id": "gate_4", "like": "tunnel"},

	# the reactor: a shaft round its core
	{"hall": [[455, 15, 60], [12, 130, 136]], "id": "reactor", "name": "Reactor", "like": "core"},
	{"hall": [[488, 15, 60], [12, 130, 136]], "id": "reactor_aft", "like": "core"},
	{"hall": [[471.5, 15, 20], [45, 130, 56]], "id": "reactor_near", "like": "core"},
	{"hall": [[471.5, 15, 100], [45, 130, 56]], "id": "reactor_far", "like": "core"},
	{"hall": [[471.5, 15, 60], [45, 130, 136]], "id": "core", "like": "core", "hollow": true},
	{"hall": [[499, 15, 60], [18, 30, 30]], "id": "bulkhead", "like": "tunnel", "bevel": 5.0},
	{"hall": [[500, 28, 130], [44, 16, 16]], "id": "store_way", "like": "tunnel"},
	{"hall": [[560, 24, 146], [84, 44, 44]], "id": "fuel_store", "name": "Fuel store", "like": "hold"},
	{"hall": [[588, 15, 114], [16, 16, 26]], "id": "store_back", "like": "tunnel"},
	{"hall": [[502, -42, 60], [40, 16, 16]], "id": "coolant_way", "like": "tunnel"},
	{"hall": [[562, -50, 60], [92, 44, 90]], "id": "coolant", "name": "Coolant plant", "like": "below"},
	{"hall": [[598, -24, 88], [14, 16, 14]], "id": "coolant_shaft", "like": "tunnel"},

	# over the hangar
	{"hall": [[70, 54, 136], [16, 24, 16]], "id": "hold_shaft", "like": "tunnel"},
	{"hall": [[20, 70, 136], [150, 20, 28]], "id": "gallery", "name": "Upper gallery", "like": "above"},
	{"hall": [[-30, 70, 88], [16, 16, 80]], "id": "gallery_way", "like": "tunnel"},
	{"hall": [[-22, 70, 44], [32, 14, 14]], "id": "control_way", "like": "tunnel"},
	{"hall": [[35, 74, 20], [100, 28, 70]], "id": "control", "name": "Flight control", "like": "above"},
	{"hall": [[80, 54, 0], [14, 24, 14]], "id": "control_shaft", "like": "tunnel"},

	# and under it
	{"hall": [[-8, -10, 140], [16, 20, 16]], "id": "bilge_shaft", "like": "tunnel"},
	{"hall": [[-8, -26, 134], [16, 18, 40]], "id": "bilge_way", "like": "tunnel"},
	{"hall": [[-20, -28, 90], [80, 26, 70]], "id": "pumps", "name": "Pump room", "like": "below"},
	{"hall": [[44, -28, 76], [60, 14, 14]], "id": "shop_way", "like": "tunnel"},
	{"hall": [[98, -28, 76], [56, 28, 50]], "id": "shop", "name": "Machine shop", "like": "below"},
	{"hall": [[118, -14, 84], [14, 16, 14]], "id": "shop_shaft", "like": "tunnel"},

	# forward, to where the crew lived
	{"hall": [[-32, 4, 96], [28, 16, 16]], "id": "hold_fore", "like": "tunnel"},
	{"hall": [[-58, 0, 78], [28, 28, 64]], "id": "fore_junction", "name": "Fore junction", "like": "spine"},
	{"hall": [[-52, -14, 90], [12, 14, 12]], "id": "pump_shaft", "like": "tunnel"},
	{"hall": [[-80, 0, 60], [24, 18, 18]], "id": "fore_gate", "like": "tunnel"},
	{"hall": [[-154, 0, 60], [128, 28, 28]], "id": "neck", "name": "Neck", "like": "fore"},
	{"hall": [[-222, 0, 60], [14, 20, 20]], "id": "dock_gate", "like": "tunnel"},
	{"hall": [[-256, 10, 60], [58, 86, 104]], "id": "dock", "name": "Forward dock", "like": "fore", "along": "y"},

	# the crew's decks: room for the level's own floors (storeys 1 to 4 and 28 to 29), the way up between them, and their windows
	{"hall": [[-342.9, 10.8, 60], [110.2, 23.6, 176]], "id": "decks", "decks": true, "look": "crew"},
	{"hall": [[-301.2, 74.25, 94.8], [9, 103.5, 9]], "id": "drop", "name": "Drop shaft", "like": "drop"},
	{"hall": [[-296, 130.6, 60], [42.6, 9.4, 150]], "id": "bridge", "decks": true, "look": "crew"},
	{"hall": [[-317.9, 130.6, 37.8], [2.4, 8.2, 63]], "id": "bridge_fore", "decks": true, "look": "dark"},
	{"hall": [[-274.4, 130.6, 37.8], [2.4, 8.2, 63]], "id": "bridge_aft", "decks": true, "look": "dark"},
	{"hall": [[-377.2, 15.75, -29.2], [33, 12.9, 3]], "id": "commons_view", "decks": true, "look": "dark"},
	{"hall": [[-371.2, 11.25, 149.2], [39, 3.9, 3]], "id": "mess_view", "decks": true, "look": "dark"},
]

## And what stands in them.
const INSIDE := [
	# the reactor: a column from the bottom of the shaft to its top, caged, with a collar that wants two power cells
	{"tube": [[471.5, 15, 60], 6.5, 130], "along": "y", "sides": 16, "look": "bell"},
	{"ring": [[471.5, -40, 60], [19, 3, 19]], "along": "y", "copies": [[0, 13, 0], 3], "thick": 2.5, "look": "stripe"},
	{"ring": [[471.5, 44, 60], [19, 3, 19]], "along": "y", "copies": [[0, 13, 0], 3], "thick": 2.5, "look": "stripe"},
	{"box": [[471.5, 15, 60], [18, 13, 18]], "look": "dark"},
	{"box": [[471.5, 22.2, 60], [19, 1.4, 19]], "look": "paint_core"},
	{"box": [[471.5, 7.8, 60], [19, 1.4, 19]], "look": "paint_core"},
	{"box": [[463.4, 15, 51.4], [2.4, 124, 2.4]], "copies": [[16.2, 0, 0], 2], "look": "dark"},
	{"box": [[463.4, 15, 68.6], [2.4, 124, 2.4]], "copies": [[16.2, 0, 0], 2], "look": "dark"},
	{"glow": [[471.5, -24, 60], [14.0, 50, 2.6]], "color": "#c9a2ff", "energy": 3.4, "on": "reactor"},
	{"glow": [[471.5, 52, 60], [14.0, 48, 2.6]], "color": "#c9a2ff", "energy": 3.4, "on": "reactor"},
	{"glow": [[471.5, -24, 60], [2.6, 50, 14.0]], "color": "#c9a2ff", "energy": 3.4, "on": "reactor"},
	{"glow": [[471.5, 52, 60], [2.6, 48, 14.0]], "color": "#c9a2ff", "energy": 3.4, "on": "reactor"},
	{"ring": [[471.5, -20, 60], [45, 1.2, 136]], "along": "y", "copies": [[0, 24, 0], 1], "thick": 5, "look": "deck"},
	{"ring": [[471.5, 50, 60], [45, 1.2, 136]], "along": "y", "thick": 5, "look": "deck"},
	{"light": [455, -20, 20], "color": "#ff4a30", "energy": 16.0, "range": 60, "seen": 120, "on": "!reactor"},
	{"light": [488, 46, 100], "color": "#ff4a30", "energy": 16.0, "range": 60, "seen": 120, "on": "!reactor"},
	{"light": [456, 15, 60], "color": "#9fc8ff", "energy": 7.0, "range": 26, "seen": 120, "on": "!reactor"},
	{"light": [487, 15, 60], "color": "#9fc8ff", "energy": 7.0, "range": 26, "seen": 120, "on": "!reactor"},
	{"light": [471.5, 50, 30], "color": "#c9a2ff", "energy": 60.0, "range": 90, "seen": 160, "on": "reactor"},
	{"light": [471.5, 50, 90], "color": "#c9a2ff", "energy": 60.0, "range": 90, "seen": 160, "on": "reactor"},
	{"light": [471.5, -18, 30], "color": "#c9a2ff", "energy": 60.0, "range": 90, "seen": 160, "on": "reactor"},
	{"light": [471.5, -18, 90], "color": "#c9a2ff", "energy": 60.0, "range": 90, "seen": 160, "on": "reactor"},
	{"text": "REACTOR", "at": [449.1, 32, 60], "side": "+x", "high": 6, "look": "pale"},
	{"text": "FUEL STORE", "at": [493.9, 40, 118], "side": "-x", "high": 3, "look": "pale"},
	{"text": "COOLANT", "at": [493.9, -28, 60], "side": "-x", "high": 4, "look": "pale"},
	{"text": "ENGINES", "at": [493.9, 35, 60], "side": "-x", "high": 5, "look": "pale"},
	{"glow": [[493.8, 51.5, 60], [0.4, 0.6, 130]], "color": "#c9a2ff", "energy": 2.0, "on": "reactor"},
	{"glow": [[449.2, 51.5, 60], [0.4, 0.6, 130]], "color": "#c9a2ff", "energy": 2.0, "on": "reactor"},
	{"glow": [[493.8, -18.5, 60], [0.4, 0.6, 130]], "color": "#c9a2ff", "energy": 2.0, "on": "reactor"},
	{"glow": [[449.2, -18.5, 60], [0.4, 0.6, 130]], "color": "#c9a2ff", "energy": 2.0, "on": "reactor"},

	# signs along the spine: which way to what
	{"box": [[160, 4, 46.45], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "REACTOR >", "at": [160, 4, 46.95], "side": "+z", "high": 3.2, "look": "pale"},
	{"box": [[176, 4, 73.55], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "< REACTOR", "at": [176, 4, 73.05], "side": "-z", "high": 3.2, "look": "pale"},
	{"box": [[186, -4.6, 46.45], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "< HOLDS", "at": [186, -4.6, 46.95], "side": "+z", "high": 3.2, "look": "pale"},
	{"box": [[252, 4, 46.45], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "REACTOR >", "at": [252, 4, 46.95], "side": "+z", "high": 3.2, "look": "pale"},
	{"box": [[252, 4, 73.55], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "HOLDS >", "at": [252, 4, 73.05], "side": "-z", "high": 3.2, "look": "pale"},
	{"box": [[385, 4, 46.45], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "REACTOR >", "at": [385, 4, 46.95], "side": "+z", "high": 3.2, "look": "pale"},
	{"box": [[385, 4, 73.55], [28, 4.6, 0.9]], "look": "dark"},
	{"text": "HOLDS >", "at": [385, 4, 73.05], "side": "-z", "high": 3.2, "look": "pale"},
	{"text": "PUMPS", "at": [131.9, 4, 90], "side": "-x", "high": 3, "look": "pale"},

	# hold 1: what nobody ever came for
	{"stack": [[22, 5.6, 112], [2, 3, 2]], "looks": BOXES, "missing": 0.0, "seed": 61},
	{"stack": [[70, 5.6, 112], [1, 3, 2]], "looks": BOXES, "missing": 0.0, "seed": 62},
	{"stack": [[36, 8.8, 149], [3, 4, 2]], "looks": BOXES, "missing": 0.08, "seed": 63},
	{"box": [[-10, 30, 104], [14, 6, 6]], "look": "cargo_b"},
	{"box": [[56, 33, 98], [6, 6, 14]], "look": "cargo_a"},
	{"box": [[36, 24, 128], [14, 6, 6]], "look": "cargo_c"},
	{"box": [[35, 43.4, 117], [114, 2, 2]], "copies": [[0, 0, 22], 2], "look": "stripe"},
	{"box": [[50, 41.4, 117], [5, 3, 50]], "look": "stripe"},
	{"text": "HOLD 1", "at": [35, 30, 157.9], "side": "-z", "high": 9, "look": "pale"},
	{"text": "SPINE", "at": [91.9, 18, 92], "side": "-x", "high": 4, "look": "pale"},
	{"text": "CREW", "at": [-21.9, 18, 96], "side": "+x", "high": 4, "look": "pale"},

	# the fuel store and the coolant plant
	{"tube": [[540, 24, 154], 6, 44], "along": "y", "sides": 14, "copies": [[18, 0, 0], 3], "look": "cargo_c"},
	{"ring": [[540, 30, 154], [14, 2, 14]], "along": "y", "copies": [[18, 0, 0], 3], "thick": 1.2, "look": "dark"},
	{"tube": [[540, -50, 32], 7, 44], "along": "y", "sides": 14, "copies": [[22, 0, 0], 3], "look": "cargo_d"},
	{"tube": [[562, -64, 84], 4, 92], "along": "x", "sides": 12, "look": "pale"},
	{"tube": [[562, -36, 98], 2.5, 92], "along": "x", "sides": 10, "look": "pale"},
	{"box": [[540, -50, 84], [5, 44, 5]], "copies": [[44, 0, 0], 2], "look": "dark"},

	# flight control: somebody's chairs, and the wall they looked at
	{"box": [[35, 62.5, 4], [70, 5, 5]], "look": "dark"},
	{"box": [[35, 62.5, 22], [50, 5, 5]], "look": "dark"},
	{"glow": [[35, 65.3, 2.6], [64, 0.5, 1.6]], "color": "#6fe0ff", "energy": 1.6, "on": "reactor"},
	{"glow": [[35, 65.3, 20.6], [44, 0.5, 1.6]], "color": "#6fe0ff", "energy": 1.6, "on": "reactor"},
	{"box": [[35, 74, -14.4], [70, 16, 1.2]], "look": "dark"},
	{"glow": [[35, 74, -13.7], [66, 13, 0.3]], "color": "#2f8fb8", "energy": 1.1, "on": "reactor"},
	{"text": "GREY HERON", "at": [35, 74, -13.4], "side": "+z", "high": 6, "look": "pale"},

	# the pumps, and the shop
	{"tube": [[-44, -28, 72], 8, 16], "along": "y", "sides": 16, "copies": [[0, 0, 36], 2], "look": "cargo_d"},
	{"tube": [[-44, -28, 72], 3.5, 26], "along": "y", "sides": 12, "copies": [[0, 0, 36], 2], "look": "pale"},
	{"tube": [[-20, -38, 62], 2.4, 80], "along": "x", "sides": 10, "look": "pale"},
	{"tube": [[-20, -38, 118], 2.4, 80], "along": "x", "sides": 10, "look": "pale"},
	{"stack": [[92, -35.4, 60], [2, 2, 1]], "looks": BOXES, "missing": 0.0, "seed": 64},
	{"box": [[88, -39, 92], [24, 6, 8]], "look": "dark"},
	{"glow": [[88, -35.8, 92], [20, 0.4, 2]], "color": "#8fffa0", "energy": 1.4, "on": "reactor"},
	{"box": [[98, -16.5, 76], [56, 2, 2]], "look": "stripe"},

	# the junction in front of the crew's decks, and the dock behind it
	{"text": "CREW DECKS", "at": [-71.9, 11.3, 60], "side": "+x", "high": 2.4, "look": "pale"},
	{"text": "SEALED", "at": [-71.9, -11.3, 60], "side": "+x", "high": 2.4, "look": "pale"},
	{"box": [[-236, 10, 36], [6, 86, 6]], "copies": [[0, 0, 48], 2], "look": "dark"},
	{"box": [[-236, -6, 36], [7, 5, 7]], "copies": [[0, 0, 48], 2], "look": "stripe"},
	{"box": [[-236, 30, 36], [7, 5, 7]], "copies": [[0, 0, 48], 2], "look": "stripe"},
	{"box": [[-236, 30, 60], [4, 4, 42]], "look": "dark"},
	{"box": [[-236, -8, 60], [4, 4, 42]], "look": "dark"},
	{"ring": [[-284.2, 10, 60], [2.4, 20, 20]], "along": "x", "thick": 3, "look": "stripe"},
	{"box": [[-284.2, 26, 60], [2, 7, 56]], "look": "dark"},
	{"text": "CREW DECKS", "at": [-283.1, 26, 60], "side": "+x", "high": 4, "look": "pale"},
	{"glow": [[-284.4, 21.4, 60], [1.0, 0.7, 16]], "color": "#7dff8a", "energy": 2.4, "on": "dock_free", "copies": [[0, -22.8, 0], 2]},
	{"glow": [[-284.4, 21.4, 48.5], [1.0, 0.7, 6]], "color": "#ff4a30", "energy": 2.0, "on": "!dock_free", "copies": [[0, -22.8, 0], 2]},
	{"glow": [[-284.4, 21.4, 71.5], [1.0, 0.7, 6]], "color": "#ff4a30", "energy": 2.0, "on": "!dock_free", "copies": [[0, -22.8, 0], 2]},

	# what has to be found: where the cells go, and the panels of the two locks
	{"ring": [[462.2, 15, 60], [0.8, 7.6, 7.6]], "along": "x", "thick": 1.1, "look": "stripe"},
	{"ring": [[480.8, 15, 60], [0.8, 7.6, 7.6]], "along": "x", "thick": 1.1, "look": "stripe"},
	{"glow": [[462.3, 19.6, 60], [0.5, 0.5, 8]], "color": "#7dff6a", "energy": 3.0},
	{"glow": [[462.3, 10.4, 60], [0.5, 0.5, 8]], "color": "#7dff6a", "energy": 3.0},
	{"glow": [[480.7, 19.6, 60], [0.5, 0.5, 8]], "color": "#7dff6a", "energy": 3.0},
	{"glow": [[480.7, 10.4, 60], [0.5, 0.5, 8]], "color": "#7dff6a", "energy": 3.0},
	{"light": [457, 15, 60], "color": "#b8ffb0", "energy": 5.0, "range": 20, "seen": 140},
	{"light": [486, 15, 60], "color": "#b8ffb0", "energy": 5.0, "range": 20, "seen": 140},
	{"box": [[84.4, 74, 20], [1.0, 9, 12]], "look": "dark"},
	{"ring": [[84.2, 74, 20], [1.2, 9.6, 12.6]], "along": "x", "thick": 0.8, "look": "stripe"},
	{"text": "LOCK 1", "at": [83.8, 81, 20], "side": "-x", "high": 3, "look": "pale"},
	{"light": [78, 76, 20], "color": "#7fe6ff", "energy": 8.0, "range": 20, "seen": 120, "on": "reactor"},
	{"box": [[-29, -27, 124.4], [31, 9, 1.0]], "look": "dark"},
	{"ring": [[-20, -27, 124.2], [12.6, 9.6, 1.2]], "along": "z", "thick": 0.8, "look": "stripe"},
	{"text": "LOCK 2", "at": [-35, -27, 123.9], "side": "-z", "high": 3, "look": "pale"},
	{"light": [-20, -25, 118], "color": "#7fe6ff", "energy": 8.0, "range": 20, "seen": 120, "on": "reactor"},
]

const HULLS := {
	"freighter": {"name": "Freighter", "theme": "derelict", "parts": BOW + NECK + HANGAR + CARGO + WOUND + STERN, "kinds": KINDS, "halls": HALLS, "inside": INSIDE},
}
