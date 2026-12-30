extends RefCounted
## What this game sounds like, besides what the engine has (docs/ENGINE.md §13.2).
##
## RECIPES  sounds made in code, by key: new ones, or others for the engine's keys (they're in forge/core/sfx.gd, how a recipe
##          works is in forge/core/sound_synth.gd). A recording game/assets/sfx/<key>.ogg comes before either.
## PIECES   pieces of music made in code, played as "synth:<name>" (forge/core/music_pieces.gd says how they're written)
## LISTS    pieces that go together, played one after the other as "list:<name>". The engine's own are calm, chill, tension, combat,
##          eerie, dread, siege and boss; a list of the same name here takes its place. Recordings: "res://game/assets/music/x.ogg", or
##          just put them there as calm_1.ogg, combat_drums.ogg...: a file joins the list its name begins with.
## Every sound and every piece can be heard with forge/tools/sound_board.tscn.

const RECIPES := {}

const PIECES := {}

const LISTS := {
	"diner": ["porch", "lounge", "dusk"],          # The Americano
	"cold": ["lantern", "hollow", "drift"],        # Whiteout
}
