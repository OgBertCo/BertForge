class_name ArenaMatch
extends PlayScene
## Arena shooter matches (game/scenes/arena.tscn), offline against bots or online over ENet:
## free-for-all, team deathmatch and Capture the Flag (FlagGame), respawns at the safest spawn marker, pickups, score and
## time limits, kill feed, scoreboard (Tab), results and rematch. Modes are rows in MODES; a game
## can add more (objective modes plug in by extending this class and overriding the hooks).
## Who decides what online is in PlayScene: a player's own machine about them, the host about bots, scores and flags.
##
## MODES: name, teams (true: two sides), max_bots, respawn (seconds), flags (true: Capture the Flag),
## score (what "first to" starts at in the menu), most (the highest it goes) and time (seconds), royale (true: the last one
## standing, RoyaleGame), squad (how many are on one side there), bots (how many the menu starts at), listed (true: only
## levels that name it in "modes" can be chosen for it)

const MODES := {
	"ffa": {"name": "Free-for-all", "teams": false},
	"tdm": {"name": "Team deathmatch", "teams": true},
	"duel": {"name": "Duel (1v1)", "teams": false, "max_bots": 1},
	"ctf": {"name": "Capture the Flag", "teams": true, "flags": true, "score": 3, "most": 15, "respawn": 5.0, "time": 600.0},
	"royale": {"name": "Battle royale", "teams": false, "royale": true, "bots": 15, "max_bots": 49, "listed": true},
	"royale_pairs": {"name": "Battle royale in pairs", "teams": false, "royale": true, "squad": 2, "bots": 15, "max_bots": 49, "listed": true},
}
const RESPAWN := 3.0
const BOT_ID := 1000
const BOT_NAMES := ["Rook", "Vesper", "Gauge", "Tally", "Moth", "Ferro", "Quill", "Sable", "Brindle", "Juno", "Kestrel", "Patch", "Cinder", "Ozzy", "Latch", "Wren", "Bishop", "Sprocket",
	"Pepper", "Flint", "Marlow", "Tinsel", "Badger", "Comet", "Hazel", "Nettle", "Pike", "Echo", "Bramble", "Socket", "Domino", "Fennel", "Gadget", "Harrier",
	"Indigo", "Jasper", "Kettle", "Lantern", "Magpie", "Nimbus", "Onyx", "Quartz", "Riddle", "Saffron", "Thistle", "Umber", "Velvet", "Yarrow", "Zephyr", "Clover"]
static var TEAM_COLORS: Array:
	get: return Palette.teams()

static var current: ArenaMatch

var mode := "ffa"
var params := {}
var score_limit := 15
var time_left := 300.0
var over := false
var flags: FlagGame              # Capture the Flag
var royale: RoyaleGame           # the last one standing
var _clock_t := 0.0
var _respawns := {}            # id -> seconds left
var _board: Control
var _table: ScoreTable
var _top: Label


func _ready() -> void:
	current = self
	params = Game.params
	online = bool(params.get("online", false)) and Net.is_online()
	mode = params.get("mode", "ffa")
	score_limit = int(params.get("score_limit", 15))
	time_left = float(params.get("time_limit", 300.0))
	var data := LevelData.from_params(params, Registry.path("arena_level", ""))
	if data == null:
		data = LevelData.blank(16, 16)
	data.meta["drop_weapons"] = data.meta.get("drop_weapons", true)
	level = GridLevel.create(data)
	add_child(level)
	if not PlayScene.guest() and mode != "" and int(params.get("bots", 5)) > 0:
		level.graph_for(BotBrain.WAYS)          # now, and not when the first of them asks: on a big level that takes a while
		if not level.vehicles.is_empty():
			level.drive_map()
	hud = HUD.new()
	add_child(hud)
	hud.set_mode("arena")
	hud.chart(SeenMap.new(level))
	_build_board()
	local_id = Net.my_id() if online else 1
	if MODES.get(mode, {}).get("flags", false):
		flags = FlagGame.new()
		add_child(flags)
		flags.setup(self)
	if RoyaleGame.in_mode(mode):
		royale = RoyaleGame.new()
		add_child(royale)
		royale.setup(self)
	if not online:
		_add_entry(local_id, Game.runner, str(Game.settings.player_name), _team_for(0), false, 1)
		_spawn_body(local_id)
		var bots := int(params.get("bots", 5))
		bots = mini(bots, most_bots(mode, data) if MODES.get(mode, {}).has("max_bots") else bots)
		for i in bots:
			var chars: Array = Registry.character_order
			_add_entry(BOT_ID + i, chars[(i + 1) % chars.size()], BOT_NAMES[i % BOT_NAMES.size()], _team_for(i + 1), true, 1)
			_spawn_body(BOT_ID + i)
	elif multiplayer.is_server():
		_host_setup()
	else:
		ask(&"_client_ready", [])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	HUD.toast(Lang.t("%s  ·  the last ones standing win", MODES.get(mode, {}).get("name", mode)) if royale else Lang.t("%s  ·  first to %d", [MODES.get(mode, {}).get("name", mode), score_limit]), UiKit.ACCENT, 4.0)


