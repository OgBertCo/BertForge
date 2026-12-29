class_name RoyaleGame
extends Node
## Battle royale (BERT-FORGE §16.5): everybody jumps from an airship over one big level with nothing in their hands, looks
## for something to fight with, and a ring closes in on them (ClosingRing) until one is left, or one pair. Whoever falls
## is out, leaves what they carried, and can watch the others (Spectator). A row of ArenaMatch.MODES with "royale": true
## is played like this; its "squad" says how many are on the same side.
## Online the host says what lies where and who is out; everything else follows from one number and the time (`t`).
## A mode's bots are RoyaleBots.

## Any of these can be another in the manifest's ROYALE, or in a level's "royale": {...}.
const RULES := {
	"start": "fists",            # fists: what they need lies about | own: with their character's own weapons
	"from": "air",               # air: from the airship | ground: at the level's places to start
	"height": 92.0,              # metres: how high the airship flies
	"flight": 26.0,              # seconds from one end of the level to the other
	"share": 0.88,               # of the places for loot (O) that have something
	"loot": {},                  # weapon -> how common it is; {}: every gun that levels can have, all alike
	"slots": 5,                  # so many guns and items they can carry (Belt); 0: everything they find
	"tiers": {"b": 60, "a": 29, "s": 11},        # how common each tier of a gun is (Tiers); {}: they are what they are
	"uniques": 2,                # so many guns that are one of a kind (tier sss) in the whole level
	"aid": {},                   # item that heals or shields -> how common; {}: all that can be carried, as common as they say
	"vehicles": 0.7,             # of the vehicles the level has, so many are there, others every time (0: none, 1: all of them)
	"spill": true,               # whoever falls leaves what they had
	"spare": 0.5,                # of their damage is what bots do to each other: or it would be over before the ring has closed
	"far": true,                 # bots nobody can see are played by numbers (FarPlay); false: all of them are real, all the time
	# the ring: seconds it waits and closes, how large it then is (1: half the level's longer side), health a second outside
	"stages": [
		{"wait": 85, "close": 45, "size": 0.62, "hurt": 2},
		{"wait": 40, "close": 35, "size": 0.38, "hurt": 3},
		{"wait": 30, "close": 30, "size": 0.21, "hurt": 5},
		{"wait": 25, "close": 25, "size": 0.1, "hurt": 8},
		{"wait": 18, "close": 30, "size": 0.0, "hurt": 12},
	],
}
const SPOT := "O"                 # a level's places for loot; option "loot": one of KINDS
const KINDS := {
	"rich": "In a battle royale two guns with rounds for them lie here, and the rare ones aren't so rare. Put it where it's hard to get to, or where everybody goes.",
	"guns": "In a battle royale there is always a gun here.",
	"supplies": "In a battle royale there is armour, health or ammunition here, never a gun.",
}
const NEEDS := 24                  # so many of them a level should have, at the least

var scene: ArenaMatch
var rules := RULES
var squad := 1
var t := 0.0                       # seconds since the start
var ring: ClosingRing
var ship: Airship
var bots: RoyaleBots
var far: FarPlay
var watch: Spectator
var laid: Array = []               # what has been put down since the start: a late guest has to hear of it
var _seed := 0
var _hurt_t := 0.0
var _round_t := 0.0
var _in_air := true                # is anybody still aboard or falling?
var _spills := 0
var _said := -1
var _closing := false
var _landed := false
var _gone_t := -1.0                # seconds since our own side is out, -1: it isn't


static func in_mode(mode: Variant) -> bool:
	return ArenaMatch.MODES.get(mode, {}).get("royale", false) == true


static func rules_for(d: LevelData) -> Dictionary:
	var own: Variant = d.meta.get("royale", {}) if d else {}
	return RULES.merged(Registry.royale, true).merged(own if own is Dictionary else {}, true)


