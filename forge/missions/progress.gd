class_name Progress
extends RefCounted
## Experience, levels and upgrades between missions (BERT-FORGE §7.10). A game that has a table called
## "upgrades" in its manifest has all of it; without one, nothing here does anything.
##   UPGRADES {id: {name, desc, group, ranks, cost, money, level, needs, who, and what it changes}}
##   LEVELS   {first, more, max, points, shared, respec}     XP {minion, miniboss, boss, objective, optional, mission, again}
## What an upgrade changes, all of it once per rank:
##   add {"hp": 15}  mult {"speed": 0.05}  set {"dodge_roll": true}      keys of the character's row (or MOVEMENT)
##   weapons {"pistol": {"damage": 0.1}}    a weapon, its type, its ammo, or "*" for all; shares, like mult
##   abilities {"dash": {"cooldown": -0.2}}
##   give {"weapons": ["rifle"], "ability": ["barrier", 5]}              in the start kit, or in a slot
##   perk "second_wind"                                                  an ability that runs without a slot
## Every character has levels of their own ("shared": true: one for all). There are two books: the story's,
## which is saved with the story, and one for everything else, in the slot's progress.dat.

const SAVE_PATH := "user://progress.dat"
const LEVELS := {"first": 100, "more": 50, "max": 20, "points": 1, "shared": false, "respec": true}
const XP := {"minion": 10, "miniboss": 40, "boss": 150, "objective": 40, "optional": 60, "mission": 100, "again": 0.5}
## What a character's row means when it says nothing.
const PLAIN := {"hp": 100.0, "gauge": 100.0, "armor": 1.0, "speed": 1.0, "melee": 1.0, "melee_armor": 1.0, "kick": 16.0, "kick_push": 1.0, "noise": 1.0, "steps": 1.0,
	"synth_bonus": 1.0, "start_ammo": 0.4, "walk": ForgePlayer.WALK, "sprint": ForgePlayer.SPRINT, "ads_speed": ForgePlayer.ADS_SPEED,
	"jump": ForgePlayer.JUMP, "gravity": ForgePlayer.GRAVITY}

static var save_path := SAVE_PATH      # tests point this elsewhere so they never touch the real one
static var in_story := false            # which book is open
static var story_book := {}
static var _free_book := {}
static var _read := false


## Does this game have upgrades?
static func on() -> bool:
	return not Registry.upgrades.is_empty()


static func rules() -> Dictionary:
	return LEVELS.merged(Registry.upgrade_levels, true)


static func worth(what: String) -> float:
	return float(Registry.upgrade_xp.get(what, XP.get(what, 0)))


# ------------------------------------------------------------------ the books

static func _book() -> Dictionary:
	if in_story:
		return story_book
	if not _read:
		_read = true
		_free_book = SafeFile.read(save_path)
	return _free_book


## Whoever `who` is, this is where their experience is: {xp, extra, ranks}.
static func page(who: String) -> Dictionary:
	var k := "all" if rules().shared == true else who
	var b := _book()
	if not b.has(k):
		b[k] = {"xp": 0, "extra": 0, "ranks": {}}
	return b[k]


## The story's book waits for the story to be saved.
static func _keep() -> void:
	if in_story:
		return
	SafeFile.write(save_path, _free_book)


## Reads the file again (after pointing save_path somewhere else).
static func read_again() -> void:
	_read = false


# ------------------------------------------------------------------ levels

## Experience it takes to get from a level to the next.
static func step(at_level: int) -> int:
	var r := rules()
	return int(r.first) + int(r.more) * (at_level - 1)


static func level(who: String) -> int:
	return _measure(int(page(who).xp))[0]


## The level somebody with so much experience has.
static func level_at(xp: int) -> int:
	return _measure(xp)[0]


## {level, have, need}: how far into its level somebody is. need = 0 at the top.
static func standing(who: String) -> Dictionary:
	var m := _measure(int(page(who).xp))
	return {"level": m[0], "have": m[1], "need": m[2]}


static func _measure(xp: int) -> Array:
	var l := 1
	while l < int(rules().max) and xp >= step(l):
		xp -= step(l)
		l += 1
	return [l, xp if l < int(rules().max) else 0, step(l) if l < int(rules().max) else 0]


