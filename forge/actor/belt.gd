class_name Belt
extends RefCounted
## An item bar (BERT-FORGE §6.12): so many places for guns and for what heals them, and no more. The wheel goes from one to
## the next. A WeaponHandler has one where people should have to choose what they carry (battle royales: the rule "slots");
## without one they carry everything they find.
##
## An item can go on it if its row says how: "carry": {"hp": 100, "armor": 0, "time": 6.0, "stack": 2, "model": "medkit",
## "common": 3}. In hand, one press starts it, and after "time" seconds, not before, all of it works at once. Meanwhile they
## walk; taking something else in hand, or aiming, calls it off and costs nothing.

signal dropped(rows: Array)        # what they've put down: {kind, id, amount, rounds}

const SLOW := 0.5                  # how fast they walk while they use something
const ROOM := 1.9                  # metres: what lies this close can be swapped for what's in their hand

var h: WeaponHandler
var slots: Array[String] = []      # "": free
var count := {}                    # item -> how many of it
var at := 0                        # the place that was in hand last
var what := ""                     # what's being used, "" if nothing is
var left := 0.0                    # seconds until it works
var gun := "fists"                 # goes back into the hand when there's nothing left of an item


func _init(hands: WeaponHandler, places: int) -> void:
	h = hands
	slots.resize(places)
	start()


## Only what they have now, in order.
func start() -> void:
	stop()
	slots.fill("")
	count.clear()
	at = 0
	for k: String in h.owned:
		if k != "fists" and spare() >= 0:
			slots[spare()] = k


# ------------------------------------------------------------------ what can be carried

static func is_aid(key: String) -> bool:
	return aid(key).size() > 0


static func aid(key: String) -> Dictionary:
	return Registry.items.get(key, {}).get("carry", {})


## Every item that can be, with how common it is.
static func every_aid() -> Dictionary:
	var out := {}
	for id: String in Registry.items:
		if is_aid(id):
			out[id] = float(aid(id).get("common", 5.0))
	return out


func spare() -> int:
	return slots.find("")


func guns() -> Array:
	return slots.filter(func(k: String) -> bool: return k != "" and not is_aid(k))


## The same gun of another tier, if they have one.
func like(key: String) -> String:
	for k in slots:
		if k != "" and k != key and Tiers.base(k) == Tiers.base(key):
			return k
	return ""


## Items only; guns come through WeaponHandler.give(), which asks for a place here.
func take(key: String, n := 1) -> bool:
	var room := int(aid(key).get("stack", 1)) - int(count.get(key, 0))
	if room <= 0 or not slots.has(key) and spare() < 0:
		return false
	if not slots.has(key):
		slots[spare()] = key
	count[key] = int(count.get(key, 0)) + mini(maxi(n, 1), room)
	h.ammo_changed.emit()
	return true


## A place for a gun they don't have yet: a free one, or the one of the same gun in a lesser version, which they put down.
func make_room(key: String) -> bool:
	var old := like(key)
	if old != "" and Tiers.rank(old) < Tiers.rank(key):
		var i := slots.find(old)
		var held := h.right == old
		var laid := _out(old)
		slots[i] = key
		if held:
			at = i
		dropped_down(laid)
		return true
	if old != "" or spare() < 0:
		return false
	slots[spare()] = key
	return true


# ------------------------------------------------------------------ putting things down

## What it is as rows for the ground, and it's gone from here.
func _out(key: String) -> Array:
	var out := row_of(key)
	var i := slots.find(key)
	if i >= 0:
		slots[i] = ""
	count.erase(key)
	h.owned.erase(key)
	h.partner.erase(key)
	if gun == key:
		gun = "fists"
	if h.right == key:
		h.to_hand(_next(i))
	elif h.left == key:
		h.to_hand(h.right, true)
	return out


func row_of(key: String) -> Array:
	if is_aid(key):
		return [{"kind": "item", "id": key, "amount": float(count.get(key, 1))}]
	var out := []
	for i in int(h.owned.get(key, 0)):
		out.append({"kind": "weapon", "id": key, "amount": 1.0, "rounds": int(h.mags.get(key + ("|r" if i == 0 else "|l"), 0))})
	return out


