class_name ArenaMatch
extends Node3D
## Arena shooter matches (game/scenes/arena.tscn), offline against bots or online over ENet:
## free-for-all and team deathmatch, respawns at the safest spawn marker, pickups, score and
## time limits, kill feed, scoreboard (Tab), results and rematch. Modes are rows in MODES; a game
## can add more (objective modes plug in by extending this class and overriding the hooks).
## Online model: each machine owns its own player (health, death); the host owns bots, scores,
## respawns. Hits on a remote body are routed to that body's owner.

const MODES := {
	"ffa": {"name": "Free-for-all", "teams": false},
	"tdm": {"name": "Team deathmatch", "teams": true},
	"duel": {"name": "Duel (1v1)", "teams": false, "max_bots": 1},
}
const RESPAWN := 3.0
const BOT_ID := 1000
const BOT_NAMES := ["Rook", "Vesper", "Gauge", "Tally", "Moth", "Ferro", "Quill", "Sable", "Brindle", "Juno", "Kestrel", "Patch"]
const TEAM_COLORS := [Color(1.0, 0.35, 0.35), Color(0.35, 0.6, 1.0)]

static var current: ArenaMatch

var level: GridLevel
var hud: HUD
var mode := "ffa"
var params := {}
var entries := {}              # id -> {node, name, team, kills, deaths, bot, peer, char}
var local_id := 1
var score_limit := 15
var time_left := 300.0
var over := false
var online := false
var _platforms_t := 0.0
var _state_t := 0.0
var _respawns := {}            # id -> seconds left
var _board: Control
var _board_label: Label
var _top: Label


func _ready() -> void:
	current = self
	params = Game.params
	online = bool(params.get("online", false)) and Net.is_online()
	mode = params.get("mode", "ffa")
	score_limit = int(params.get("score_limit", 15))
	time_left = float(params.get("time_limit", 300.0))
	var path: String = params.get("level", Registry.path("arena_level", ""))
	var data: LevelData = params.level_data if params.has("level_data") else LevelData.load_file(path)
	if data == null:
		data = LevelData.blank(16, 16)
	data.meta["drop_weapons"] = data.meta.get("drop_weapons", true)
	level = GridLevel.create(data)
	add_child(level)
	hud = HUD.new()
	add_child(hud)
	hud.set_mode("arena")
	hud.chart(SeenMap.new(level))
	_build_board()
	local_id = Net.my_id() if online else 1
	if not online:
		_add_entry(local_id, Game.runner, str(Game.settings.player_name), _team_for(0), false, 1)
		_spawn_body(local_id)
		var bots := int(params.get("bots", 5))
		if MODES.get(mode, {}).has("max_bots"):
			bots = mini(bots, int(MODES[mode].max_bots))
		for i in bots:
			var chars: Array = Registry.character_order
			_add_entry(BOT_ID + i, chars[(i + 1) % chars.size()], BOT_NAMES[i % BOT_NAMES.size()], _team_for(i + 1), true, 1)
			_spawn_body(BOT_ID + i)
	elif multiplayer.is_server():
		_host_setup()
	else:
		_client_ready.rpc_id(1)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	HUD.toast("%s  ·  first to %d" % [MODES.get(mode, {}).get("name", mode), score_limit], UiKit.ACCENT, 4.0)


func _exit_tree() -> void:
	if current == self:
		current = null


func is_team_mode() -> bool:
	return bool(MODES.get(mode, {}).get("teams", false))


func _team_for(i: int) -> int:
	return i % 2 if is_team_mode() else 100 + i


func _add_entry(id: int, char_id: String, nm: String, team: int, bot: bool, peer: int) -> void:
	entries[id] = {"node": null, "name": nm, "team": team, "kills": 0, "deaths": 0, "bot": bot, "peer": peer, "char": char_id}