## Adds experience and returns how many levels that was.
static func add_xp(who: String, n: int) -> int:
	if n <= 0 or not on():
		return 0
	var was := level(who)
	page(who).xp = int(page(who).xp) + n
	_keep()
	return level(who) - was


## Points without a level, as a reward.
static func add_points(who: String, n: int) -> void:
	page(who).extra = int(page(who).extra) + n
	_keep()


## Points not spent yet.
static func points(who: String) -> int:
	var spent := 0
	for id: String in page(who).ranks:
		if Registry.upgrades.has(id):              # the game may have dropped one since: its points come back
			for r in rank(who, id):
				spent += cost(id, r)
	return (level(who) - 1) * int(rules().points) + int(page(who).extra) - spent


# ------------------------------------------------------------------ upgrades

## Those a character can have, in the table's order.
static func offered(who: String) -> Array:
	return Registry.upgrades.keys().filter(func(id: String) -> bool:
		var w: Array = Registry.upgrades[id].get("who", [])
		return w.is_empty() or w.has(who))


static func rank(who: String, id: String) -> int:
	return mini(int(page(who).ranks.get(id, 0)), ranks_of(id))


static func ranks_of(id: String) -> int:
	return int(Registry.upgrades.get(id, {}).get("ranks", 1))


## Points for the rank after `have`. "cost" is one number, or one for each rank.
static func cost(id: String, have: int) -> int:
	return _each(Registry.upgrades[id].get("cost", 1), have)


## Money for it on top, in the story.
static func price(id: String, have: int) -> int:
	return _each(Registry.upgrades[id].get("money", 0), have) if in_story else 0


static func _each(v: Variant, i: int) -> int:
	return int((v as Array)[mini(i, (v as Array).size() - 1)]) if v is Array else int(v)


## True if nothing but points or money is missing for the next rank.
static func only_short(who: String, id: String) -> bool:
	var u: Dictionary = Registry.upgrades.get(id, {})
	var have := rank(who, id)
	return offered(who).has(id) and have < ranks_of(id) and level(who) >= int(u.get("level", 1)) and ([u.needs] if u.get("needs", []) is String else u.get("needs", [])).all(func(n: String) -> bool: return rank(who, n) > 0)


## Why the next rank can't be had yet, "" if it can.
static func refusal(who: String, id: String) -> String:
	var u: Dictionary = Registry.upgrades.get(id, {})
	var have := rank(who, id)
	if u.is_empty() or not offered(who).has(id):
		return Lang.t("Not for %s", Registry.character(who).get("name", who))
	if have >= ranks_of(id):
		return Lang.t("You have all of it")
	if level(who) < int(u.get("level", 1)):
		return Lang.t("From level %d", int(u.level))
	for n: String in ([u.needs] if u.get("needs", []) is String else u.get("needs", [])):
		if rank(who, n) < 1:
			return Lang.t("First: %s", Registry.upgrades.get(n, {}).get("name", n))
	if points(who) < cost(id, have):
		return Lang.n("Takes %d point", "Takes %d points", cost(id, have))
	if Life.money < price(id, have):
		return Lang.t("Costs %d", price(id, have))
	return ""


static func buy(who: String, id: String) -> bool:
	if refusal(who, id) != "":
		return false
	var have := rank(who, id)
	if price(id, have) > 0:
		Life.spend(price(id, have))
	page(who).ranks[id] = have + 1
	_keep()
	Story.emit_event("upgraded", {"id": id, "who": who, "rank": have + 1})
	return true


## Every point back, to spend another way. Money stays spent.
static func give_back(who: String) -> void:
	page(who).ranks = {}
	_keep()


## Forgets somebody's experience, or with no name everybody's.
static func reset(who := "") -> void:
	if who == "":
		_book().clear()
	else:
		_book().erase("all" if rules().shared == true else who)
	_keep()


# ------------------------------------------------------------------ what they do

## Puts everything somebody has bought into their row, before the player is made from it.
static func equip(profile: Dictionary, who: String) -> void:
	if not on():
		return
	for id: String in offered(who):
		if rank(who, id) > 0:
			add_to(profile, Registry.upgrades[id], rank(who, id))


