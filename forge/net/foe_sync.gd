class_name FoeSync
extends Node
## The enemies and the people of a mission on several machines (BERT-FORGE §16.2). They live on the host's; a guest has
## puppets that walk where they're told, and hears what they do: shots, warnings on the floor, new phases, deaths.
## A child of the PlayScene.

const EVERY := 0.066
const ALL_AGAIN := 1.5              # seconds after which even those who stand still are mentioned again: a message may get lost
const FIELDS := 9                   # id, x, y, z, yaw, speed, flags, health, how far up it aims
const PER_MESSAGE := 34             # that many fit into one packet
const FIRST := -100                 # their numbers go down from here, the players' are positive
const FOLK := -100000

var scene: PlayScene
var foes := {}                      # id -> Enemy
var folk := {}                      # id -> ForgeNPC, the same numbers everywhere: they're part of the level
var _next := FIRST
var _t := 0.0
var _all := 0.0
var _last := {}                     # id -> what was last said about it


func setup(s: PlayScene) -> void:
	scene = s
	s.foes = self
	name = "Foes"
	var keys := s.level.placed.keys()
	keys.sort()
	var i := 0
	for k: String in keys:
		var n := s.level.placed[k] as ForgeNPC
		if n:
			var id := FOLK - i
			i += 1
			n.set_meta("net_id", id)
			n.puppet = not Net.is_host()
			folk[id] = n


func find(id: int) -> Node:
	var n: Variant = folk.get(id) if id <= FOLK else foes.get(id)
	return n if is_instance_valid(n) else null


# ------------------------------------------------------------------ the host

## An enemy has come into the level.
func enter(e: Enemy) -> void:
	if not Net.is_host() or e.has_meta("net_id"):
		return
	e.set_meta("net_id", _next)
	foes[_next] = e
	_next -= 1
	if not scene.guests.is_empty():
		_tell_of.call_deferred(PlayScene.id_of(e))           # by then it's been put where it belongs


func _tell_of(id: int) -> void:
	var e := find(id) as Enemy
	if e and e.is_alive():
		scene.tell(&"foes_come", [[_card(e)]])


static func _card(e: Enemy) -> Dictionary:
	return {"id": PlayScene.id_of(e), "kind": e.kind, "opts": e.opts, "at": e.global_position, "yaw": e.rotation.y, "phase": e.phase,
		"max": e.max_hp, "hp": e.hp, "area": e.area, "wave": e.wave, "off": e.plates_off()}


## Everybody there is, for a guest who has just come.
func welcome(to: int) -> void:
	var cards := []
	for id: int in foes:
		var e := find(id) as Enemy
		if e and e.is_alive():
			cards.append(_card(e))
	while not cards.is_empty():
		scene.foes_come.rpc_id(to, cards.slice(0, 40))
		cards = cards.slice(40)
	_all = 0.0


func left(e: Enemy, killer: Node, launch: Vector3) -> void:
	scene.tell(&"foe_gone", [PlayScene.id_of(e), PlayScene.id_of(killer), launch, e._lost, e.last_head])
	if scene.entries.has(PlayScene.id_of(killer)):
		scene.entries[PlayScene.id_of(killer)].kills += 1
	foes.erase(PlayScene.id_of(e))
	_last.erase(PlayScene.id_of(e))


func _physics_process(delta: float) -> void:
	if scene == null or not PlayScene.hosting() or scene.guests.is_empty():
		return
	_t -= delta
	_all -= delta
	if _t > 0.0:
		return
	_t = EVERY
	var everyone := _all <= 0.0
	if everyone:
		_all = ALL_AGAIN
	var out := PackedFloat32Array()
	for list: Dictionary in [foes, folk]:
		for id: int in list:
			var n := find(id) as Node3D
			if n == null or not n.is_alive():
				continue
			var flags: int = n.net_flags()
			if not everyone and _last.has(id) and _same(_last[id], n, flags):
				continue
			var p := n.global_position
			var yaw: float = (n as Enemy).net_yaw() if n is Enemy else n.rotation.y
			var v: Vector3 = n.velocity
			_last[id] = [p, yaw, flags, n.hp]
			out.append_array([id, p.x, p.y, p.z, yaw, (n as Enemy).net_speed() if n is Enemy else Vector2(v.x, v.z).length(), flags, n.hp, n.aim_pitch()])
			if out.size() >= FIELDS * PER_MESSAGE:
				scene.tell(&"foe_states", [out])
				out = PackedFloat32Array()
	if not out.is_empty():
		scene.tell(&"foe_states", [out])


static func _same(was: Array, n: Node3D, flags: int) -> bool:
	return (was[0] as Vector3).distance_squared_to(n.global_position) < 0.0004 and absf(float(was[1]) - ((n as Enemy).net_yaw() if n is Enemy else n.rotation.y)) < 0.01 and not (n is SpaceFoe and (n as SpaceFoe).aware > 0.0) and was[2] == flags and is_equal_approx(was[3], n.hp)


# ------------------------------------------------------------------ a guest

func come(cards: Array) -> void:
	for c: Dictionary in cards:
		if find(int(c.id)) != null:
			continue
		var e := Enemy.create(str(c.kind), c.opts)
		e.puppet = true
		e.wave = c.wave
		e.area = c.area
		e.set_meta("net_id", int(c.id))
		e.position = c.at
		e.rotation.y = float(c.yaw)
		foes[int(c.id)] = e
		scene.level.entities.add_child(e)
		e.max_hp = float(c.max)
		e.hp = float(c.hp)
		for i in range(1, int(c.phase)):
			e.show_phase(i + 1, true)
		for i: int in c.get("off", []):
			e.lose_plate(i, true)
		if e.wave:
			Fx.burst(e, e.global_position + Vector3.UP, Vector3.UP, Color(0.7, 0.4, 1.0), 14, 3.0, 0.06, 3.0, 0.0, 0.5)
			Sfx.play_at("spawn", e.global_position)


func states(list: PackedFloat32Array) -> void:
	for i in range(0, list.size() - FIELDS + 1, FIELDS):
		var n := find(int(list[i]))
		if n:
			n.set_net_state(Vector3(list[i + 1], list[i + 2], list[i + 3]), list[i + 4], list[i + 5], int(list[i + 6]), list[i + 7], list[i + 8])


## An enemy is dead. Whoever of us did it hears of it here.
func gone(id: int, killer: int, launch: Vector3, lost: bool, head: bool) -> void:
	var e := find(id) as Enemy
	foes.erase(id)
	if e == null or not e.is_alive():
		return
	if killer == scene.local_id and scene.body_of(killer):
		scene.body_of(killer).report_hit(e, {"killed": true, "headshot": head, "dealt": 1.0})
	e._lost = lost
	e._die(scene.anybody(killer), launch)