func _spawn_body(id: int, pos := Vector3.INF, yaw := 0.0) -> ForgePlayer:
	var e: Dictionary = entries[id]
	var local: bool = (not online and not e.bot) or (online and int(e.peer) == Net.my_id() and not e.bot)
	var owned: bool = local or (e.bot and (not online or multiplayer.is_server()))
	var brain: ActorBrain = null
	if local:
		brain = LocalBrain.new()
	elif owned:
		var bb := BotBrain.new()
		bb.difficulty = int(params.get("difficulty", 1))
		brain = bb
	var p := ForgePlayer.new()
	p.setup(e.char, brain, local)
	if brain is BotBrain:
		p.damage_scale = float((brain as BotBrain).skill().get("damage", 1.0))
	p.name = "P_%d" % id
	p.puppet = not owned
	p.team = int(e.team)
	p.display_name = e.name
	p.reflex_enabled = false
	p.set_meta("net_id", id)
	if pos == Vector3.INF:
		var sp := pick_spawn(p.team)
		pos = sp.pos
		yaw = sp.yaw
	p.position = pos + Vector3.UP * 0.1
	p.rotation.y = yaw
	add_child(p)
	p.died.connect(_on_died)
	e.node = p
	if local:
		hud.bind(p)
	if not local and p.body_model and is_team_mode():
		p.body_model.call_deferred("set_tint", TEAM_COLORS[int(e.team) % 2].lerp(Color.WHITE, 0.55))
	if not local:
		_name_tag(p, e)
	return p


func _name_tag(p: ForgePlayer, e: Dictionary) -> void:
	var l := Label3D.new()
	l.text = e.name
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 2.2
	l.pixel_size = 0.004
	l.font_size = 28
	l.outline_size = 6
	l.modulate = TEAM_COLORS[int(e.team) % 2] if is_team_mode() else Color(1, 0.9, 0.8)
	p.add_child(l)


## The spawn marker farthest from living hostiles (team spawns in team modes).
func pick_spawn(team: int) -> Dictionary:
	var chars := "S"
	if is_team_mode():
		chars = "R" if team % 2 == 0 else "B"
	var pts := level.spawn_points(chars)
	if pts.is_empty():
		pts = level.spawn_points("SRB")
	if pts.is_empty():
		return {"pos": Vector3(4.5, 0, 4.5), "yaw": 0.0}
	var best: Dictionary = pts[randi() % pts.size()]
	var best_d := -1.0
	for pt: Dictionary in pts:
		var md := INF
		for id in entries:
			var n: ForgePlayer = entries[id].node
			if n and is_instance_valid(n) and n.is_alive() and n.team != team:
				md = minf(md, n.global_position.distance_to(pt.pos))
		md += randf() * 4.0
		if md > best_d:
			best_d = md
			best = pt
	return {"pos": best.pos, "yaw": -int(best.rot) * PI / 2.0}


# ------------------------------------------------------------------ deaths, scores, respawns

func _on_died(who: ForgePlayer, killer: Node) -> void:
	var vid: int = who.get_meta("net_id", 0)
	var kid: int = killer.get_meta("net_id", -1) if killer and is_instance_valid(killer) and killer.has_meta("net_id") else -1
	if online:
		if not who.puppet:
			_report_death.rpc(vid, kid)
		return
	_score_death(vid, kid)


func _score_death(vid: int, kid: int) -> void:
	if not entries.has(vid):
		return
	entries[vid].deaths = int(entries[vid].deaths) + 1
	var vname: String = entries[vid].name
	if kid >= 0 and kid != vid and entries.has(kid):
		entries[kid].kills = int(entries[kid].kills) + 1
		HUD.toast("%s  >  %s" % [entries[kid].name, vname], UiKit.WARN if kid == local_id else UiKit.TEXT, 3.0)
	else:
		entries[vid].kills = int(entries[vid].kills) - 1
		HUD.toast("%s blew it" % vname, UiKit.DIM, 3.0)
	_respawns[vid] = RESPAWN
	_check_win()


func _check_win() -> void:
	if over:
		return
	if is_team_mode():
		var ts := team_scores()
		for t in ts:
			if ts[t] >= score_limit:
				_end("%s team wins" % ["Red", "Blue"][int(t) % 2])
				return
	else:
		for id in entries:
			if int(entries[id].kills) >= score_limit:
				_end("%s wins" % entries[id].name)
				return


func team_scores() -> Dictionary:
	var ts := {0: 0, 1: 0}
	for id in entries:
		ts[int(entries[id].team) % 2] = int(ts.get(int(entries[id].team) % 2, 0)) + int(entries[id].kills)
	return ts


func _end(text: String) -> void:
	if over:
		return
	over = true
	if online and multiplayer.is_server():
		_end_remote.rpc(text)
	for id in entries:
		var n: ForgePlayer = entries[id].node
		if n and is_instance_valid(n) and n.brain:
			n.brain.set("enabled", false)
	var buttons := []
	if not online or multiplayer.is_server():
		buttons.append(["Rematch", func() -> void:
			if online:
				Net.start_match(params)
			else:
				Game.goto(scene_file_path, params)])
	buttons.append(["Main menu", func() -> void:
		Net.leave()
		Game.goto_menu()])
	hud.end_screen(text, _board_text(), true, buttons)


