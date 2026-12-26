extends RefCounted
## The letters this game adds to the level format: which one stands for which enemy, weapon or prop.
## The engine's own letters (docs/ENGINE.md §10.2) can't be used again; it says so when one is.

const ENEMY_FOR := {
	"e": "guard", "k": "runner",
}

const PICKUP_FOR := {
	"7": "pistol", "G": "shotgun",
}

const PROP_FOR := {
	"b": "crate", "0": "crate_stack", "r": "locker", "z": "table",
}
