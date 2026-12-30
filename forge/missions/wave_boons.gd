class_name WaveBoons
extends Node
## Power-ups in a game of waves (BERT-FORGE §7.14): now and then one is left lying by an enemy, and whoever walks over it has it for everybody.
## A game changes them, or adds its own, in POWERUPS of its "waves" table; "off": true takes one away.
##   time      seconds it lasts; without it, it happens at once
##   points    points are worth so many times as much        damage    what they do hurts so many times as much (bosses and elites: twice at most)
##   price     what everything costs, as a share             fill      every gun and every magazine full
##   heal, armor     that much, or a vest that thick         mend      every boarded-up doorway whole again
##   clear     everybody who's on their feet drops, bosses lose a quarter; it pays "bounty" to each player
##   share     how often it comes beside the others (1)
## A child of the MissionScene on every machine; the host drops them and says who has taken one.

const ROWS := {
	"double": {"name": "Double points", "glyph": "x2", "color": "#ffd35a", "time": 30.0, "points": 2.0},
	"fury": {"name": "One hit is enough", "glyph": "!", "color": "#ff5a4a", "time": 20.0, "damage": 60.0, "share": 0.7},
	"full": {"name": "Everything loaded", "glyph": "|||", "color": "#8fe388", "fill": true},
	"clear": {"name": "Clean sweep", "glyph": "*", "color": "#5ad0ff", "clear": true, "bounty": 400, "share": 0.6},
	"mend": {"name": "Patched up", "glyph": "+", "color": "#ff9a3d", "mend": true, "heal": 100.0, "share": 0.8},
	"sale": {"name": "Half price", "glyph": "%", "color": "#c87bff", "time": 30.0, "price": 0.5, "share": 0.6},
}
const FEW := 3                   # at most this many lie about

var scene: MissionScene
var on := {}                     # id -> seconds left
var lying := {}                  # key -> Boon
var _key := 0
var _look := 0.0


static func rows() -> Dictionary:
	var out := {}
	for id: String in ROWS.keys() + Registry.boons.keys():
		var r: Dictionary = (ROWS.get(id, {}) as Dictionary).merged(Registry.boons.get(id, {}), true)
		if r.get("off", false) != true:
			out[id] = r
	return out


static func row(id: String) -> Dictionary:
	return rows().get(id, {})


static func color(id: String) -> Color:
	return Color(str(row(id).get("color", "#ffffff")))


func _ready() -> void:
	name = "Boons"


func _exit_tree() -> void:
	BuySpot.sale = 1.0


## All that's running, multiplied: "points", "damage" or "price".
func factor(what: String) -> float:
	var k := 1.0
	for id: String in on:
		k *= float(row(id).get(what, 1.0))
	return k


## Which one it is, by their shares. `boards`: is there anything here to mend?
static func pick(boards := true) -> String:
	var all := rows()
	var total := 0.0
	for id: String in all:
		total += float(all[id].get("share", 1.0)) if boards or not all[id].has("mend") or all[id].has("heal") else 0.0
	var x := randf() * total
	for id: String in all:
		x -= float(all[id].get("share", 1.0)) if boards or not all[id].has("mend") or all[id].has("heal") else 0.0
		if x <= 0.0:
			return id
	return ""


# ------------------------------------------------------------------ the host

## One is left lying at `at`.
func drop(at: Vector3, id := "") -> void:
	if id == "":
		id = pick(not get_tree().get_nodes_in_group("boards").is_empty())
	if id == "" or lying.size() >= FEW:
		return
	_key += 1
	scene.tell(&"_boon_lies", [_key, id, at])
	lie(_key, id, at)


## Everybody has it, wherever it came from.
func give(id: String, by := "") -> void:
	if row(id).is_empty():
		return
	scene.tell(&"_boon_works", [id, by])
	works(id, by)


func _process(delta: float) -> void:
	var real := Game.real_delta(delta) * Game.speed
	for id: String in on.keys():
		on[id] -= real
		if on[id] <= 0.0:
			on.erase(id)
			Sfx.play("boon_over", -4.0, 0.0)
	_apply()
	for k: int in lying.keys():
		if not is_instance_valid(lying[k]) or (lying[k] as Boon).is_queued_for_deletion():
			lying.erase(k)
	_look -= delta
	if _look > 0.0 or PlayScene.guest() or scene.director == null or scene.director.finished:
		return
	_look = 0.05
	for k: int in lying.keys():
		var b: Boon = lying[k]
		for p in scene.director.crowd():
			var to := b.global_position - p.global_position
			if absf(to.y) < 1.8 and Vector2(to.x, to.z).length() < Boon.REACH:
				scene.tell(&"_boon_gone", [k])
				gone(k)
				give(b.id, p.display_name if scene.online else "")
				break


# ------------------------------------------------------------------ every machine

func lie(key: int, id: String, at: Vector3) -> void:
	var b := Boon.make(id, key)
	lying[key] = b
	scene.level.add_child(b)
	b.global_position = at
	Sfx.play_at("boon_lies", at, 0.0)
	Fx.ring(b, at + Vector3.UP * 0.05, 1.6, color(id), 0.5)


func gone(key: int) -> void:
	var b: Variant = lying.get(key)
	lying.erase(key)
	if is_instance_valid(b):
		(b as Node).queue_free()


func works(id: String, by := "") -> void:
	var r := row(id)
	if r.is_empty():
		return
	var time := float(r.get("time", 0.0))
	HUD.banner(Lang.t(str(r.name)), Lang.t("thanks to %s", by) if by != "" else "", color(id), 2.0)
	Sfx.play("boon", -1.0, 0.0)
	if time > 0.0:
		on[id] = time
		_apply()
	var p := scene.player
	if p and p.is_alive():
		if r.get("fill", false) == true:
			p.weapons.fill_all()
		if r.has("heal"):
			p.heal(float(r.heal))
		if r.has("armor"):
			p.armor = maxf(p.armor, float(r.armor))
		if r.has("bounty"):
			p.earn(int(r.bounty))
	if PlayScene.guest():
		return
	if r.get("mend", false) == true:
		for b: Boards in get_tree().get_nodes_in_group("boards"):
			b.mend_all()
	if r.get("clear", false) == true:
		_clear()


func _clear() -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if not e.is_alive() or not e.wave:
			continue
		Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, color("clear"), 10, 4.0, 0.06, 3.0, 2.0, 0.5)
		e.take_damage({"amount": e.max_hp * (0.25 if e.boss else 50.0), "kind": "blast", "point": e.global_position + Vector3.UP, "dir": Vector3.UP, "launch": Vector3.UP * 5.0, "nobody": true})


## What's running, on our own player.
func _apply() -> void:
	BuySpot.sale = factor("price")
	if is_instance_valid(scene.player):
		scene.player.fury = factor("damage")