## Puts `n` ranks of one row into a character's. The game modes' perks use the same words as upgrades.
static func add_to(profile: Dictionary, u: Dictionary, n: int) -> void:
	for k: String in u.get("add", {}):
		profile[k] = _plain(profile, k) + float(u.add[k]) * n
	for k: String in u.get("mult", {}):
		profile[k] = _plain(profile, k) * maxf(1.0 + float(u.mult[k]) * n, 0.05)
	for k: String in u.get("set", {}):
		profile[k] = u.set[k]
	for w: String in u.get("weapons", {}):              # [which weapons, {key: share}]
		_more(profile, "tuned_weapons", [w, _shares(u.weapons[w], n)])
	for a: String in u.get("abilities", {}):
		_more(profile, "tuned_abilities", [a, _shares(u.abilities[a], n)])
	var give: Dictionary = u.get("give", {})
	for w: String in give.get("weapons", []):
		profile["start_weapons"] = (profile.get("start_weapons", ["fists"]) as Array) + [w]
		_more(profile, "gifts", w)
	if give.has("ability"):
		var slots: Array = (profile.get("abilities", []) as Array).duplicate()
		while slots.size() < 5:
			slots.append("")
		slots[clampi(int(give.ability[1]), 1, 5) - 1] = give.ability[0]
		profile["abilities"] = slots
	if str(u.get("perk", "")) != "":
		_more(profile, "perks", [u.perk, n])


static func _more(profile: Dictionary, k: String, what: Variant) -> void:
	profile[k] = (profile.get(k, []) as Array) + [what]


## Somebody's full health with all that.
static func full_hp(who: String) -> float:
	var p := Registry.character(who)
	equip(p, who)
	return float(p.get("hp", 100.0))


static func _plain(profile: Dictionary, k: String) -> float:
	return float(profile.get(k, Registry.movement.get(k, PLAIN.get(k, 1.0))))


static func _shares(d: Dictionary, n: int) -> Dictionary:
	var out := {}
	for k: String in d:
		out[k] = float(d[k]) * n
	return out


## A weapon's row with the upgrades of whoever holds it.
static func tuned_weapon(row: Dictionary, profile: Dictionary) -> Dictionary:
	for t: Array in profile.get("tuned_weapons", []):
		if t[0] in ["*", row.get("key", ""), row.get("type", "hitscan"), row.get("ammo", "")]:
			_scale(row, t[1])
	return row


static func tuned_ability(row: Dictionary, profile: Dictionary) -> Dictionary:
	for t: Array in profile.get("tuned_abilities", []):
		if t[0] in ["*", row.get("key", "")]:
			_scale(row, t[1])
	return row


## Numbers grow by their share, also the ones of a combo's moves and of what a launcher throws.
## Whole numbers stay whole, and change by at least one.
static func _scale(row: Dictionary, shares: Dictionary) -> void:
	for k: String in shares:
		var by := float(shares[k])
		for d: Variant in [row, row.get("projectile", {})] + row.get("combo", []):
			if not d is Dictionary or not d.has(k):
				continue
			if d[k] is int:
				var step_ := roundi(float(d[k]) * by)
				d[k] = maxi(int(d[k]) + (step_ if step_ != 0 else signi(roundi(signf(by)))), 1)
			elif d[k] is float:
				d[k] = float(d[k]) * maxf(1.0 + by, 0.05)
		if k == "damage" and (row.get("projectile", {}) as Dictionary).has("blast"):
			row.projectile["blast"] = float(row.projectile.blast) * (1.0 + by)


# ------------------------------------------------------------------ earning it

## What an enemy is worth: "xp" in its row, or by its rank.
static func bounty(kind: String) -> int:
	var d: Dictionary = Registry.enemies.get(kind, {})
	if d.has("xp"):
		return int(d.xp)
	return int(worth("boss" if d.get("boss", false) == true else str(d.get("rank", "minion"))))


## A mission's pay: what was earned on the way and for finishing it. Playing it again pays a share.
static func pay(earned: int, meta: Dictionary, first: bool) -> int:
	return roundi((earned + float(meta.get("xp", worth("mission")))) * (1.0 if first else worth("again")))