func _exit_tree() -> void:
	super()
	if current == self:
		current = null


## How many bots one player can have against them. A level made for so many ("max_players") sets it for the modes that
## have a number of bots of their own; more would only be in each other's way.
static func most_bots(what: String, d: LevelData = null) -> int:
	var row: Dictionary = MODES.get(what, {})
	var most := int(row.get("max_bots", 11))
	var fits := int(d.meta.get("max_players", 0)) if d else 0
	if not row.has("bots"):
		return most
	return mini(most, fits - 1 if fits > 1 else int(row.bots))      # a level that doesn't say is one of the usual size


func is_team_mode() -> bool:
	return bool(MODES.get(mode, {}).get("teams", false))


func _team_for(i: int) -> int:
	return i % 2 if is_team_mode() else 100 + i / maxi(int(MODES.get(mode, {}).get("squad", 1)), 1)


func my_team() -> int:
	return int(entries.get(local_id, {}).get("team", 0)) % 2


func _spawn_body(id: int, pos := Vector3.INF, yaw := 0.0) -> ForgePlayer:
	var e: Dictionary = entries[id]
	var local: bool = (not online and not e.bot) or (online and int(e.peer) == Net.my_id() and not e.bot)
	var owned: bool = local or (e.bot and (not online or multiplayer.is_server()))
	var brain: ActorBrain = null
	if local and Game.flag("autoplay") and not online:      # the test harness: a bot plays
		brain = BotBrain.new()
	elif local:
		brain = LocalBrain.new()
	elif owned:
		var bb := BotBrain.new()
		bb.difficulty = int(params.get("difficulty", 1))
		brain = bb
	var p := ForgePlayer.new()
	p.setup(e.char, brain, local)
	if brain is BotBrain:
		p.damage_scale = float((brain as BotBrain).skill().get("damage", 1.0))
	p.reflex_enabled = false
	_enter(id, p)
	if royale:
		royale.outfit(p)
	if pos == Vector3.INF:
		var sp := pick_spawn(p.team)
		pos = sp.pos
		yaw = sp.yaw
	p.position = pos + Vector3.UP * 0.1
	p.rotation.y = yaw
	add_child(p)
	p.died.connect(_on_died)
	if local:
		hud.bind(p)
	if not local and p.body_model and is_team_mode():
		p.body_model.call_deferred("set_tint", TEAM_COLORS[int(e.team) % 2].lerp(Color.WHITE, 0.55))
	if not local:
		_name_tag(p, TEAM_COLORS[int(e.team) % 2] if is_team_mode() else Color(1, 0.9, 0.8), "▲●"[int(e.team) % 2] + "  " if is_team_mode() else "")      # Emblem.TEAMS
	if royale:
		royale.enter(id, p)
	return p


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
	if royale:
		royale.spill(who)
	var vid: int = who.get_meta("net_id", 0)
	var kid: int = killer.get_meta("net_id", -1) if killer and is_instance_valid(killer) and killer.has_meta("net_id") else -1
	if online:
		if not who.puppet:
			_report_death(vid, kid)
			if not Net.is_host():
				tell_all(&"_report_death", [vid, kid])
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
	elif royale:
		var who := body_of(vid)
		if who and royale.ring.outside(who.global_position):
			HUD.toast(Lang.t("%s was too late for the ring", vname), UiKit.DIM, 3.0)
		else:
			HUD.toast(Lang.t("%s blew it", vname), UiKit.DIM, 3.0)
	else:
		entries[vid].kills = int(entries[vid].kills) - 1
		HUD.toast(Lang.t("%s blew it", vname), UiKit.DIM, 3.0)
	if royale:
		royale.fallen(vid)
	else:
		_respawns[vid] = float(MODES.get(mode, {}).get("respawn", RESPAWN))
	_check_win()


