class_name PlayScene
extends Node3D
## What a mission and an arena match have in common: a level with people in it, on one machine or on several
## (BERT-FORGE §16.2). One machine is the host, the others are its guests. Who decides what:
##   a player              their own machine: where they are, what they shoot, their health
##   everything else       the host: enemies, bots, companions, what's broken, opened, burning or switched on, the score
## A guest's level is a copy. It moves its doors, traps and water by itself, for nobody but its own player, and is told
## the rest. What its player does to the copy goes to the host: a hit (pass_on), a hand on something (ask_use), a noise,
## a spark. The host sends back what has come of it (_world).
##
## A node of a level needs nothing for this if a checkpoint can already remember it (save_state / load_state). To say more:
##   net_state() -> Dictionary   what the guests' copies have to know     net_load(d)   take that over
##   net_gone()                  how it goes when the host's is gone; without it, it's just removed
##   net_use: true               using it is up to the host, who runs its interact() for a guest's player

const STATE_EVERY := 0.05          # seconds between two reports of where somebody is
const PLATFORMS_EVERY := 0.5
const WORLD_EVERY := 0.05          # a share of the level is looked over each time, all of it in WORLD_ROUND
const WORLD_ROUND := 5
const HAND := 7.0                  # metres: a guest's player can't work things from further away, going by the host's copy of them
const FRIEND_ID := 2000            # companions' numbers start here, a match's bots' at ArenaMatch.BOT_ID
const TOUCHES := [&"stun", &"blind", &"emp", &"slow", &"seize", &"shatter", &"alert_to", &"flashbang", &"struck", &"spring"]

static var here: PlayScene         # the one being played

var level: GridLevel
var hud: HUD
var online := false
var entries := {}                  # id -> {node, name, team, kills, deaths, bot, peer, char}
var local_id := 1
var guests: Array[int] = []        # host: the machines that have the level up and are listening
var foes: FoeSync                  # a mission's enemies and people, if there are other machines
var _state_t := 0.0
var _knock_t := 1.0
var _platforms_t := 0.0
var _world_t := 0.0
var _world_turn := 0
var _keys := 0
var _heard := false                # guest: the host has loaded it too
var _told := {}                    # host: key -> what the guests have last heard of it (null: it's gone)


## Things that happen between a guest's player and the level, and that a mission may be waiting for.
const FORWARD := ["talked", "interact"]


func _enter_tree() -> void:
	here = self
	Net.disconnected.connect(_on_host_gone)
	Story.event_fired.connect(_on_event)


func _exit_tree() -> void:
	Net.disconnected.disconnect(_on_host_gone)
	Story.event_fired.disconnect(_on_event)
	if here == self:
		here = null


func _on_host_gone() -> void:
	if online and hud:
		online = false
		hud.end_screen("CONNECTION LOST", "The host has left.", false, [[Lang.later("Main menu"), Game.goto_menu]])


func _on_event(what: String, d: Dictionary) -> void:
	if guest() and what in FORWARD:
		ask(&"_happened", [what, d])


@rpc("any_peer", "reliable")
func _happened(what: String, d: Dictionary) -> void:
	if Net.is_host() and what in FORWARD:
		Story.emit_event(what, d)


# ------------------------------------------------------------------ whose is it?

## Playing on somebody else's machine: this level is only a copy.
static func guest() -> bool:
	return here != null and here.online and not Net.is_host()


static func hosting() -> bool:
	return here != null and here.online and Net.is_host()


## Does this machine decide what happens to `n`? Always, unless there are others.
static func mine(n: Node) -> bool:
	if here == null or not here.online or n == null or not is_instance_valid(n):
		return true
	if n is ForgePlayer:
		return not (n as ForgePlayer).puppet
	return Net.is_host() or not (n is Enemy or n is ForgeNPC or n.has_meta("key"))


## Does what `source` does count here? A guest only answers for its own player; everything else it sees is a copy.
static func counts(source: Variant) -> bool:
	return not guest() or is_instance_valid(source) and source is ForgePlayer and not (source as ForgePlayer).puppet


## Everybody playing, whichever machine they're at. Bots and companions aren't among them.
func people() -> Array[ForgePlayer]:
	var out: Array[ForgePlayer] = []
	for id: int in entries:
		var n := body_of(id)
		if n and not entries[id].bot:
			out.append(n)
	return out


func body_of(id: int) -> ForgePlayer:
	var n: Variant = entries[id].node if entries.has(id) else null
	return n if is_instance_valid(n) else null


static func id_of(n: Variant) -> int:
	return int((n as Node).get_meta("net_id", -1)) if is_instance_valid(n) and n is Node else -1


## The body a machine plays with.
func body_at(peer: int) -> ForgePlayer:
	for id: int in entries:
		if int(entries[id].peer) == peer and not entries[id].bot:
			return body_of(id)
	return null


## Whoever has this number: a player, a bot, an enemy.
func anybody(id: int) -> Node:
	return body_of(id) if id > FoeSync.FIRST else (foes.find(id) if foes else null)


