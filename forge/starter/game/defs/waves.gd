extends RefCounted
## Games in waves (docs/ENGINE.md §7.14): a level with the objective {"type": "waves"} is one, and buying points in it take
## the points that hits and kills pay.

## Numbers for every such level here, instead of the engine's (WaveGame.RULES): "start" points, "kill", "break" between two
## waves in seconds, "count" enemies in the first and how many more each time ("grow")...
const RULES := {}

## What a buying point with "sell": "perk" can have. A perk lasts until the game is over and works like an upgrade.
const PERKS := {
	#"thick_skin": {"name": "Thick skin", "price": 2500, "glyph": "+", "color": "#ff6a5a", "add": {"hp": 60}, "desc": "60 more health"},
	#"fast_hands": {"name": "Fast hands", "price": 2000, "glyph": ">>", "color": "#5ad0ff", "weapons": {"*": {"reload": -0.4}}, "desc": "reload much quicker"},
}