func _check_win() -> void:
	if over:
		return
	if royale:
		royale.check()
		return
	if is_team_mode():
		var ts := team_scores()
		for t in ts:
			if ts[t] >= score_limit:
				_end(Lang.later("Blue team wins") if int(t) % 2 else Lang.later("Red team wins"))
				return
	else:
		for id in entries:
			if int(entries[id].kills) >= score_limit:
				_end(Lang.later("%s wins", entries[id].name))
				return


## Somebody has brought a flag home.
func flag_captured() -> void:
	_check_win()


func team_scores() -> Dictionary:
	if flags:
		return {0: flags.caps[0], 1: flags.caps[1]}
	var ts := {0: 0, 1: 0}
	for id in entries:
		ts[int(entries[id].team) % 2] = int(ts.get(int(entries[id].team) % 2, 0)) + int(entries[id].kills)
	return ts


func _end(text: String) -> void:
	if over:
		return
	over = true
	if online and Net.is_host():
		tell(&"_scores", [_score_table()])
		tell(&"_end_remote", [text])
	for id in entries:
		var n: ForgePlayer = entries[id].node
		if n and is_instance_valid(n) and n.brain:
			n.brain.set("enabled", false)
	var buttons := []
	if not online or Net.is_host():
		buttons.append([Lang.later("Rematch"), func() -> void:
			if online:
				Net.start_match(params)
			else:
				Game.goto(scene_file_path, params)])
	if online and Net.is_host():
		buttons.append(["Back to the lobby", Net.to_lobby])
	buttons.append([Lang.later("Main menu"), func() -> void:
		Net.leave()
		Game.goto_menu()])
	if royale:
		royale.winners()
	var final := ScoreTable.new()
	final.tell(_board_rows(), _my_row())
	hud.end_screen("You win!" if royale and royale.won() else text, "", royale == null or royale.won(), buttons, final)


@rpc("authority", "reliable")
func _end_remote(text: String) -> void:
	_end(text)


func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	if not over and not royale:
		time_left -= real
		if time_left <= 0.0 and Net.is_host():
			_time_up()
	hud.timer_value = maxf(time_left, 0.0) if not royale else -1.0
	if is_instance_valid(hud.player) and hud.map:
		hud.map.tick(hud.player, real, entries.values().map(func(e: Dictionary) -> Variant: return e.node).filter(func(n: Variant) -> bool:
			return is_instance_valid(n) and n != hud.player and n.is_alive() and not n.away and Combat.hostile(hud.player, n)))
	for id in _respawns.keys():
		_respawns[id] = float(_respawns[id]) - real
		if _respawns[id] <= 0.0:
			_respawns.erase(id)
			_respawn(id)
	_update_top()
	if hud.player and hud.player.dead and _respawns.has(local_id):
		hud.wait_text = Lang.t("Back in %d", ceili(float(_respawns[local_id])))
	else:
		hud.wait_text = royale.hint() if royale else ""
	_board.visible = Input.is_action_pressed("scoreboard") and not over
	if _board.visible:
		_table.tell(_board_rows(), _my_row())
	if online:
		_net_tick(real)
		_clock_t -= real
		if _clock_t <= 0.0 and Net.is_host():
			_clock_t = 2.0
			tell(&"_clock", [royale.t if royale else time_left])


@rpc("authority", "unreliable")
func _clock(left: float) -> void:
	if royale:
		royale.t = left
	else:
		time_left = left


func _time_up() -> void:
	if is_team_mode():
		var ts := team_scores()
		_end(Lang.later("Time! A draw") if ts[0] == ts[1] else Lang.later("Time! Red team wins") if ts[0] > ts[1] else Lang.later("Time! Blue team wins"))
		return
	var best := ""
	var bk := -999
	for id in entries:
		if int(entries[id].kills) > bk:
			bk = int(entries[id].kills)
			best = entries[id].name
	_end(Lang.later("Time! %s leads", best))