@rpc("authority", "reliable")
func _end_remote(text: String) -> void:
	_end(text)


func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	if not over and (not online or multiplayer.is_server()):
		time_left -= real
		if time_left <= 0.0:
			var best := ""
			var bk := -999
			for id in entries:
				if int(entries[id].kills) > bk:
					bk = int(entries[id].kills)
					best = entries[id].name
			_end("Time! %s leads" % best)
	hud.timer_value = maxf(time_left, 0.0)
	if is_instance_valid(hud.player) and hud.map:
		hud.map.tick(hud.player, real, entries.values().map(func(e: Dictionary) -> Variant: return e.node).filter(func(n: Variant) -> bool:
			return is_instance_valid(n) and n != hud.player and n.is_alive() and Combat.hostile(hud.player, n)))
	for id in _respawns.keys():
		_respawns[id] = float(_respawns[id]) - real
		if _respawns[id] <= 0.0:
			_respawns.erase(id)
			_respawn(id)
	_update_top()
	_board.visible = Input.is_action_pressed("scoreboard") and not over
	if _board.visible:
		_board_label.text = _board_text()
	if online:
		_state_t -= real
		if _state_t <= 0.0:
			_state_t = 0.05
			_send_states()
		_platforms_t -= real
		if _platforms_t <= 0.0 and multiplayer.is_server():
			_platforms_t = 0.5
			_send_platforms()


func _respawn(id: int) -> void:
	if not entries.has(id):
		return
	var n: ForgePlayer = entries[id].node
	var sp := pick_spawn(int(entries[id].team))
	if online:
		if multiplayer.is_server():
			_respawn_remote.rpc(id, sp.pos, sp.yaw)
		return
	if n and is_instance_valid(n):
		n.respawn(sp.pos + Vector3.UP * 0.1, sp.yaw)
		Fx.burst(n, sp.pos + Vector3.UP, Vector3.UP, Color(0.5, 0.9, 1.0), 16, 3.0, 0.06, 3.0, 0.0, 0.5)


func _update_top() -> void:
	if is_team_mode():
		var ts := team_scores()
		_top.text = "RED %d   ·   %d BLUE      (to %d)" % [ts[0], ts[1], score_limit]
	else:
		var me: Dictionary = entries.get(local_id, {})
		var lead := 0
		for id in entries:
			lead = maxi(lead, int(entries[id].kills))
		_top.text = "You %d   ·   Lead %d      (to %d)" % [int(me.get("kills", 0)), lead, score_limit]


func _build_board() -> void:
	_top = UiKit.label("", 22, UiKit.TEXT)
	_top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top.position = Vector2(-300, 14)
	_top.size = Vector2(600, 30)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.add_theme_color_override("font_outline_color", Color.BLACK)
	_top.add_theme_constant_override("outline_size", 6)
	hud.extra.add_child(_top)
	var p := UiKit.panel(Vector2(560, 0))
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-280, -200)
	hud.extra.add_child(p)
	_board_label = UiKit.label("", 17, UiKit.TEXT)
	p.add_child(_board_label)
	_board = p
	p.visible = false


func _board_text() -> String:
	var ids := entries.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return int(entries[a].kills) > int(entries[b].kills))
	var lines := PackedStringArray(["%-18s %-12s %6s %6s" % ["Name", "Operator", "Kills", "Deaths"]])
	for id in ids:
		var e: Dictionary = entries[id]
		var tag := ""
		if is_team_mode():
			tag = ["[R] ", "[B] "][int(e.team) % 2]
		lines.append("%-18s %-12s %6d %6d" % [tag + str(e.name) + (" (bot)" if e.bot else ""), Registry.character(e.char).get("name", "").split(" ")[0], int(e.kills), int(e.deaths)])
	return "\n".join(lines)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5 and bool(params.get("from_editor", false)):
		LevelEditor.back_from_playtest(params)
		return
	if e.is_action_pressed("pause") and not ModalPanel.any_open() and not over:
		var extra := [["Leave match", func() -> void:
			Net.leave()
			Game.goto_menu()]]
		if bool(params.get("from_editor", false)):
			extra.push_front(["Back to editor", func() -> void: LevelEditor.back_from_playtest(params)])
		var pm := PauseMenu.open_menu(extra)
		if online:
			pm.pause_game = false
			get_tree().paused = false


# ------------------------------------------------------------------ online