func _add_entry(id: int, char_id: String, nm: String, team: int, bot: bool, peer: int) -> void:
	entries[id] = {"node": null, "name": nm, "team": team, "kills": 0, "deaths": 0, "bot": bot, "peer": peer, "char": char_id}


## What a body needs before it goes into the level: its number, whose it is, what they're called.
func _enter(id: int, p: ForgePlayer) -> void:
	var e: Dictionary = entries[id]
	p.name = "P_%d" % id
	p.puppet = online and int(e.peer) != Net.my_id()
	p.team = int(e.team)
	p.display_name = e.name
	p.reflex_enabled = p.reflex_enabled and not online
	p.set_meta("net_id", id)
	e.node = p


var looks_at := {}               # a player who is out -> whom they're watching instead
var _states := 0

## Our own player is out and looks on at somebody else. The host has to know, so that there is somebody to see (FarPlay).
func watch_over(id: int) -> void:
	looks_at[local_id] = id
	if guest():
		ask(&"_watches", [id])


@rpc("any_peer", "reliable")
func _watches(id: int) -> void:
	looks_at[_from()] = id


## The name over somebody's head.
func _name_tag(p: ForgePlayer, color: Color, before := "") -> void:
	var l := Label3D.new()
	l.text = before + p.display_name
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.2
	l.pixel_size = 0.004
	l.font_size = 28
	l.outline_size = 6
	l.modulate = color
	p.add_child(l)


# ------------------------------------------------------------------ sending

## To every guest that is listening. (One that is still loading would only complain.)
func tell(method: StringName, args: Array) -> void:
	if not Net.is_online() or not is_inside_tree():
		return
	for g in guests:
		callv(&"rpc_id", [g, method] + args)


func ask(method: StringName, args: Array) -> void:
	if not Net.is_online() or not is_inside_tree():
		return
	callv(&"rpc_id", [1, method] + args)


## To every other machine, whoever we are. A guest's goes by way of the host, who knows who is listening.
func tell_all(method: StringName, args: Array) -> void:
	if Net.is_host():
		tell(method, args)
	else:
		ask(&"_pass_round", [method, args])


## To the machine that decides about `id`.
func tell_owner(id: int, method: StringName, args: Array) -> void:
	if not entries.has(id):
		return
	var peer := int(entries[id].peer)
	if Net.is_host() or peer == 1:
		callv(&"rpc_id", [peer, method] + args)
	else:
		ask(&"_pass_to", [id, method, args])


const PERSONAL := [&"_hit", &"_touch", &"_fire", &"_help"]
const ROUND := [&"_state", &"_rope", &"_fx_shot", &"_thrown", &"_built", &"_report_death", &"_wheels", &"_horn", &"_frame", &"_frame_shot", &"_arm", &"_drifter_gone"]


@rpc("any_peer", "reliable")
func _pass_to(id: int, method: StringName, args: Array) -> void:
	if Net.is_host() and method in PERSONAL and entries.has(id):
		callv(&"rpc_id", [int(entries[id].peer), method] + args)


@rpc("any_peer", "unreliable_ordered")
func _pass_quick(method: StringName, args: Array) -> void:
	_pass_round(method, args)


@rpc("any_peer", "reliable")
func _pass_round(method: StringName, args: Array) -> void:
	var from := _from()
	if not Net.is_host() or not method in ROUND or from == 0:
		return
	callv(method, args)
	for g in guests:
		if g != from:
			callv(&"rpc_id", [g, method] + args)


## Who has sent what we're just hearing. 0: we're on our way out of the scene, and it doesn't matter any more.
func _from() -> int:
	return multiplayer.get_remote_sender_id() if is_inside_tree() else 0


func _net_tick(real: float) -> void:
	if not online or not Net.is_online():
		return
	if not entries.has(local_id):              # the host may still have been loading when we knocked
		_knock_t -= real
		if _knock_t <= 0.0:
			_knock_t = 0.5
			ask(&"_client_ready", [])
		return
	if not _heard and guest():
		_heard = true
		Net.be_patient(false)
	_state_t -= real
	if _state_t <= 0.0:
		_state_t = STATE_EVERY
		_send_states()
	if not Net.is_host():
		return
	_platforms_t -= real
	if _platforms_t <= 0.0:
		_platforms_t = PLATFORMS_EVERY
		_send_platforms()
	_world_t -= real
	if _world_t <= 0.0:
		_world_t = WORLD_EVERY
		_send_world()
		if _world_turn % 2 == 0:
			_send_drifters()


## A guest has loaded the level: it hears of everything that isn't as the level file says.
func _welcome(to: int) -> void:
	if not guests.has(to):
		guests.append(to)
		Net.be_patient(false, to)
	for el: Elevator in level.elevators.values():
		var stop := el.target if el.moving else el.at
		_elevator.rpc_id(to, el.cell, stop, stop)
	for w: String in level.wires.all_on():
		_wire.rpc_id(to, w, true)
	if level.weather.on:
		_weather.rpc_id(to, level.weather.net_state())
	if level.space:
		for k: String in level.placed:
			var d: Variant = level.placed[k]
			if is_instance_valid(d) and d is Drifter and (d as Drifter).has_meta("made"):
				_loosened.rpc_id(to, k, d.get_meta("made")[0], d.get_meta("made")[1], (d as Drifter).global_transform)
	if not _told.is_empty():
		_world.rpc_id(to, _told, true)