## Everything they have, for whoever finds it.
func rows() -> Array:
	var out := []
	for k in slots:
		if k != "":
			out.append_array(row_of(k))
	return out


## What goes back into the hand after something else.
func best_gun() -> String:
	return _next(0)


func _next(i: int) -> String:
	if gun != "fists" and slots.has(gun):
		return gun
	for d in slots.size():
		var k := slots[(i + d) % slots.size()]
		if k != "" and not is_aid(k):
			return k
	return "fists"


## Puts down what they have in hand.
func drop() -> void:
	if slots.has(h.right):
		dropped_down(_out(h.right))


func dropped_down(rows_: Array) -> void:
	Sfx.play_at("reload_out", h.player.global_position, -4.0)
	if not dropped.get_connections().is_empty():
		dropped.emit(rows_)
		return
	for r: Dictionary in rows_:                 # nobody keeps track of what lies about: it's simply there
		var p := Pickup.new()
		p.kind = r.kind
		p.id = r.id
		p.amount = r.amount
		p.rounds = int(r.get("rounds", -1))
		p.left_by = h.player
		h.player.get_tree().current_scene.add_child(p)
		p.global_position = h.player.global_position


## Something within reach that they'd have to put something down for. null: there's nothing like that.
func offer() -> Pickup:
	var p := h.player
	if p.level == null or p.level.pickups == null or spare() >= 0:
		return null
	var best: Pickup = null
	var bd := INF
	for k in p.level.pickups.near(p.global_position, ROOM):
		if k.kind != "weapon" and not (k.kind == "item" and is_aid(k.id)) or slots.has(k.id) or like(k.id) != "":
			continue
		var d := k.global_position.distance_squared_to(p.global_position)
		if d < bd:
			bd = d
			best = k
	return best


## Takes it, for what's in the hand (or in another place).
func swap(k: Pickup, place := -1) -> void:
	if not is_instance_valid(k) or not k.visible:
		return
	if place < 0:
		place = maxi(slots.find(h.right), 0) if slots.has(h.right) else at
	if slots[place] != "" and spare() < 0:
		dropped_down(_out(slots[place]))
	k.left_by = null
	k._on_body(h.player)
	if slots[place] != "":
		h.to_hand(slots[place])


# ------------------------------------------------------------------ using an item

## Would it do anything for them now?
func helps(key: String) -> bool:
	var a := aid(key)
	var p := h.player
	return int(count.get(key, 0)) > 0 and (float(a.get("hp", 0.0)) > 0.0 and p.hp < p.max_hp - 0.5 or float(a.get("armor", 0.0)) > 0.0 and p.armor < 99.5)


func begin() -> bool:
	if what != "" or not helps(h.right):
		return false
	what = h.right
	left = float(aid(what).get("time", 4.0))
	Sfx.play_at("reload_out", h.player.global_position, -6.0)
	return true


func stop() -> void:
	what = ""
	left = 0.0


## 0 to 1, how far it has come.
func done() -> float:
	return 1.0 - left / maxf(float(aid(what).get("time", 4.0)), 0.01) if what != "" else 0.0


func tick(real: float) -> void:
	if what == "":
		return
	var p := h.player
	if h.right != what or p.dead:
		stop()
		return
	left -= real
	p.slow_t = maxf(p.slow_t, 0.12)
	p.slow_k = SLOW
	if left > 0.0:
		return
	var a := aid(what)
	var key := what
	stop()
	if float(a.get("hp", 0.0)) > 0.0:
		p.heal(float(a.hp))
	if float(a.get("armor", 0.0)) > 0.0:
		p.armor = maxf(p.armor, minf(p.armor + float(a.armor), 100.0))
	Sfx.play_at("pickup_health", p.global_position)
	count[key] = int(count.get(key, 1)) - 1
	if int(count[key]) <= 0:
		_out(key)
	h.ammo_changed.emit()


## With an item in hand: once a tick.
func work(inp: ActorInput) -> void:
	if inp.is_held("aim") and what != "":
		stop()
	elif inp.just_pressed("fire") and what == "" and not begin() and h.player.is_local:
		Sfx.play("dry_fire", -8.0)
		HUD.toast("You don't need that now", UiKit.DIM, 1.6)