func _host_setup() -> void:
	var i := 0
	for pid in Net.roster:
		var r: Dictionary = Net.roster[pid]
		_add_entry(int(pid), r.get("char", Registry.character_order[0]), r.get("name", "Player"), _team_for(int(r.get("team", i)) if is_team_mode() else i), false, int(pid))
		i += 1
	var bots := int(params.get("bots", 0))
	for b in bots:
		var chars: Array = Registry.character_order
		_add_entry(BOT_ID + b, chars[(b + 1) % chars.size()], BOT_NAMES[b % BOT_NAMES.size()], _team_for(i + b), true, 1)
	for id in entries:
		var sp := pick_spawn(int(entries[id].team))
		entries[id]["spawn"] = sp
		_spawn_body(id, sp.pos, sp.yaw)


@rpc("any_peer", "reliable")
func _client_ready() -> void:
	if not multiplayer.is_server():
		return
	var to := multiplayer.get_remote_sender_id()
	for id in entries:
		var e: Dictionary = entries[id]
		var n: ForgePlayer = e.node
		var pos: Vector3 = n.global_position if n else Vector3.ZERO
		_spawn_remote.rpc_id(to, id, e.char, e.name, int(e.team), bool(e.bot), int(e.peer), pos, n.yaw if n else 0.0)
	for el: Elevator in level.elevators.values():
		var stop := el.target if el.moving else el.at
		_elevator.rpc_id(to, el.cell, stop, stop)
	for w: String in level.wires.all_on():
		_wire.rpc_id(to, w, true)


# ------------------------------------------------------------------ elevators: the host sends them

func ask_elevator(cell: Vector2i, to: int) -> void:
	_ask_elevator.rpc_id(1, cell, to)


func send_elevator(cell: Vector2i, from: int, to: int) -> void:
	_elevator.rpc(cell, from, to)


@rpc("any_peer", "reliable")
func _ask_elevator(cell: Vector2i, to: int) -> void:
	if multiplayer.is_server() and level.elevators.has(cell):
		(level.elevators[cell] as Elevator).call_to(to)


@rpc("authority", "call_local", "reliable")
func _elevator(cell: Vector2i, from: int, to: int) -> void:
	var el: Elevator = level.elevators.get(cell)
	if el and from >= 0 and from < el.stops.size() and to >= 0 and to < el.stops.size():
		el.depart(from, to)


# ------------------------------------------------------------------ switches and platforms: likewise

func ask_wire(wire: String, on: bool) -> void:
	_ask_wire.rpc_id(1, wire, on)


func send_wire(wire: String, on: bool) -> void:
	_wire.rpc(wire, on)


## A client has thrown a switch.
func ask_switch(cell: Vector3i) -> void:
	_ask_switch.rpc_id(1, cell)


@rpc("any_peer", "reliable")
func _ask_wire(wire: String, on: bool) -> void:
	if multiplayer.is_server() and Wires.of(level.data).has(wire):
		level.wires.turn(wire, on)


@rpc("any_peer", "reliable")
func _ask_switch(cell: Vector3i) -> void:
	var s := level.placed.get(LevelData.key(cell.z, cell.x, cell.y)) as Switch
	if multiplayer.is_server() and s:
		s.use()


@rpc("authority", "call_local", "reliable")
func _wire(wire: String, on: bool) -> void:
	level.wires.set_state(wire, on)


## Somebody's grapple hook goes out to a place, or comes back (INF).
func send_rope(who: ForgePlayer, to: Vector3) -> void:
	if who.has_meta("net_id") and Net.is_online():
		_rope.rpc(int(who.get_meta("net_id")), to)


@rpc("any_peer", "reliable")
func _rope(id: int, to: Vector3) -> void:
	if entries.has(id) and is_instance_valid(entries[id].node) and (entries[id].node as ForgePlayer).puppet:
		(entries[id].node as ForgePlayer).grapple.set_net(to)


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
	if out.size() > 1 or not (level.data.meta.get("clocks", {}) as Dictionary).is_empty():
		_platforms.rpc(out)


@rpc("authority", "reliable")
func _spawn_remote(id: int, char_id: String, nm: String, team: int, bot: bool, peer: int, pos: Vector3, yaw: float) -> void:
	if entries.has(id) and entries[id].node:
		return
	_add_entry(id, char_id, nm, team, bot, peer)
	_spawn_body(id, pos, yaw)


func _send_states() -> void:
	for id in entries:
		var n: ForgePlayer = entries[id].node
		if n == null or not is_instance_valid(n) or n.puppet:
			continue
		_state.rpc(id, n.global_transform, n.pitch, n.velocity, n.net_flags(), n.weapons.right if n.weapons else "", n.weapons.left if n.weapons else "")


