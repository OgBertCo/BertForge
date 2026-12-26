extends RefCounted
## Pictures for the ability slots (BERT-FORGE §13.1). One recipe makes both versions: square pixels for
## voxel characters, ink and flat colour for Chibi no Americano ones. After a change, paint them again:
##   godot --headless --path . res://forge/tools/gen_icons.tscn
##
## A recipe is a list of shapes, painted in order on a square of 48, y down. Each has a colour "c" and one of
##   "poly": [[x, y], ...]          "dot": [x, y, r]            "oval": [x, y, rx, ry, turn]
##   "line": [[x, y], ...], "w": r or [r at the start, r at the end]
##   "ring": [x, y, r, w]           "all": [shape, shape...]    several shapes joined into one
## and may have
##   "round": r     softer corners      "turn": [degrees, x, y]   turned round a point
##   "on": true     a mark on what is already there: no outline or shade, and it can't spill over
##   "cut": true    takes away instead of adding

const ICONS := {
	"frag_grenade": [
		{"c": "#c9cfdb", "line": [[27, 11], [35, 14], [39, 27]], "w": 1.7},
		{"c": "#7b9a45", "oval": [23, 30, 12, 13.5, 0]},
		{"c": "#46602a", "line": [[8, 25], [38, 25]], "w": 0.9, "on": true},
		{"c": "#46602a", "line": [[8, 34], [38, 34]], "w": 0.9, "on": true},
		{"c": "#46602a", "line": [[19, 14], [18, 46]], "w": 0.9, "on": true},
		{"c": "#46602a", "line": [[28, 14], [29, 46]], "w": 0.9, "on": true},
		{"c": "#8d94a6", "poly": [[18, 9], [28, 9], [29, 17], [17, 17]], "round": 0.8},
		{"c": "#ffc94a", "ring": [12, 9, 4.6, 1.3]},
	],
	"dash": [
		{"c": "#1f86ad", "poly": [[4, 13], [10, 13], [20, 24], [10, 35], [4, 35], [13, 24]], "round": 0.6},
		{"c": "#3de0ff", "poly": [[17, 6], [27, 6], [43, 24], [27, 42], [17, 42], [32, 24]], "round": 0.6},
	],
}