func on_peer_left(id: int) -> void:
	guests.erase(id)
	if entries.has(id):
		var n := body_of(id)
		if n:
			n.queue_free()
		HUD.toast(Lang.t("%s left", entries[id].name), UiKit.DIM)
		entries.erase(id)


# ------------------------------------------------------------------ where everybody is

func _send_states() -> void:
	_states += 1
	_send_vehicles()
	for id: int in entries:
		var n := body_of(id)
		if n == null or n.puppet or n.away and (id + _states) % 8 != 0:        # nobody sees them: now and then will do
			continue
		var args := [id, n.global_transform, n.pitch, n.velocity, n.net_flags(), n.weapons.right if n.weapons else "", n.weapons.left if n.weapons else "", n.hp / maxf(n.max_hp, 1.0)]
		if Net.is_host():
			tell(&"_state", args)
		else:
			ask(&"_pass_quick", [&"_state", args])


## The vehicles that move on this machine: the one its player drives, and at the host everybody else's.
func _send_vehicles() -> void:
	for v in level.vehicles:
		if not is_instance_valid(v) or not v.runs_here() or not v.is_physics_processing() or v.away and (_states + v.get_index()) % 8 != 0:
			continue
		if v is Exoframe:
			_send_frame(v as Exoframe)
			continue
		var args := [ref_of(v), v.global_transform, v.velocity, v._turn]
		if Net.is_host():
			tell(&"_wheels", args)
		else:
			ask(&"_pass_quick", [&"_wheels", args])


# ------------------------------------------------------------------ Exoframes, and what drifts (§4.16, §10.19)

func _send_frame(f: Exoframe) -> void:
	var args := [ref_of(f), f.global_transform, f.velocity, f.told()]
	if Net.is_host():
		tell(&"_frame", args)
	else:
		ask(&"_pass_quick", [&"_frame", args])


@rpc("any_peer", "unreliable_ordered")
func _frame(t: Variant, at: Transform3D, vel: Vector3, what: Array) -> void:
	var f := deref(t) as Exoframe
	if f and not f.runs_here():
		f.net_move(at, vel, 0.0)
		f.hear(what)


## Somebody has shot with one: on the other machines it's only to look at.
@rpc("any_peer", "reliable")
func _frame_shot(t: Variant, what: String, from: Vector3, dir: Vector3, at: int) -> void:
	var f := deref(t) as Exoframe
	if f:
		f.guns.shot(what, from, dir, null, anybody(at) as Node3D if at != -1 else null)
		f.heard(1.3 if what == "laser" else 1.7)


func send_arm(f: Exoframe, i: int, what: String, thing: Node, v: Vector3) -> void:
	var t: Variant = ref_of(thing) if thing else null
	tell_all(&"_arm", [ref_of(f), i, what, t, v])


## An arm of somebody's has taken hold of something, or let go of it, or torn it off.
@rpc("any_peer", "reliable")
func _arm(t: Variant, i: int, what: String, thing: Variant, v: Vector3) -> void:
	var f := deref(t) as Exoframe
	var n := deref(thing) as Node3D if thing != null else null
	if f == null or i < 0 or i >= f.arms.size() or n == null:
		return
	if what == "tear":
		if Net.is_host() and n.has_method("torn") and n.grip_kind() == "tear":
			var left: Node3D = n.torn(f.arms[i])
			if left:
				_arm_gets.rpc_id(_from(), t, i, ref_of(left))
		return
	f.arms[i].heard(what, n, v)


## What a guest has torn off is in its claw.
@rpc("authority", "reliable")
func _arm_gets(t: Variant, i: int, thing: Variant) -> void:
	var f := deref(t) as Exoframe
	var n := deref(thing) as Node3D
	if f and n and f.runs_here():
		f.arms[i].get_hold(n)


@rpc("authority", "reliable")
func _loosened(key: String, prop: String, more: Dictionary, at: Transform3D) -> void:
	if level.space and not level.placed.has(key):
		level.space.add_loose(key, prop, more, at)


@rpc("any_peer", "reliable")
func _drifter_gone(key: String, boom := false) -> void:
	var d := level.placed.get(key) as Drifter if is_instance_valid(level.placed.get(key)) else null
	if d and not d.used:
		d.net_gone(boom)


@rpc("any_peer", "reliable")
func _shoves(key: String, impulse: Vector3) -> void:
	var d := deref(key) as Drifter
	if Net.is_host() and d:
		d.shove(impulse.limit_length(6000.0), d.global_position)


@rpc("any_peer", "reliable")
func _panel_done(key: String) -> void:
	var p := deref(key) as HackPanel
	if Net.is_host() and p and p.powered:
		p.finish()


const DRIFT_MANY := 24