@rpc("any_peer", "unreliable_ordered")
func _state(id: int, t: Transform3D, pitch: float, vel: Vector3, flags: int, right: String, left: String) -> void:
	if not entries.has(id):
		return
	var n: ForgePlayer = entries[id].node
	if n == null or not is_instance_valid(n) or not n.puppet:
		return
	n.set_net_state(t, pitch, vel, flags)
	if n.weapons and (n.weapons.right != right or n.weapons.left != left) and right != "":
		n.weapons.right = right
		n.weapons.left = left
		n.weapons._refresh_models()


## A local shot hit a body this machine doesn't own: send it to the owner.
func route_damage(victim: ForgePlayer, info: Dictionary) -> Dictionary:
	var vid: int = victim.get_meta("net_id", 0)
	if not entries.has(vid):
		return {}
	var src: Node = info.get("source", null)
	var aid: int = src.get_meta("net_id", -1) if src and src.has_meta("net_id") else -1
	var owner_peer := int(entries[vid].peer)
	var amount := float(info.get("amount", 0.0))
	if owner_peer == Net.my_id():
		return {}
	_hit.rpc_id(owner_peer, vid, aid, amount, str(info.get("kind", "bullet")), info.get("point", Vector3.ZERO), info.get("dir", Vector3.ZERO), info.get("launch", Vector3.ZERO))
	return {"dealt": amount, "killed": false}


@rpc("any_peer", "reliable")
func _hit(vid: int, aid: int, amount: float, kind: String, point: Vector3, dir: Vector3, launch: Vector3) -> void:
	if not entries.has(vid):
		return
	var n: ForgePlayer = entries[vid].node
	if n == null or n.puppet:
		return
	var src: Node = entries[aid].node if entries.has(aid) else null
	n.take_damage({"amount": amount, "kind": kind, "point": point, "dir": dir, "launch": launch, "source": src})


@rpc("any_peer", "call_local", "reliable")
func _report_death(vid: int, kid: int) -> void:
	if not entries.has(vid):
		return
	var n: ForgePlayer = entries[vid].node
	if n and n.puppet and not n.dead:
		n.die(entries[kid].node if entries.has(kid) else null)
	if multiplayer.is_server():
		_score_death(vid, kid)
		_scores.rpc(_score_table())


func _score_table() -> Dictionary:
	var t := {}
	for id in entries:
		t[id] = [int(entries[id].kills), int(entries[id].deaths)]
	return t


@rpc("authority", "reliable")
func _scores(t: Dictionary) -> void:
	for id in t:
		if entries.has(id):
			entries[id].kills = t[id][0]
			entries[id].deaths = t[id][1]


@rpc("authority", "call_local", "reliable")
func _respawn_remote(id: int, pos: Vector3, yaw: float) -> void:
	if not entries.has(id):
		return
	var n: ForgePlayer = entries[id].node
	if n and is_instance_valid(n):
		n.respawn(pos + Vector3.UP * 0.1, yaw)
		n.set_net_state(n.global_transform, 0.0, Vector3.ZERO, 0)


## Muzzle FX for the other machines (they draw the tracer / a harmless projectile).
func local_shot(p: ForgePlayer, from: Vector3, dir: Vector3, key: String) -> void:
	if not online:
		return
	_fx_shot.rpc(p.get_meta("net_id", 0), from, dir, key)


@rpc("any_peer", "unreliable")
func _fx_shot(id: int, from: Vector3, dir: Vector3, key: String) -> void:
	var w: Dictionary = Registry.weapon(key)
	Sfx.play_at(w.get("sound", "pistol"), from, -2.0, 90.0)
	if w.get("type", "") == "projectile":
		var pr := Projectile.spawn(self, from, dir, w.get("projectile", {}), null, 0.0)
		pr.harmless = true
		return
	var hit := Combat.ray(get_world_3d().direct_space_state, from, from + dir * float(w.get("range", 90.0)), [], Layers.WORLD)
	var end: Vector3 = hit.position if not hit.is_empty() else from + dir * 90.0
	Fx.tracer(self, from, end, Color(w.get("tracer", "#ffd890")))


func on_peer_left(id: int) -> void:
	if entries.has(id):
		var n: ForgePlayer = entries[id].node
		if n and is_instance_valid(n):
			n.queue_free()
		HUD.toast("%s left" % entries[id].name, UiKit.DIM)
		entries.erase(id)