func _respawn(id: int) -> void:
	if not entries.has(id):
		return
	var n: ForgePlayer = entries[id].node
	var sp := pick_spawn(int(entries[id].team))
	if online:
		if Net.is_host():
			tell(&"_respawn_remote", [id, sp.pos, sp.yaw])
			_respawn_remote(id, sp.pos, sp.yaw)
		return
	if n and is_instance_valid(n):
		n.respawn(sp.pos + Vector3.UP * 0.1, sp.yaw)
		Fx.burst(n, sp.pos + Vector3.UP, Vector3.UP, Color(0.5, 0.9, 1.0), 16, 3.0, 0.06, 3.0, 0.0, 0.5)


func _update_top() -> void:
	if royale:
		_top.text = royale.words()
	elif is_team_mode():
		var ts := team_scores()
		_top.text = Lang.t("RED %d   ·   %d BLUE      (to %d)", [ts[0], ts[1], score_limit])
		if flags:
			_top.text += "\n" + flags.words()
	else:
		var me: Dictionary = entries.get(local_id, {})
		var lead := 0
		for id in entries:
			lead = maxi(lead, int(entries[id].kills))
		_top.text = Lang.t("You %d   ·   Lead %d      (to %d)", [int(me.get("kills", 0)), lead, score_limit])


func _build_board() -> void:
	_top = UiKit.label("", 22, UiKit.TEXT)
	_top.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_top.position = Vector2(-300, 14)
	_top.size = Vector2(600, 30)
	_top.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_top.add_theme_color_override("font_outline_color", Color.BLACK)
	_top.add_theme_constant_override("outline_size", 6)
	hud.extra.add_child(_top)
	_board = CenterContainer.new()
	_board.set_anchors_preset(Control.PRESET_FULL_RECT)
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.extra.add_child(_board)
	var p := UiKit.panel(Vector2(560, 0))
	_board.add_child(p)
	_table = ScoreTable.new()
	p.add_child(_table)
	_board.visible = false


## Everybody, the best first.
func _ranking() -> Array:
	if royale:
		return royale.ranking()
	var ids := entries.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return int(entries[a].kills) > int(entries[b].kills))
	return ids


## Which row of _board_rows() is the player's own.
func _my_row() -> int:
	return _ranking().find(local_id) + 1


## What a ScoreTable shows: the heading, and a row for everybody.
func _board_rows() -> Array:
	if royale:
		return royale.board()
	var lines := [[Lang.t("Name"), Lang.t("Operator"), Lang.t("Kills"), Lang.t("Deaths")] + ([Lang.t("Flags")] if flags else [])]
	for id: int in _ranking():
		var e: Dictionary = entries[id]
		var tag := ""
		if is_team_mode():
			tag = "[%s] " % (Lang.t("Blue") if int(e.team) % 2 else Lang.t("Red")).left(1)
		lines.append([tag + str(e.name) + (" (%s)" % Lang.t("bot") if e.bot else ""), Lang.t(Registry.character(e.char).get("name", "")).split(" ")[0], int(e.kills), int(e.deaths)] + ([int(e.get("caps", 0))] if flags else []))
	return lines


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5 and bool(params.get("from_editor", false)):
		LevelEditor.back_from_playtest(params)
		return
	if ModalPanel.any_open():
		return
	if e.is_action_pressed("map") and not over:
		_open_map()
	elif e.is_action_pressed("pause"):
		var extra := [[Lang.later("Map"), _open_map], [Lang.later("Leave match"), func() -> void:
			Net.leave()
			Game.goto_menu()]]
		if royale and not online:
			extra.push_front([Lang.later("Start again"), func() -> void: Game.goto(scene_file_path, params)])
		if bool(params.get("from_editor", false)):
			extra.push_front([Lang.later("Back to editor"), func() -> void: LevelEditor.back_from_playtest(params)])
		PauseMenu.open_menu(extra)


func _open_map() -> void:
	var who := hud.watching if is_instance_valid(hud.watching) else body_of(local_id)
	if who:
		MapPanel.open(hud.map, null, who)


# ------------------------------------------------------------------ online