## What moves by itself out there, as the host has it.
func _send_drifters() -> void:
	if level.space == null or guests.is_empty():
		return
	var out := {}
	for d: Drifter in get_tree().get_nodes_in_group("drifter"):
		if not d.news():
			continue
		var q := d.global_basis.get_rotation_quaternion()
		out[str(d.get_meta("key", ""))] = [d.global_position, Vector4(q.x, q.y, q.z, q.w), d.linear_velocity]
		if out.size() >= DRIFT_MANY:
			tell(&"_drifters", [out])
			out = {}
	if not out.is_empty():
		tell(&"_drifters", [out])


@rpc("authority", "unreliable")
func _drifters(list: Dictionary) -> void:
	for k: String in list:
		var d := deref(k) as Drifter
		if d:
			var w: Vector4 = list[k][1]
			d.net_move(list[k][0], Quaternion(w.x, w.y, w.z, w.w), list[k][2])


@rpc("any_peer", "unreliable_ordered")
func _wheels(t: Variant, at: Transform3D, vel: Vector3, turn: float) -> void:
	var v := deref(t) as Vehicle
	if v:
		v.net_move(at, vel, turn)


@rpc("any_peer", "reliable")
func _horn(t: Variant) -> void:
	var v := deref(t) as Vehicle
	if v:
		v.sound_horn()


## A guest's player has got out: they're out of it already, over there.
@rpc("any_peer", "reliable")
func _gets_out(t: Variant) -> void:
	var v := deref(t) as Vehicle
	var who := body_at(_from())
	if Net.is_host() and v and who and who.ride.on == v:
		who.ride.leave()


## They'd like to drive, now that nobody does.
@rpc("any_peer", "reliable")
func _shifts(t: Variant) -> void:
	var v := deref(t) as Vehicle
	var who := body_at(_from())
	if Net.is_host() and v and who and who.ride.on == v and v.driver() == null:
		v.put_in(0, who)


## What a guest has done to the vehicle it drives, by driving.
@rpc("any_peer", "reliable")
func _wears(t: Variant, amount: float) -> void:
	var v := deref(t) as Vehicle
	if Net.is_host() and v and v.driver() == body_at(_from()):
		v._suffer(minf(amount, 400.0), null)


@rpc("any_peer", "unreliable_ordered")
func _state(id: int, t: Transform3D, pitch: float, vel: Vector3, flags: int, right: String, left: String, health: float) -> void:
	var n := body_of(id)
	if n == null or not n.puppet:
		return
	n.hp = health * n.max_hp
	n.set_net_state(t, pitch, vel, flags)
	if n.weapons and (n.weapons.right != right or n.weapons.left != left) and right != "":
		n.weapons.right = right
		n.weapons.left = left
		n.weapons._refresh_models()


# ------------------------------------------------------------------ hits

## Something has been hit that another machine decides about: it's told, if that is up to us.
func pass_on(target: Node, info: Dictionary) -> Dictionary:
	if target is ForgePlayer:
		return route_damage(target, info)
	return send_hit(target, info) if guest() and counts(info.get("source")) else {}


## A shot has hit somebody who plays on another machine: it goes there. What nobody has done to them (gas, spikes, a
## fall) their own machine sees to; a blast is the exception, those are the host's.
func route_damage(victim: ForgePlayer, info: Dictionary) -> Dictionary:
	var vid := id_of(victim)
	var src: Variant = info.get("source")
	if not online or not entries.has(vid) or not counts(src):
		return {}
	if not is_instance_valid(src) and str(info.get("kind", "")) != "blast":
		return {}
	if int(entries[vid].peer) == Net.my_id():
		return {}
	var amount := float(info.get("amount", 0.0))
	if amount > 0.0:
		victim.show_hit(info)
	tell_owner(vid, &"_hit", [vid, id_of(src), amount, str(info.get("kind", "bullet")), info.get("point", Vector3.ZERO), info.get("dir", Vector3.ZERO), (info.get("launch", Vector3.ZERO) as Vector3) + (info.get("shove", Vector3.ZERO) as Vector3) / 0.45, float(info.get("stun", 0.0)), info.get("light") == true])
	return {"dealt": amount, "killed": false}


@rpc("any_peer", "reliable")
func _hit(vid: int, aid: int, amount: float, kind: String, point: Vector3, dir: Vector3, launch: Vector3, stun: float, light: bool) -> void:
	var n := body_of(vid)
	if n == null or n.puppet:
		return
	var info := {"light": light, "amount": amount, "kind": kind, "point": point, "dir": dir, "launch": launch}
	var src := anybody(aid)
	if src:
		info["source"] = src
	if stun > 0.0:
		info["stun"] = stun
	n.take_damage(info)
	FireSystem.on_hit(n, info)