## What's wrong with a level for this, and with the rules it brings. Texts for the level check.
static func problems(d: LevelData) -> Array:
	var out := []
	var spots := d.find_all(SPOT)
	var least := maxi(NEEDS, int(d.meta.get("max_players", 0)) * 3)
	if spots.size() < least:
		out.append("A battle royale needs places for loot (O): there are %d, and %d is the least." % [spots.size(), least])
	for c in spots:
		var kind := str(d.opts(c.x, c.y, c.z).get("loot", ""))
		if kind != "" and not KINDS.has(kind):
			out.append("A place for loot at (%d, %d) is \"%s\", which is none of %s." % [c.x, c.y, kind, ", ".join(KINDS.keys())])
	if minf(d.width, d.height) < 40:
		out.append("A battle royale needs room: this is %d x %d cells, and it takes 80 x 80 or so." % [d.width, d.height])
	out.append_array(wrong_rules(d.meta.get("royale", {})))
	return out


static func wrong_rules(own: Variant) -> Array:
	if not own is Dictionary:
		return ["\"royale\" has to be a list of rules in braces."]
	var out := []
	for k: Variant in own:
		if not RULES.has(k):
			out.append("\"royale\" has \"%s\", which is none of %s." % [k, ", ".join(RULES.keys())])
	var loot: Variant = own.get("loot", {})
	for id: Variant in (loot if loot is Dictionary else {}):
		if not Registry.weapons.has(id):
			out.append("\"royale\" has \"%s\" among its loot, and there is no such weapon." % id)
	var aid: Variant = own.get("aid", {})
	for id: Variant in (aid if aid is Dictionary else {}):
		if not Belt.is_aid(str(id)):
			out.append("\"royale\" has \"%s\" in its aid, and that's no item anybody could carry (\"carry\")." % id)
	var tiers: Variant = own.get("tiers", {})
	for id: Variant in (tiers if tiers is Dictionary else {}):
		if not Tiers.rows().has(id) or id == "sss":
			out.append("\"royale\" has \"%s\" among its tiers, which is none of %s." % [id, ", ".join(Tiers.rows().keys().filter(func(tier: String) -> bool: return tier != "sss"))])
	if not own.get("start", "fists") in ["fists", "own"] or not own.get("from", "air") in ["air", "ground"]:
		out.append("In \"royale\", start is \"fists\" or \"own\", and from is \"air\" or \"ground\".")
	for s: Variant in own.get("stages", []):
		if not s is Dictionary or not (s as Dictionary).has_all(["wait", "close", "size", "hurt"]):
			out.append("Every one of the \"stages\" in \"royale\" needs wait, close, size and hurt.")
			break
	return out


func setup(s: ArenaMatch) -> void:
	scene = s
	squad = maxi(int(ArenaMatch.MODES[s.mode].get("squad", 1)), 1)
	rules = rules_for(s.level.data)
	s.level.data.meta["drop_weapons"] = false        # spill() does that here
	bots = RoyaleBots.new(self)
	if rules.far == true and not PlayScene.guest():
		far = FarPlay.new(self)
	if not PlayScene.guest():
		begin(randi() % 1000000 if not s.params.has("seed") else int(s.params.seed))


## The ring, the airship's way and what lies where. `time`: how long ago it began, for a guest.
func begin(seed_: int, time := 0.0) -> void:
	_seed = seed_
	t = time
	ring = ClosingRing.new()
	scene.add_child(ring)
	ring.plan(scene.level, rules.stages, seed_)
	ring.set_time(t)
	if rules.from == "air":
		var top := scene.level.land.most if scene.level.land else 0.0
		ship = Airship.cross(scene.level, maxf(float(rules.height), top + 60.0), float(rules.flight), seed_, int(scene.level.data.meta.get("max_players", 16)))
		scene.add_child(ship)
		ship.set_time(t)
	_spread(seed_)
	_park(seed_)
	BodyUtil.warm_guns(guns().keys() + uniques() + aids().keys())


# ------------------------------------------------------------------ coming in

