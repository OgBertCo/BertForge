class_name Layers
extends RefCounted
## Physics layer bits (BERT-FORGE §2). Values, not layer numbers.

const WORLD := 1
const PLAYER := 2
const ACTOR := 4          # enemies, bots, NPCs, escorts
const INTERACT := 8
const BARRIER := 16
const CORPSE := 32        # ragdolls, dropped guns
const SNAG := 64          # blocks movement only (decor, clutter)
const VEHICLE := 128      # what can be driven: stops people and shots, but nobody's view of somebody
const BOARDS := 256       # planks across an opening (Boards): stop everybody, but no shot goes astray on them

## What a bullet can hit.
const SHOT_MASK := WORLD | PLAYER | ACTOR | CORPSE | BARRIER | VEHICLE
## What a moving body collides with.
const MOVE_MASK := WORLD | ACTOR | SNAG | BARRIER | VEHICLE | BOARDS

## Render layers
const R_WORLD := 1
const R_VIEWMODEL := 2
const R_TP_BODY := 4
const R_ACTOR := 8          # people and creatures: decals on the floor don't climb their legs