## A guest: our player has hit something that is the host's. What we say has come of it is only a guess, for the
## crosshair; a kill is told by the host.
func send_hit(target: Node, info: Dictionary) -> Dictionary:
	var t: Variant = ref_of(target)
	if t == null:
		return {}
	var small := {}
	for k: String in ["amount", "kind", "point", "dir", "launch", "shove", "stun", "light", "bleed", "mark", "weapon", "headshot_ok", "crit", "status", "slow", "plate"]:
		if info.has(k):
			small[k] = info[k]
	ask(&"_hit_thing", [t, small, id_of(info.get("source"))])
	return target.show_hit(info) if target.has_method("show_hit") else {"dealt": float(info.get("amount", 0.0)), "killed": false}


@rpc("any_peer", "reliable")
func _hit_thing(t: Variant, info: Dictionary, by: int) -> void:
	var n := deref(t)
	var who := body_of(by)
	if not Net.is_host() or n == null or who == null or not n.has_method("take_damage"):
		return
	info["source"] = who
	var r: Variant = n.take_damage(info)       # not Combat.apply: how hard they hit was worked out where they are
	if is_instance_valid(n):
		FireSystem.on_hit(n, info)
	if not n is Enemy and r is Dictionary and r.get("killed", false) == true:
		_killed.rpc_id(int(entries[by].peer), t)         # an enemy's death is told to everybody (FoeSync)


@rpc("authority", "reliable")
func _killed(t: Variant) -> void:
	var p := body_of(local_id)
	if p:
		p.report_hit(deref(t), {"killed": true, "dealt": 1.0})


## How a thing of the level, an enemy or a person is called on every machine. null: it has no name out there.
func ref_of(n: Node) -> Variant:
	if n.has_meta("key"):
		return str(n.get_meta("key"))
	var id: Variant = id_of(n)
	return id if id != -1 else null


func deref(t: Variant) -> Node:
	if t is String:
		var n: Variant = level.placed.get(t)
		return n if is_instance_valid(n) else null
	return anybody(int(t))


# ------------------------------------------------------------------ a guest's hands

## Is this worked where the host is, when a guest lays a hand on it? A door, a lift, a cable or a conversation only
## concerns the one who does it.
func asks_host(n: Node) -> bool:
	if not guest() or ref_of(n) == null:
		return false
	return n is Terminal or n is AlarmPanel or n is ForgeNPC and (n as ForgeNPC).escort or n is Companion or n.get("net_use") == true


func ask_use(n: Node) -> void:
	ask(&"_use_thing", [ref_of(n)])


@rpc("any_peer", "reliable")
func _use_thing(t: Variant) -> void:
	var n := deref(t)
	var who := body_at(_from())
	if Net.is_host() and n and who and n.has_method("interact") and who.is_alive() and (n as Node3D).global_position.distance_to(who.global_position) < HAND:
		n.interact(who)


## Something else is done to somebody another machine decides about: "stun", "shatter", "seize"... `args` may hold bodies.
func send_touch(n: Node, what: StringName, args := []) -> void:
	var t: Variant = ref_of(n)
	if t == null:
		return
	var out := [t, what, args.map(func(a: Variant) -> Variant: return {"id": id_of(a)} if a is Node else a)]
	if n is ForgePlayer:
		tell_owner(int(t), &"_touch", out)
	elif guest():
		ask(&"_touch", out)


@rpc("any_peer", "reliable")
func _touch(t: Variant, what: StringName, args: Array) -> void:
	var n := deref(t)
	if n and mine(n) and what in TOUCHES and n.has_method(what):
		n.callv(what, args.map(func(a: Variant) -> Variant: return anybody(int(a.id)) if a is Dictionary and a.has("id") else a))


## Fire, or something that burns well, on somebody another machine decides about: "burn", "soak".
func send_fire(what: String, target: Node, source: Node) -> void:
	var t: Variant = ref_of(target)
	if t == null:
		return
	if target is ForgePlayer:
		tell_owner(int(t), &"_fire", [what, t, id_of(source)])
	elif guest():
		ask(&"_fire", [what, t, id_of(source)])


@rpc("any_peer", "reliable")
func _fire(what: String, t: Variant, by: int) -> void:
	var n := deref(t)
	if n == null or not mine(n):
		return
	if what == "soak":
		FireSystem.soak(n)
	else:
		FireSystem.ignite(n, anybody(by))


func send_noise(pos: Vector3, radius: float) -> void:
	ask(&"_noise", [pos, radius])


@rpc("any_peer", "reliable")
func _noise(pos: Vector3, radius: float) -> void:
	if Net.is_host():
		level.alert_near(pos, radius, body_at(_from()))


## A guest's blast (or, radius 0, a shot) where something could catch fire.
func send_spark(pos: Vector3, radius: float) -> void:
	ask(&"_spark", [pos, radius])


@rpc("any_peer", "reliable")
func _spark(pos: Vector3, radius: float) -> void:
	if not Net.is_host():
		return
	var who := body_at(_from())
	if radius > 0.0:
		FireSystem.on_blast(self, pos, radius, who)
	else:
		FireSystem.on_impact(self, pos, "bullet", who)


## Somebody has taken something that there is only one of: it's gone for everybody.
func took(p: Pickup, by: ForgePlayer) -> void:
	var t: Variant = ref_of(p)
	if t == null:
		return
	if Net.is_host():
		_gone_to(p, by)
	else:
		ask(&"_took", [t])