## Before a body goes into the level: what it starts with.
func outfit(p: ForgePlayer) -> void:
	p.downs = squad > 1
	if rules.start == "fists":
		p.profile.merge({"signature": "", "start_weapons": ["fists"], "start_weapon": "fists", "start_pair": {}, "start_ammo": 0.0}, true)


## And once it's there.
func enter(id: int, p: ForgePlayer) -> void:
	if p.weapons:
		p.weapons.grabs = true
	if p.puppet:
		return
	if int(rules.slots) > 0 and p.weapons:
		p.weapons.belt = Belt.new(p.weapons, int(rules.slots))
		p.weapons.belt.dropped.connect(put_down.bind(p))
	bots.enter(id, p)
	if ship == null:
		return
	if t < ship.over - 1.0:
		p.dive.board(ship, ship.place(scene.entries.keys().find(id)))
		p.set_facing(ship.rotation.y)
		p.pitch = -0.42                 # what they want to see is below
	else:                               # too late for the flight: from where it went
		p.global_position = ship.at(minf(t, ship.over) * 0.5) + Vector3.DOWN * 8.0
		p.dive.fall()


# ------------------------------------------------------------------ what lies about

## Every gun there is to find, with how common it is.
func guns() -> Dictionary:
	var out := {}
	for id: String in rules.loot:
		if Registry.weapons.has(id):
			out[id] = float(rules.loot[id])
	if not out.is_empty():
		return out
	for id: String in Registry.pickup_for.values():
		if Registry.weapons.has(id) and str(Registry.weapon(id).get("type", "")) != "melee":
			out[id] = 1.0
	if out.is_empty():
		for id: String in Registry.weapons:
			if str(Registry.weapon(id).get("ammo", "")) != "" and Tiers.of(id) == "":
				out[id] = 1.0
	return out


## The guns there's only one of.
static func uniques() -> Array:
	return Registry.weapons.keys().filter(func(id: String) -> bool: return Tiers.of(id) == "sss")


## What can be carried and used later, with how common it is. {} in a game without such items: then health and armour lie
## about, and work at once.
func aids() -> Dictionary:
	if int(rules.slots) <= 0:
		return {}
	var all := Belt.every_aid()
	var own: Dictionary = rules.aid
	if own.is_empty():
		return all
	var out := {}
	for id: String in own:
		if all.has(id):
			out[id] = float(own[id])
	return out


