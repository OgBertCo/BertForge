extends RefCounted
## Games in waves (docs/ENGINE.md §7.14): a level with the objective {"type": "waves"} is one, and buying points in it take
## the points that hits and kills pay.

## Numbers for every such level here, instead of the engine's (WaveGame.RULES). A level's objective can have its own again.
const RULES := {
	"music": {"rest": "list:dread", "wave": "list:siege", "boss": "list:boss"},
}

## What a buying point with "sell": "perk" can have. A perk lasts until the game is over and works like an upgrade: "add",
## "mult", "set", "weapons", "abilities", and "perk" for an ability that runs without a slot (upgrades.gd).
const PERKS := {
	"thick_skin": {"name": "Thick skin", "price": 2500, "glyph": "+", "color": "#ff6a5a", "add": {"hp": 60}, "desc": "60 more health"},
	"fast_hands": {"name": "Fast hands", "price": 2000, "glyph": ">>", "color": "#5ad0ff", "weapons": {"*": {"reload": -0.4}}, "desc": "reload in little more than half the time"},
	"long_stride": {"name": "Long stride", "price": 1500, "glyph": "^", "color": "#8fe388", "mult": {"speed": 0.12}, "desc": "12% quicker on your feet"},
	"hot_loads": {"name": "Hot loads", "price": 3000, "glyph": "!", "color": "#ffb03a", "weapons": {"*": {"damage": 0.25}}, "desc": "a quarter more damage from everything you hold"},
	"second_wind": {"name": "Second wind", "price": 3500, "glyph": "II", "color": "#c87bff", "perk": "second_wind", "desc": "the hit that would have dropped you doesn't, once"},
}