@rpc("any_peer", "reliable")
func _took(t: Variant) -> void:
	var p := deref(t) as Pickup
	var who := body_at(_from())
	if Net.is_host() and p and p.visible and who:
		_gone_to(p, who)
		if p.kind == "collectible":
			Story.emit_event("collect", {"id": p.id})
		p.taken_away(who)


## Host: a keycard is as good as everybody's.
func _gone_to(p: Pickup, by: ForgePlayer) -> void:
	if p.kind == "key":
		_key(p.id, by.display_name)
		tell(&"_key", [p.id, by.display_name])


@rpc("authority", "reliable")
func _key(id: String, who: String) -> void:
	for n in people():
		n.keys[id] = true
	HUD.toast(Lang.t("%s has the %s keycard", [who, Lang.c("keycard", id)]), Door.LOCK_COLORS.get(id, UiKit.OK))


# ------------------------------------------------------------------ what has become of the level

static func _said_by(n: Node) -> Dictionary:
	var d: Dictionary = n.net_state() if n.has_method("net_state") else (n.save_state() if n.has_method("save_state") else {})
	if FireSystem.is_burning(n):
		d = d.duplicate()
		d["on_fire"] = true
	return d


func _send_world() -> void:
	var news := {}
	var keys := level.placed.keys()
	for i in range(_world_turn, keys.size(), WORLD_ROUND):
		var k: String = keys[i]
		var n: Variant = level.placed[k]
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
			if not _told.has(k) or _told[k] != null:
				_told[k] = null
				news[k] = null
			continue
		if n is MovingPlatform or n is Elevator or n is ForgeNPC or n is Pickup and not (n as Pickup).shared():
			continue                          # they have a way of their own, or everybody has theirs
		var d := _said_by(n)
		var before: Variant = _told.get(k)
		if d != (before if before != null else {}):
			_told[k] = d.duplicate(true)
			news[k] = _told[k]
	_world_turn = (_world_turn + 1) % WORLD_ROUND
	if not news.is_empty():
		tell(&"_world", [news, false])


## `quietly`: it had happened before we came.
@rpc("authority", "reliable")
func _world(news: Dictionary, quietly: bool) -> void:
	for k: String in news:
		var n: Variant = level.placed.get(k)
		if not is_instance_valid(n) or (n as Node).is_queued_for_deletion():
			continue
		if news[k] == null:
			if n is Pickup and not (n as Pickup).shared():
				continue
			if n.has_method("net_gone") and not quietly:
				n.net_gone()
				continue
			if n is BreakableWall:
				level.break_wall((n as BreakableWall).cell)
			(n as Node).queue_free()
			continue
		var d: Dictionary = news[k]
		if d.get("on_fire", false) == true:
			if n is LiquidPuddle:
				(n as LiquidPuddle).light(null)
			else:
				FireSystem.light_copy(n)
			d = d.duplicate()
			d.erase("on_fire")
		elif not n is LiquidPuddle:
			FireSystem.extinguish(n)
		if n.has_method("net_load"):
			n.net_load(d)
		elif n.has_method("load_state") and not d.is_empty():
			n.load_state(d)


# ------------------------------------------------------------------ elevators, switches and platforms: the host sends them

func ask_elevator(cell: Vector2i, to: int) -> void:
	ask(&"_ask_elevator", [cell, to])


func send_elevator(cell: Vector2i, from: int, to: int) -> void:
	tell(&"_elevator", [cell, from, to])
	_elevator(cell, from, to)


@rpc("any_peer", "reliable")
func _ask_elevator(cell: Vector2i, to: int) -> void:
	if Net.is_host() and level.elevators.has(cell):
		(level.elevators[cell] as Elevator).call_to(to)


@rpc("authority", "reliable")
func _elevator(cell: Vector2i, from: int, to: int) -> void:
	var el: Elevator = level.elevators.get(cell)
	if el and from >= 0 and from < el.stops.size() and to >= 0 and to < el.stops.size():
		el.depart(from, to)


## The weather turns (§10.14): the host's goes for everybody.
func send_weather(how: Dictionary) -> void:
	tell(&"_weather", [how])


@rpc("authority", "reliable")
func _weather(how: Dictionary) -> void:
	level.weather.net_load(how)


func send_thunder(far: float) -> void:
	tell(&"_thunder", [far])


@rpc("authority", "reliable")
func _thunder(far: float) -> void:
	level.weather.thunder(far)


func send_strike(at: Vector3) -> void:
	tell(&"_strike", [at])


@rpc("authority", "reliable")
func _strike(at: Vector3) -> void:
	level.weather.strike(at)


func ask_wire(wire: String, on: bool) -> void:
	ask(&"_ask_wire", [wire, on])


func send_wire(wire: String, on: bool) -> void:
	tell(&"_wire", [wire, on])
	_wire(wire, on)


@rpc("any_peer", "reliable")
func _ask_wire(wire: String, on: bool) -> void:
	if Net.is_host() and Wires.of(level.data).has(wire):
		level.wires.turn(wire, on)