## The same on every machine: it all comes from the number.
func _spread(seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ + 1
	var all := guns()
	var rare := _hide_rare(rng)
	var rows := []
	var spot := -1
	for m: Dictionary in scene.level.spawn_points(SPOT):
		spot += 1
		var kind := str((m.opts as Dictionary).get("loot", ""))
		var some := rng.randf() < float(rules.share) or kind == "rich"
		if rare.has(spot):                      # what's here is one of a kind
			for i in 2:
				var w := Registry.weapon(rare[spot])
				if i == 0 or str(w.get("ammo", "")) != "":
					rows.append({"kind": ["weapon", "ammo"][i], "id": rare[spot] if i == 0 else str(w.ammo), "amount": 1.0 if i == 0 else float(maxi(int(w.get("mag", 6)) * 2, 2)),
						"key": "loot:%d" % rows.size(), "at": _beside(m.pos, Vector3([0.0, 0.9][i], 0, [0.0, 1.1][i]))})
		for turn in (2 if kind == "rich" else 1):
			var what := _find(rng, all, kind)
			if not some:
				continue                    # after the dice: a place without anything changes nothing for the others
			for i in what.size():
				var at := _beside(m.pos, Vector3([-0.75, 0.75][i % 2] if what.size() > 1 else 0.0, 0, [-0.7, 0.7][turn] if kind == "rich" else 0.0))
				rows.append((what[i] as Dictionary).merged({"key": "loot:%d" % rows.size(), "at": at}))
	lay(rows)


## Which of the level's vehicles are there this time: the same ones for everybody, by the same number.
func _park(seed_: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 13 + 5
	var share := float(scene.params.get("vehicles", rules.vehicles))
	for v in scene.level.vehicles.duplicate():
		if rng.randf() >= share:
			scene.level.vehicles.erase(v)
			scene.level.placed.erase(v.get_meta("key", ""))
			v.queue_free()


## A step further on, uphill or down.
static func _beside(at: Vector3, by: Vector3) -> Vector3:
	return at + by + Vector3.UP * (LevelData.rise(at.x + by.x, at.z + by.z) - LevelData.rise(at.x, at.z))


## Where the ones of a kind are: at rich places, as long as there are some, and never two together. Place -> gun.
func _hide_rare(rng: RandomNumberGenerator) -> Dictionary:
	var all := uniques()
	var spots := scene.level.spawn_points(SPOT)
	var good := range(spots.size()).filter(func(i: int) -> bool: return str(spots[i].opts.get("loot", "")) == "rich")
	var others := range(spots.size()).filter(func(i: int) -> bool: return str(spots[i].opts.get("loot", "")) != "supplies" and not good.has(i))
	var out := {}
	for n in mini(int(rules.uniques), all.size()):
		var from: Array = good if not good.is_empty() else others
		if from.is_empty():
			break
		var place: int = from[rng.randi() % from.size()]
		var gun: String = all[rng.randi() % all.size()]
		out[place] = gun
		all.erase(gun)
		for list: Array in [good, others]:
			for i: int in list.duplicate():
				if (spots[i].pos as Vector3).distance_to(spots[place].pos) < 40.0:
					list.erase(i)
	return out


## One of a table of {what: how common}. Where it's rich the rare ones aren't that rare. `dice`: 0 to 1.
static func _one_of(all: Dictionary, dice: float, rich: bool) -> String:
	var sum := 0.0
	for id: String in all:
		sum += pow(float(all[id]), 0.35) if rich else float(all[id])
	dice *= sum
	for id: String in all:
		dice -= pow(float(all[id]), 0.35) if rich else float(all[id])
		if dice <= 0.0:
			return id
	return all.keys()[-1] if not all.is_empty() else ""


func _find(rng: RandomNumberGenerator, all: Dictionary, kind: String) -> Array:
	var dice := rng.randf()
	var pick := rng.randf()
	var third := rng.randf()
	if not all.is_empty() and kind != "supplies" and (dice < 0.56 or kind != ""):
		var id := Tiers.key(_one_of(all, pick, kind == "rich"), _one_of(rules.tiers, third, kind == "rich"))
		var w := Registry.weapon(id)
		var out := [{"kind": "weapon", "id": id, "amount": 1.0}]
		if str(w.get("ammo", "")) != "":
			out.append({"kind": "ammo", "id": str(w.ammo), "amount": float(maxi(int(w.get("mag", 6)) * 2, 2))})
		return out
	var aid := aids()
	if not aid.is_empty() and pick < 0.8:
		var what := _one_of(aid, third, kind != "")
		return [{"kind": "item", "id": what, "amount": float(mini(int(Belt.aid(what).get("found", 1)), int(Belt.aid(what).get("stack", 1))))}]
	if pick < 0.42:
		return [{"kind": "health", "id": "", "amount": 25.0 if dice < 0.85 else 50.0}]
	if pick < 0.8 or all.is_empty():
		return [{"kind": "armor", "id": "", "amount": 50.0}]
	var ammo := str(Registry.weapon(all.keys()[int(dice * 97.0) % all.size()]).get("ammo", ""))
	return [{"kind": "ammo", "id": ammo, "amount": float(maxi(int(int(Registry.max_reserve.get(ammo, 60)) * 0.2), 2))}] if ammo != "" else [{"kind": "health", "id": "", "amount": 25.0}]


## Puts things down, under names that every machine knows them by.
func lay(rows: Array) -> void:
	for r: Dictionary in rows:
		if scene.level.placed.has(str(r.key)):
			continue
		var p := Pickup.new()
		p.kind = str(r.kind)
		p.id = str(r.id)
		p.amount = float(r.amount)
		p.rounds = int(r.get("rounds", -1))
		p.left_by = scene.body_of(int(r.by)) if r.has("by") else null
		p.set_meta("key", str(r.key))
		scene.level.placed[str(r.key)] = p
		p.position = r.at
		scene.level.entities.add_child(p)


## What somebody had with them lies where they fell. Their own machine knows what that was.
func spill(p: ForgePlayer) -> void:
	if rules.spill != true or p.puppet or p.weapons == null:
		return
	var rows := []
	var ammo := {}
	for id: String in p.weapons.owned:
		var w := Registry.weapon(id)
		if id == "fists" or str(w.get("ammo", "")) == "" or id == str(p.profile.get("signature", "")):
			continue
		if p.weapons.belt == null:
			rows.append({"kind": "weapon", "id": id, "amount": 1.0})
		ammo[str(w.ammo)] = true
	if p.weapons.belt:
		rows = p.weapons.belt.rows().filter(func(r: Dictionary) -> bool: return r.id != str(p.profile.get("signature", "")))
	for id: String in ammo:
		var n := int(p.weapons.reserve.get(id, 0)) / 2
		if n > 0:
			rows.append({"kind": "ammo", "id": id, "amount": float(n)})
	if aids().is_empty():
		rows.append({"kind": "health", "id": "", "amount": 25.0})
	_down(rows, p, 1.15 if rows.size() < 7 else 1.6)


## What somebody has put down on purpose, or for something better: at their feet.
func put_down(rows: Array, p: ForgePlayer) -> void:
	for r: Dictionary in rows:
		r["by"] = PlayScene.id_of(p)
	_down(rows, p, 0.55)


## Rows for the ground, in a circle round somebody.
func _down(rows: Array, p: ForgePlayer, wide: float) -> void:
	if rows.is_empty():
		return
	var foot := p.global_position
	var space := p.get_world_3d().direct_space_state
	var hit := Combat.ray(space, foot + Vector3.UP, foot + Vector3.DOWN * 12.0, [p], Layers.WORLD)
	if not hit.is_empty():
		foot = hit.position
	for i in rows.size():
		var out := Vector3(wide, 0, 0).rotated(Vector3.UP, i * TAU / rows.size()) if rows.size() > 1 else Vector3.ZERO
		if not Combat.line_clear(space, foot + Vector3.UP * 0.6, foot + out * 1.3 + Vector3.UP * 0.6, [p]):
			out = Vector3.ZERO
		rows[i]["at"] = _beside(foot, out)
	if PlayScene.guest():
		scene.ask(&"_spill", [rows])
	else:
		spilled(rows)


## Host: gives it names and tells the others.
func spilled(rows: Array) -> void:
	for r: Dictionary in rows:
		_spills += 1
		r["key"] = "spill:%d" % _spills
	laid.append_array(rows)
	lay(rows)
	scene.tell(&"_lay", [rows])


# ------------------------------------------------------------------ who is still in it

func still_in() -> Array:
	return scene.entries.keys().filter(func(id: int) -> bool: return not scene.entries[id].has("out"))


func sides_left() -> int:
	var out := {}
	for id: int in still_in():
		out[int(scene.entries[id].team)] = true
	return out.size()


func side_of(id: int) -> Array:
	return scene.entries.keys().filter(func(i: int) -> bool: return scene.entries[i].team == scene.entries[id].team) if scene.entries.has(id) else []


## Those of their side who could still help somebody up.
func mates_up(id: int) -> Array:
	return side_of(id).filter(func(i: int) -> bool:
		var n := scene.body_of(i)
		return i != id and n != null and n.is_alive() and not scene.entries[i].has("out"))


## Somebody is out for good. Every machine hears of it once.
func fallen(id: int) -> void:
	if not scene.entries.has(id) or scene.entries[id].has("out"):
		return
	scene.entries[id]["out"] = t
	var side := side_of(id)
	if side.any(func(i: int) -> bool: return not scene.entries[i].has("out")):
		return
	for i: int in side:
		scene.entries[i]["place"] = sides_left() + 1
	if side.has(scene.local_id):
		_gone_t = 0.0


## Host: is it over?
func check() -> void:
	if scene.over or sides_left() > 1:
		return
	scene._end(winners())


func winners() -> String:
	var who := still_in().map(func(id: int) -> String: return str(scene.entries[id].name))
	for id: int in still_in():
		for i: int in side_of(id):
			scene.entries[i]["place"] = 1
			if not who.has(str(scene.entries[i].name)):
				who.append(str(scene.entries[i].name))
	return Lang.later("Nobody is left") if who.is_empty() else Lang.later("%s wins", who[0]) if who.size() == 1 else Lang.later("%s and %s win", [", ".join(PackedStringArray(who.slice(0, -1))), who[-1]])


func won() -> bool:
	return int(scene.entries.get(scene.local_id, {}).get("place", 0)) == 1


# ------------------------------------------------------------------ every tick

func _physics_process(delta: float) -> void:
	if ring == null:
		return
	var real := Game.real_delta(delta)
	if not scene.over:
		t += real
	ring.set_time(t)
	if ship:
		ship.set_time(t)
		if t > ship.over + 20.0:
			ship.queue_free()
			ship = null
	if scene.over:
		return
	if far:
		far.tick(real)
	_hurt_t += real
	_round_t -= real
	if _round_t <= 0.0 or _in_air:             # once everybody is down there's no hurry
		_round_t = 0.05
		_go_round()
	_tell()
	if _gone_t >= 0.0:
		_after(real)


## Everybody, one after the other: who has to jump, who is outside the ring, and who is down with nobody left to help.
func _go_round() -> void:
	var bite := _hurt_t >= 1.0
	if bite:
		_hurt_t -= 1.0
	_in_air = false
	var size := Vector2(scene.level.data.width, scene.level.data.height) * LevelData.CELL
	for id: int in scene.entries:
		var p := scene.body_of(id)
		if p == null or p.puppet:
			continue
		_in_air = _in_air or p.dive.how != SkyDive.NONE
		if p.dive.how == SkyDive.ABOARD and (ship == null or t >= ship.over):
			p.dive.fall()
		if p.dive.how > SkyDive.ABOARD:          # they come down inside it
			p.global_position.x = clampf(p.global_position.x, 2.0, size.x - 2.0)
			p.global_position.z = clampf(p.global_position.z, 2.0, size.y - 2.0)
			continue
		if squad > 1:
			var up := not mates_up(id).is_empty()
			p.downs = up
			if p.down and not up:                  # nobody left who could help
				p.downs = true
				p.die(p.last_foe())
				continue
		if bite and p.dive.how == SkyDive.NONE and ring.outside(p.global_position):
			if p.is_alive():
				p.need_hurt(float(ring.now.hurt))
			elif p.down:
				p.down_t -= float(ring.now.hurt)


## What the player hears of the ring.
func _tell() -> void:
	var now := ring.now
	var me := scene.body_of(scene.local_id)
	if me and me.is_alive() and not _landed and me.dive.how == SkyDive.NONE:
		_landed = true
		if rules.start == "fists":
			HUD.toast(Lang.later("You start with your fists: look for something better."), UiKit.ACCENT, 7.0)
		HUD.toast(Lang.later("The map in the menu shows where the ring will be") if Keys.using_pad else Lang.later("{key:map} shows where the ring will be"), UiKit.ACCENT, 7.0)
	if int(now.stage) != _said:
		_said = int(now.stage)
		_closing = false
		if _said > 0 and not now.last:
			HUD.toast("The next circle is on the map", ClosingRing.COLOR.lerp(Color.WHITE, 0.3), 4.0)
	if now.closing and not _closing:
		_closing = true
		Sfx.play("enemy_alert", -4.0, 0.0)
		if me and me.is_alive() and ClosingRing.beyond(me.global_position, now.next_at, now.next_r) > 0.0:
			HUD.banner("The ring is closing", Lang.n("%d second to get inside", "%d seconds to get inside", ceili(float(now.left))), ClosingRing.COLOR.lerp(Color.WHITE, 0.3))
		else:
			HUD.toast("The ring is closing. You're inside", UiKit.OK)
	_show(me)


## Marks on the picture and rings on the map.
func _show(me: ForgePlayer) -> void:
	if scene.hud == null:
		return
	var now := ring.now
	var marks := []
	var eye: Node3D = me if me and me.is_alive() else (watch.who if watch and is_instance_valid(watch.who) else null)
	if eye and eye == me and me.dive.how == SkyDive.NONE:
		var out_by := ClosingRing.beyond(eye.global_position, now.next_at, now.next_r)
		var out := ring.outside(eye.global_position)
		if out_by > 0.0 and (out or now.closing or float(now.left) < 45.0):
			var flat := Vector2(eye.global_position.x, eye.global_position.z)
			var goal := flat.move_toward(now.next_at, out_by + minf(float(now.next_r), 6.0))
			marks.append({"pos": Vector3(goal.x, eye.global_position.y + 1.6, goal.y), "color": ClosingRing.COLOR, "shape": "spot", "text": Lang.t("Get inside") if out else Lang.t("Inside"), "k": 1.0})
	if squad > 1:
		for i: int in side_of(scene.local_id):
			var n := scene.body_of(i)
			if i == scene.local_id or n == null or scene.entries[i].has("out"):
				continue
			marks.append({"pos": n.global_position + Vector3.UP * 2.3, "color": UiKit.WARN if n.down else Palette.of("friend"), "shape": "help" if n.down else "spot", "text": str(scene.entries[i].name)})
	scene.hud.marks = marks
	var rings := []
	if float(now.r) < INF:
		if now.closing or int(now.stage) > 0:
			rings.append({"at": now.at, "r": now.r, "color": ClosingRing.COLOR, "shade": true})
		if not is_inf(float(now.left)):
			rings.append({"at": now.next_at, "r": now.next_r, "color": Color(1, 1, 1, 0.9)})
	if ship and t < ship.over:
		var end := ship.at(ship.over)
		rings.append({"from": Vector2(ship.position.x, ship.position.z), "to": Vector2(end.x, end.z), "color": Palette.of("route")})
	scene.hud.rings = rings


func words() -> String:
	if ring == null:
		return Lang.t("Waiting for the host")
	var left := still_in().size()
	var out := Lang.n("%d left", "%d left", left)
	if squad > 1:
		out += "  ·  " + (Lang.n("%d pair", "%d pairs", sides_left()) if squad == 2 else Lang.n("%d side", "%d sides", sides_left()))
	var kills := int(scene.entries.get(scene.local_id, {}).get("kills", 0))
	out += "  ·  " + Lang.n("%d kill", "%d kills", kills)
	var now := ring.now
	if not is_inf(float(now.left)):
		var clock := [int(now.left) / 60, int(now.left) % 60]
		out += "\n" + (Lang.t("The ring is closing %d:%02d", clock) if now.closing else Lang.t("The ring closes in %d:%02d", clock))
	else:
		out += "\n" + Lang.t("There's no safe ground left")
	if watch and is_instance_valid(watch.who):
		out += "\n" + Keys.fill(Lang.t("Watching %s  ·  {key:fire} for the next one", watch.who.display_name))
	return out


## In the middle of the picture, while they're in the air.
func hint() -> String:
	var me := scene.body_of(scene.local_id)
	if me == null or scene.over or (scene.hud and scene.hud.ended != ""):
		return ""
	match me.dive.how:
		SkyDive.ABOARD:
			return Lang.t("Look for a place to land") if ship and ship.closed else Keys.fill(Lang.t("{key:jump} to jump"))
		SkyDive.FALLING:
			return Keys.fill(Lang.t("Steer while you fall. {key:jump} opens the canopy"))
		SkyDive.GLIDING:
			return Keys.fill(Lang.t("Hold {key:crouch} to go down faster"))
	return ""


# ------------------------------------------------------------------ being out

func _after(real: float) -> void:
	var was := _gone_t
	_gone_t += real
	if was < 2.0 and _gone_t >= 2.0 and scene.hud:
		look_on()
		var e: Dictionary = scene.entries[scene.local_id]
		var buttons := [[Lang.later("Watch the rest"), func() -> void:
			scene.hud.hide_end_screen()
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED]]
		if not scene.online:
			buttons.append([Lang.later("Play again"), func() -> void: Game.goto(scene.scene_file_path, scene.params)])
			buttons.append([Lang.later("Main menu"), func() -> void: Game.goto_menu()])
		elif not Net.is_host():
			buttons.append([Lang.later("Leave"), func() -> void:
				Net.leave()
				Game.goto_menu()])
		scene.hud.end_screen(Lang.t("%s of %d", [nth(int(e.get("place", 0))), _sides()]), Lang.t("%s  ·  you lasted %d:%02d", [Lang.n("%d kill", "%d kills", int(e.kills)), int(e.out) / 60, int(e.out) % 60]), int(e.get("place", 99)) <= 3, buttons)


## Out, but the game goes on: looks over somebody's shoulder.
func look_on() -> void:
	if watch or scene.over:
		return
	watch = Spectator.new()
	watch.scene = scene
	scene.add_child(watch)
	var me := scene.body_of(scene.local_id)
	watch.look_at_one(me.last_foe() as ForgePlayer if me and me.last_foe() is ForgePlayer else null)


func _sides() -> int:
	var out := {}
	for id: int in scene.entries:
		out[int(scene.entries[id].team)] = true
	return out.size()


static func nth(n: int) -> String:
	if n == 1:
		return Lang.t("1st")
	match 0 if n % 100 in [11, 12, 13] else n % 10:
		1: return Lang.t("%dst", n)
		2: return Lang.t("%dnd", n)
		3: return Lang.t("%drd", n)
	return Lang.t("%dth", n)


## Everybody, the best first.
func ranking() -> Array:
	var ids := scene.entries.keys()
	ids.sort_custom(func(a: int, b: int) -> bool:
		var x := int(scene.entries[a].get("place", 0))
		var y := int(scene.entries[b].get("place", 0))
		return x < y if x != y else int(scene.entries[a].kills) > int(scene.entries[b].kills))
	return ids


## The rows of a ScoreTable.
func board() -> Array:
	var lines := [[Lang.t("Place"), Lang.t("Name"), Lang.t("Operator"), Lang.t("Kills")]]
	for id: int in ranking():
		var e: Dictionary = scene.entries[id]
		lines.append([nth(int(e.place)) if e.has("place") else Lang.c("royale", "out") if e.has("out") else Lang.c("royale", "still in"), str(e.name) + (" (%s)" % Lang.t("bot") if e.bot else ""),
			Lang.t(Registry.character(e.char).get("name", "")).split(" ")[0], int(e.kills)])
	return lines


# ------------------------------------------------------------------ online

## Host: all that a guest needs to have the same game.
func state() -> Dictionary:
	var out := {}
	for id: int in scene.entries:
		if scene.entries[id].has("out"):
			out[id] = [scene.entries[id].out, scene.entries[id].get("place", 0)]
	return {"seed": _seed, "t": t, "laid": laid, "out": out}


func load_state(d: Dictionary) -> void:
	if ring:
		return
	begin(int(d.seed), float(d.t))
	lay(d.laid)


## And who is out already, once the guest knows them all.
func load_out(d: Dictionary) -> void:
	for id: int in d:
		if scene.entries.has(id):
			scene.entries[id]["out"] = float(d[id][0])
			if int(d[id][1]) > 0:
				scene.entries[id]["place"] = int(d[id][1])
