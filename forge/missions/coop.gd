class_name Coop
extends RefCounted
## Playing missions with others, over the net or with companions (BERT-FORGE §16.4): its numbers, and which levels are fit
## for it. A game can have others in COOP of its manifest, and a level says "coop": false if it's for one player only.

const RULES := {
	"on": true,                  # false: this game's missions are for one player
	"most": 4,                   # players in one mission
	"wait": 20.0,                # seconds the host waits for the others to load
	"foes": 0.25,                # enemies are tougher by this share for every other player
	"down": 30.0,                # seconds somebody lies on the floor before it's over for them
	"help": 1.6,                 # seconds it takes to get them up again
	"health": 0.4,               # the share of their health they get up with
	"back": 40.0,                # seconds after which somebody who wasn't helped comes back, if anybody still stands (0: never)
}


static func num(k: String) -> float:
	return float(Registry.coop.get(k, RULES.get(k, 0.0)))


static func on() -> bool:
	return Registry.coop.get("on", RULES.on) == true


## Why a level can't be played online, "" if it can.
static func refusal(d: LevelData) -> String:
	if d == null:
		return Lang.later("There is no such level")
	if not on() or d.meta.get("coop", true) == false:
		return Lang.later("This one is for one player")
	if d.mode() != "mission":
		return Lang.later("This isn't a mission")
	if d.meta.get("stealth", false) == true or Registry.stealth.get("everywhere", false) == true:
		return Lang.later("Sneaking is for one player")
	return ""


## How much tougher an enemy is with so many players.
static func toughness(players: int) -> float:
	return 1.0 + num("foes") * maxi(players - 1, 0)
