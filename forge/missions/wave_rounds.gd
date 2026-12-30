class_name WaveRounds
extends RefCounted
## Waves that aren't like the others (BERT-FORGE §7.14): a rush, a firing line, the lights going out, a few elites. A row says
## what's different about one. A game changes them, or adds its own, in ROUNDS of its "waves" table; "off": true takes one away.
##   who       "melee", "ranged" or a list of enemy ids: only those of the level's "kinds" come (everybody)
##   count, health, at_once    times as many, as tough, as many on their feet together
##   every     seconds between two of them (the rules')      speed     times as quick
##   elite     this share of them are elites (0 to 1)        dark      true: the lights are out until it's over
##   weather   a kind of weather for as long as it lasts     pay       points are worth so many times as much
##   from      not before this wave

const ROWS := {
	"rush": {"name": "Rush", "hint": "No guns. A great many teeth.", "glyph": ">>", "who": "melee", "count": 1.5, "health": 0.7, "speed": 1.12, "every": 0.45, "at_once": 1.35},
	"line": {"name": "Firing line", "hint": "They're all armed. Find something to stand behind.", "glyph": "=", "who": "ranged", "count": 0.85, "from": 4},
	"blackout": {"name": "Blackout", "hint": "The lights are out until they are.", "glyph": "o", "dark": true, "count": 0.85, "pay": 1.5},
	"elite": {"name": "Elite guard", "hint": "Only a few, and every one of them the best they have.", "glyph": "^", "elite": 1.0, "count": 0.34, "every": 2.2, "pay": 1.5, "from": 6},
}


static func rows() -> Dictionary:
	var out := {}
	for id: String in ROWS.keys() + Registry.wave_rounds.keys():
		var r: Dictionary = (ROWS.get(id, {}) as Dictionary).merged(Registry.wave_rounds.get(id, {}), true)
		if r.get("off", false) != true:
			out[id] = r
	return out


## The row of one, {} for an ordinary wave.
static func row(id: String) -> Dictionary:
	return rows().get(id, {}) if id != "" else {}


## Those of `kinds` (rows with "kind") that this round is for.
static func suited(r: Dictionary, kinds: Array) -> Array:
	var who: Variant = r.get("who", "")
	return kinds.filter(func(k: Dictionary) -> bool:
		if who is Array:
			return (who as Array).has(k.kind)
		var bites: bool = (Registry.enemies.get(str(k.kind), {}) as Dictionary).get("melee", false) == true
		return bites if str(who) == "melee" else (not bites if str(who) == "ranged" else true))


## Which one wave `n` is, "" for none: every "round_every" waves from "round_from" on, never a boss's wave. `had`: what they have
## had already, it takes turns with all the others before one comes again.
static func pick(rules: Dictionary, n: int, had: Array) -> String:
	var every := int(rules.get("round_every", 0))
	var from := int(rules.get("round_from", 3))
	if every <= 0 or n < from or (n - from) % every != 0 or WaveGame.has_boss(rules, n):
		return ""
	var all := rows()
	var wanted: Array = rules.rounds if rules.get("rounds") is Array else all.keys()
	var open := WaveGame.kinds_at(rules, n)
	var fit := wanted.filter(func(k: String) -> bool:
		return all.has(k) and n >= int(all[k].get("from", 1)) and not suited(all[k], open).is_empty())
	if fit.is_empty():
		return ""
	var fresh := fit.filter(func(k: String) -> bool: return not had.has(k))
	if fresh.is_empty():
		var last: String = had.back()
		had.clear()
		fresh = fit.filter(func(k: String) -> bool: return k != last)
		if fresh.is_empty():
			fresh = fit
	var id: String = fresh.pick_random()
	had.append(id)
	return id