func _host_setup() -> void:
	var i := 0
	for pid in Net.roster:
		var r: Dictionary = Net.roster[pid]
		_add_entry(int(pid), r.get("char", Registry.character_order[0]), r.get("name", "Player"), _team_for(int(r.get("team", i)) if is_team_mode() else i), false, int(pid))
		i += 1
	var bots := int(params.get("bots", 0))
	if MODES.get(mode, {}).has("max_bots"):
		bots = maxi(mini(bots, most_bots(mode, level.data) + 1 - i), 0)
	for b in bots:
		var chars: Array = Registry.character_order
		var red := entries.values().filter(func(e: Dictionary) -> bool: return int(e.team) % 2 == 0).size()        # they even out the sides
		_add_entry(BOT_ID + b, chars[(b + 1) % chars.size()], BOT_NAMES[b % BOT_NAMES.size()], _team_for((0 if red * 2 <= entries.size() - 1 else 1) if is_team_mode() else i + b), true, 1)
	for id in entries:
		var sp := pick_spawn(int(entries[id].team))
		entries[id]["spawn"] = sp
		_spawn_body(id, sp.pos, sp.yaw)


@rpc("any_peer", "reliable")
func _client_ready() -> void:
	if not Net.is_host():
		return
	var to := _from()
	if royale:
		_royale_is.rpc_id(to, royale.state())
	for id in entries:
		var e: Dictionary = entries[id]
		var n: ForgePlayer = e.node
		var pos: Vector3 = n.global_position if n else Vector3.ZERO
		_spawn_remote.rpc_id(to, id, e.char, e.name, int(e.team), bool(e.bot), int(e.peer), pos, n.yaw if n else 0.0)
	_welcome(to)
	if flags:
		flags.tell_state(to)
	if royale:
		_royale_out.rpc_id(to, royale.state().out)


@rpc("authority", "reliable")
func _flag(t: int, what: String, by: int, at: Vector3, caps: Array) -> void:
	if flags:
		flags.caps = caps
		flags.hear(t, what, by, at)


@rpc("authority", "reliable")
func _flag_is(t: int, how: String, by: int, at: Vector3, left: float, caps: Array) -> void:
	if flags:
		flags.caps = caps
		flags.flags[t].merge({"how": how, "by": by, "at": at, "left": left}, true)


## A guest has come into a battle royale: how it stands, and then who is out of it.
@rpc("authority", "reliable")
func _royale_is(d: Dictionary) -> void:
	if royale:
		royale.load_state(d)


@rpc("authority", "reliable")
func _royale_out(d: Dictionary) -> void:
	if royale:
		royale.load_out(d)


## What a guest's player had with them when they fell.
@rpc("any_peer", "reliable")
func _spill(rows: Array) -> void:
	if royale and Net.is_host() and body_at(_from()):
		royale.spilled(rows)


@rpc("authority", "reliable")
func _lay(rows: Array) -> void:
	if royale:
		royale.lay(rows)


@rpc("authority", "reliable")
func _spawn_remote(id: int, char_id: String, nm: String, team: int, bot: bool, peer: int, pos: Vector3, yaw: float) -> void:
	if entries.has(id) and entries[id].node:
		return
	_add_entry(id, char_id, nm, team, bot, peer)
	_spawn_body(id, pos, yaw)


@rpc("any_peer", "reliable")
func _report_death(vid: int, kid: int) -> void:
	if not entries.has(vid):
		return
	var n := body_of(vid)
	if n and n.puppet and (not n.dead or n.down):
		n.down = n.downs                  # whatever we had seen of it: that was the end
		n.die(body_of(kid))
	if kid == local_id and kid != vid and body_of(kid):
		body_of(kid).report_hit(n, {"killed": true, "dealt": 1.0})
	if Net.is_host():
		if n and not n.puppet:
			tell(&"_report_death", [vid, kid])
		_score_death(vid, kid)
		tell(&"_scores", [_score_table()])
	elif royale:
		royale.fallen(vid)
	else:
		_respawns[vid] = float(MODES.get(mode, {}).get("respawn", RESPAWN))


func _score_table() -> Dictionary:
	var t := {}
	for id in entries:
		t[id] = [int(entries[id].kills), int(entries[id].deaths), int(entries[id].get("caps", 0))]
	return t


@rpc("authority", "reliable")
func _scores(t: Dictionary) -> void:
	for id in t:
		if entries.has(id):
			entries[id].kills = t[id][0]
			entries[id].deaths = t[id][1]
			entries[id]["caps"] = t[id][2]


@rpc("authority", "reliable")
func _respawn_remote(id: int, pos: Vector3, yaw: float) -> void:
	var n := body_of(id)
	_respawns.erase(id)
	if n:
		n.respawn(pos + Vector3.UP * 0.1, yaw)
		n.set_net_state(n.global_transform, 0.0, Vector3.ZERO, 0)
