extends RefCounted
## Things that stand around (docs/ENGINE.md §10). The key is the model's name in game/assets/vox/props,
## or a recipe in sculpts.gd. "hp": 0 can't be broken. "cover": enemies hide behind it.
## Somewhere to get warm (§7.15): "warm": {"range": 5, "degrees": 45}, and "fire": {"lit": true, "y": 0.3, "smoke": true} if it burns.

const GROUPS := ["Vehicles", "Furniture", "Storage"]

const PROPS := {
	"crate": {"name": "Crate", "group": "Storage", "hp": 70.0, "color": "#a0804a", "cover": true},
	"crate_stack": {"name": "Crate stack", "group": "Storage", "hp": 0.0, "color": "#a0804a", "solid": true, "cover": true},
	"locker": {"name": "Locker", "group": "Furniture", "hp": 120.0, "color": "#5a7a9a", "metal": true, "cover": true},
	"table": {"name": "Table", "group": "Furniture", "hp": 50.0, "color": "#a08060"},
}