## A guest has thrown a switch.
func ask_switch(cell: Vector3i) -> void:
	ask(&"_ask_switch", [cell])


@rpc("any_peer", "reliable")
func _ask_switch(cell: Vector3i) -> void:
	var s := level.placed.get(LevelData.key(cell.z, cell.x, cell.y)) as Switch
	if Net.is_host() and s:
		s.use()


@rpc("authority", "reliable")
func _wire(wire: String, on: bool) -> void:
	level.wires.set_state(wire, on)


@rpc("authority", "unreliable_ordered")
func _platforms(states: Dictionary) -> void:
	for k: String in states:
		var p := level.placed.get(k) as MovingPlatform
		if p:
			p.set_net_state(states[k])
	level.wires.set_time(float(states.get("t", 0.0)))


func _send_platforms() -> void:
	var out := {"t": level.wires.time()}
	for k: String in level.placed:
		var p: Variant = level.placed[k]
		if is_instance_valid(p) and p is MovingPlatform and p.kind in ["moving", "blinking"]:
			out[k] = p.net_state()
	if out.size() > 1 or level.space or not (level.data.meta.get("clocks", {}) as Dictionary).is_empty():
		tell(&"_platforms", [out])


# ------------------------------------------------------------------ ropes and shots, to look at

## Somebody's grapple hook goes out to a place, or comes back (INF).
func send_rope(who: ForgePlayer, to: Vector3) -> void:
	if online and id_of(who) != -1:
		tell_all(&"_rope", [id_of(who), to])


@rpc("any_peer", "reliable")
func _rope(id: int, to: Vector3) -> void:
	var n := body_of(id)
	if n and n.puppet:
		n.grapple.set_net(to)


## Muzzle FX for the other machines (they draw the tracer / a harmless projectile).
func local_shot(p: ForgePlayer, from: Vector3, dir: Vector3, key: String) -> void:
	if not online:
		return
	if Net.is_host():
		tell(&"_fx_shot", [id_of(p), from, dir, key])
	else:
		ask(&"_pass_quick", [&"_fx_shot", [id_of(p), from, dir, key]])


@rpc("any_peer", "unreliable")
func _fx_shot(id: int, from: Vector3, dir: Vector3, key: String) -> void:
	var w: Dictionary = Registry.weapon(key)
	Sfx.shot(w.get("sound", "pistol"), from, dir, float(w.get("range", 100.0)), -2.0)
	var who := body_of(id)
	if who and who.puppet:
		who.fired.emit(from)          # companions and the response squad take notice
	if w.get("type", "") == "projectile":
		_thrown(from, dir, w.get("projectile", {}))
		return
	var hit := Combat.ray(get_world_3d().direct_space_state, from, from + dir * float(w.get("range", 90.0)), [who] if who else [], Layers.WORLD)
	var end: Vector3 = hit.position if not hit.is_empty() else from + dir * 90.0
	Fx.tracer(self, from, end, Color(w.get("tracer", "#ffd890")))


## An ability has thrown something: the others see it fly, and burst if it does. What it does to anybody is told by itself.
func send_thrown(p: Projectile, row: Dictionary) -> void:
	if online:
		tell_all(&"_thrown", [p.global_position, p.velocity.normalized(), row.merged({"speed": p.velocity.length(), "shootable": false}, true)])


@rpc("any_peer", "reliable")
func _thrown(from: Vector3, dir: Vector3, row: Dictionary) -> void:
	Projectile.spawn(self, from, dir, row, null, 0.0).harmless = true


## A name for something that wasn't in the level file, the same on every machine.
func new_key() -> String:
	_keys += 1
	return "~%d_%d" % [Net.my_id(), _keys]


## Somebody has put something up: the others get one that looks like it.
func send_built(what: String, args: Array) -> void:
	if online:
		tell_all(&"_built", [what, args])


@rpc("any_peer", "reliable")
func _built(what: String, a: Array) -> void:
	match what:
		"puddle":
			FireSystem.make_puddle(self, a[0], a[1], a[2], a[3])
		"flames":
			var who := body_of(int(a[0]))
			if who:
				Fx.flames(who.head, a[1], a[2], a[3])
				Sfx.play_at("flame", who.head.global_position, 3.0)
		"smoke":
			Fx.smoke(self, a[0], a[1], int(a[2]), a[3], a[4])
			Sfx.play_at("exhale" if float(a[3]) < 0.4 else "poof", a[0], 0.0)
		"fists", "last_fist":
			var who := body_of(int(a[0]))
			if who and what == "fists":
				FistStorm.start(who, a[1], a[2])
				Sfx.play_at("kiai", who.head.global_position, 0.0)
			elif who:
				for s in who.head.get_children():
					if s is FistStorm:
						(s as FistStorm).left = 0.0
				FistStorm.finish(who, a[1])
		"decoys":
			Decoy.put(body_of(int(a[0])), int(a[1]), a[2], a[3], a[4], a[5], str(a[6]))
		"decoy_gone":
			Decoy.gone(get_tree(), str(a[0]))
		"wall":
			var w := ShieldWall.new()
			w.copy = true
			w.life = a[2]
			w.hp = a[3]
			w.size = a[4]
			w.color = a[5]
			add_child(w)
			w.global_position = a[0]
			w.rotation.y = a[1]
		"turret":
			var t := DeployableTurret.new()
			t.copy = true
			t.life = a[2]
			t.team = int(a[3])
			t.owner_actor = body_of(int(a[4]))
			add_child(t)
			t.global_position = a[0]
			t.rotation.y = a[1]


