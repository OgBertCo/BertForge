extends RefCounted
## Games in waves (docs/ENGINE.md §7.14): a level with the objective {"type": "waves"} is one, and buying points in it take
## the points that hits and kills pay.

## Numbers for every such level here, instead of the engine's (WaveGame.RULES): "start" points, "kill", "break" between two
## waves in seconds, "count" enemies in the first and how many more each time ("grow")...
const RULES := {
	#"music": {"rest": "list:dread", "wave": "list:siege", "boss": "list:boss"},
}

## Every third wave is different: "rush", "line", "blackout" and "elite" are there already (WaveRounds.ROWS). Change one, take one away
## ("off": true), or add your own; a level can name the ones it wants ("rounds": ["rush", "fog"]).
const ROUNDS := {
	#"fog": {"name": "Fog", "hint": "Listen.", "glyph": "~", "weather": "fog", "count": 0.8, "pay": 1.25},
}

## What enemies leave lying there now and then: "double", "fury", "full", "clear", "mend" and "sale" (WaveBoons.ROWS), and yours.
const POWERUPS := {
	#"vest": {"name": "Vests for everybody", "glyph": "#", "color": "#4f9bff", "armor": 100.0, "share": 0.5},
}

## What a buying point with "sell": "perk" can have. A perk lasts until the game is over and works like an upgrade.
const PERKS := {
	#"thick_skin": {"name": "Thick skin", "price": 2500, "glyph": "+", "color": "#ff6a5a", "add": {"hp": 60}, "desc": "60 more health"},
	#"fast_hands": {"name": "Fast hands", "price": 2000, "glyph": ">>", "color": "#5ad0ff", "weapons": {"*": {"reload": -0.4}}, "desc": "reload much quicker"},
}
