extends RefCounted
## What a place looks like (docs/ENGINE.md §10.5). "pattern" is one of: 0 concrete 1 tiles 2 planks
## 3 brick 4 lab panels 5 tread 6 grate 7 carpet 8 hazard 9 padding 10 checker 11 corrugated
## 12 ceiling panels 13 grass 14 dirt.

const DEFAULT := "blockout"

const THEMES := {
	# plain on purpose: judge the rooms first, dress them later
	"blockout": {"name": "Blockout",
		"wall": {"pattern": 0, "a": "#c0c4cc", "b": "#b2b7c0", "accent": "#5ab0ff", "band_h": 1.0},
		"floor": {"pattern": 10, "a": "#8a919e", "b": "#7c8390", "rough": 0.8},
		"ceiling": {"pattern": 0, "a": "#b0b4bc", "b": "#a6abb4"},
		"roof": {"pattern": 0, "a": "#8a909c", "b": "#7a808c"},
		"low_wall": {"pattern": 0, "a": "#7aa4cc", "b": "#7098c0"},
		"env": {"sky_top": "#3a6ab0", "sky_horizon": "#c8d8ec", "ground": "#5a606c", "ambient": "#b8c4d8",
			"ambient_energy": 0.65, "sun": "#fff4e0", "sun_energy": 1.1, "sun_angle": [-50, 35]},
		"light": {"color": "#fff4e4", "energy": 2.0, "range": 10.0}},
}