# ------------------------------------------------------------------ what the host has to say

@rpc("authority", "reliable")
func _toast(text: String, color: Color, time: float) -> void:
	HUD.toast(text, color, time)


@rpc("authority", "reliable")
func _banner(big: String, small: String, color: Color) -> void:
	HUD.banner(big, small, color)


@rpc("authority", "reliable")
func _sound(key: String) -> void:
	Sfx.play(key, -2.0, 0.0)


@rpc("authority", "reliable")
func _radio(speaker: String, text: String, secs: float) -> void:
	DialogueRunner.radio(speaker, text, secs)


# ------------------------------------------------------------------ up and down

## Somebody here lends a hand to a player at another machine.
func send_help(to: ForgePlayer, from: ForgePlayer) -> void:
	tell_owner(id_of(to), &"_help", [id_of(to), id_of(from)])


@rpc("any_peer", "reliable")
func _help(id: int, by: int) -> void:
	var n := body_of(id)
	if n and not n.puppet:
		n.helped(body_of(by))


# ------------------------------------------------------------------ enemies (FoeSync), as they reach a guest

@rpc("authority", "reliable")
func foes_come(cards: Array) -> void:
	if foes:
		foes.come(cards)


@rpc("authority", "unreliable_ordered", "call_remote", 1)
func foe_states(list: PackedFloat32Array) -> void:
	if foes:
		foes.states(list)


@rpc("authority", "reliable")
func foe_gone(id: int, killer: int, launch: Vector3, lost: bool, head: bool) -> void:
	if foes:
		foes.gone(id, killer, launch, lost, head)


## The host's enemies shoot: everybody sees it. `ends`: where the bullets went.
func foe_shot(e: Enemy, from: Vector3, ends: PackedVector3Array) -> void:
	if hosting():
		tell(&"_foe_shot", [id_of(e), from, ends])


@rpc("authority", "unreliable")
func _foe_shot(id: int, from: Vector3, ends: PackedVector3Array) -> void:
	var e := anybody(id) as Enemy
	if e:
		e.show_shot(from, ends)


## Something of theirs that has to be seen: "mark" (a ring on the floor), "lane", "quake", "boom", "phase", "shot"...
func show_all(what: String, args: Array) -> void:
	if hosting():
		tell(&"_show", [what, args])


@rpc("authority", "reliable")
func _show(what: String, a: Array) -> void:
	match what:
		"mark":
			GroundMark.circle(self, a[0], a[1], a[2])
		"lane":
			GroundMark.lane(self, a[0], a[1], a[2], a[3], a[4])
		"quake":
			EnemyMove.show_quake(self, a[0], a[1])
		"boom":
			Fx.explosion(self, a[0], a[1])
			Sfx.play_at("explosion", a[0], -2.0)
		"flies":
			for dir: Vector3 in a[1]:
				var p := Projectile.spawn(self, a[0] + dir * float(a[3]), dir, a[2], null, 0.0)
				p.harmless = true
				p.theirs = true
				if a.size() > 4:                                   # one that comes after somebody
					p.homing_target = SpaceFoe.body_of(anybody(int(a[4])))
		"phase":
			var e := anybody(int(a[0])) as Enemy
			if e:
				e.show_phase(int(a[1]))
		"noise":
			Sfx.play_at(str(a[0]), a[1], float(a[2]), float(a[3]))
		"pulse":
			SpaceKeeper.pulse_here(self, a, anybody(int(a[4])) as Node3D)
		"beam":
			var e := anybody(int(a[0])) as Enemy
			if e:
				e.show_beam(float(a[1]), float(a[2]))
		"plate":
			var e := anybody(int(a[0])) as Enemy
			if e:
				e.lose_plate(int(a[1]))
		"bare":
			var e := anybody(int(a[0])) as SpaceFoe
			if e:
				e.show_bare()
		"claw":
			var e := anybody(int(a[0])) as Enemy
			if e:
				e.claw()


## A guest has shot something of theirs out of the air.
func send_shot_down(at: Vector3) -> void:
	ask(&"_shot_down", [at])


@rpc("any_peer", "reliable")
func _shot_down(at: Vector3) -> void:
	if not Net.is_host():
		return
	var best: Projectile = null
	var bd := 5.0
	for p: Projectile in get_tree().get_nodes_in_group("projectile"):
		var d := p.global_position.distance_to(at)
		if p.shootable and not p.harmless and d < bd:
			bd = d
			best = p
	if best:
		best.take_damage({"source": body_at(_from())})
