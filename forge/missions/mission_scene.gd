class_name MissionScene
extends PlayScene
## The first-person mission scene (game/scenes/mission.tscn): builds the level from its file,
## spawns the chosen character at the Player Start, enemies at their markers, the HUD and the
## mission director, and handles the end of the mission (rewards, retry, back to hub / editor).
## Params (Game.params or --args): level, runner, job, story, return_scene, from_editor, buffs,
## companions ([ids]: §7.11), mission and campaign (ids: §7.9), checkpoint (a snapshot to pick up from: §7.8),
## online (with others, §16.4: every machine builds the level and its own player, the host everything else).

const SAY_EVERY := 0.25             # seconds between two looks at how the mission stands, for the guests

static var _kept := {}              # with others: what we had on us at the last checkpoint. It's the host who goes back to it
static var current: MissionScene

var player: ForgePlayer
var director: MissionDirector
var party: Party
var hints: Hints
var way: Wayfinder
var data: LevelData
var waves := {}                 # the rules if this is a game in waves (WaveGame), {} if not
var boons: WaveBoons             # its power-ups; null if it isn't one
var _round := ""                 # what's different about the wave, as far as this machine has seen to it
var _sky := ""                   # the weather there was before that
var _planks := {}                # player -> planks they've been paid for in this wave
var begun := false               # with others: everybody is there, or we've stopped waiting
var _wait := 0.0
var _said := {}
var _say_t := 0.0
var _out := {}                  # id -> seconds since they're out of it: they'll be back (Coop)
var _paid := {}                  # who has been paid for in this tick: the pellets of one shot count once
var _best := 0                   # the wave this machine has come furthest to, before this game
var _eyes: Camera3D              # looks over a friend's shoulder while we're out
var level_path := ""
var from_editor := false
var checkpoint := {}            # the last snapshot, {} before the first
var earned := 0                 # experience so far; it only counts once the mission is won (Progress)


func _ready() -> void:
	current = self
	online = Game.params.get("online", false) == true and Net.is_online()
	local_id = Net.my_id() if online else 1
	level_path = Game.params.get("level", Game.args.get("level", Registry.path("default_mission", "")))
	if level_path != "" and not level_path.begins_with("res://") and not level_path.begins_with("user://"):
		level_path = "res://game/levels/%s.txt" % level_path
	from_editor = bool(Game.params.get("from_editor", false))
	Progress.in_story = Game.params.get("story", false) == true
	if Game.params.has("procgen") or Game.args.has("procgen"):
		var pg: Dictionary = Game.params.get("procgen", {"template": str(Game.args.get("procgen", "random")), "seed": int(Game.args.get("seed", randi() % 100000)), "size": str(Game.args.get("size", "medium")), "storeys": int(Game.args.get("storeys", 1))})
		Game.params["procgen"] = pg
		data = ProcGen.generate(pg.get("template", "random"), int(pg.get("seed", 0)), pg.get("size", "medium"), pg)
		level_path = ""
	elif Game.params.has("level_data") or Game.params.has("level_text"):
		data = LevelData.from_params(Game.params)
	elif level_path != "":
		data = LevelData.load_file(level_path)
	if data == null:
		data = LevelData.blank(12, 12)
		data.set_ch(3, 3, 0, "S")
	checkpoint = Game.params.get("checkpoint", {})
	if not Checkpoint.fits(checkpoint, data):
		checkpoint = {}
	if not WaveGame.row_in(data).is_empty():
		waves = WaveGame.rules_of(WaveGame.row_in(data))
	BuySpot.open = not waves.is_empty()
	level = GridLevel.create(data)
	add_child(level)
	if not checkpoint.is_empty() and not guest():      # a guest hears of it from the host
		Checkpoint.restore_level(level, checkpoint)
	hud = HUD.new()
	hud.set_mode("mission")
	add_child(hud)
	if online:
		foes = FoeSync.new()
		add_child(foes)
		foes.setup(self)
	if guest():                       # the rest once the host has said where we stand
		hud.wait_text = "Waiting for the host"
		ask(&"_client_ready", [])
		return
	_add_entry(local_id, _runner(), str(Game.settings.player_name), 0, false, local_id)
	_send_home()
	_spawn_player()
	_aboard(player)
	_spawn_party()
	_spawn_enemies()
	_set_up()


## Everything that needs a player: the mission itself, the way, the tutorial.
func _set_up() -> void:
	director = MissionDirector.new()
	director.mirror = guest()
	add_child(director)
	director.setup(level, player)
	way = Wayfinder.new()
	add_child(way)
	way.setup(director, SeenMap.new(level))
	way.load_state(checkpoint.get("way", {}))
	hud.chart(way.seen, way)
	hints = Hints.new()
	add_child(hints)
	hints.setup(level, player, hud, checkpoint.get("hints", []))
	if Game.flag("autoplay"):
		hints.set_physics_process(false)
	director.mission_complete.connect(_on_complete)
	director.mission_failed.connect(_on_failed)
	director.checkpoint_reached.connect(_save_checkpoint)
	director.wave_cleared.connect(_on_wave_cleared)
	director.goal_reached.connect(_on_goal)
	if online:
		player.downs = true
	if not waves.is_empty():
		boons = WaveBoons.new()
		boons.scene = self
		add_child(boons)
		for o: ObjectiveBase in director.objectives:
			if o is WaveGame:
				(o as WaveGame).boons = boons
		var tally := WaveView.new()
		tally.scene = self
		tally.set_anchors_preset(Control.PRESET_FULL_RECT)
		hud.extra.add_child(tally)
		_best = Campaign.wave_best(_wave_key())
		_breathes(player)
		player.struck.connect(_pay)
		player.helped_up.connect(func(_who: ForgePlayer) -> void: player.earn(int(waves.help)))
		if player.score == 0:
			player.score = int(waves.start)
	if online:
		player.brain.set("enabled", begun)
		hud.wait_text = "" if begun else Lang.t("Waiting for the others")
		_wait = Coop.num("wait")
	else:
		_begin()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	if not checkpoint.is_empty():
		return                        # they've seen the opening
	if data.meta.has("name"):
		HUD.toast(str(data.meta.name), UiKit.ACCENT, 4.0)
	Story.emit_event.call_deferred("entered", {"scene": data.meta.get("id", level_path.get_file().get_basename())})


func _begin() -> void:
	begun = true
	hud.wait_text = ""
	if online:
		player.brain.set("enabled", true)
	if guest():
		return
	if checkpoint.is_empty():
		director.call_deferred("begin")
	else:
		director.resume.call_deferred(checkpoint.mission)


func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	if not from_editor:
		SaveSlots.tick(real)
	if online:
		_net_tick(real)
	if director == null:
		return
	if online and not begun and not guest():
		_wait -= real
		if _wait <= 0.0 or Net.roster.keys().all(func(id: int) -> bool: return entries.has(id)):
			tell(&"_go", [])
			_begin()
	if director.round_id != _round:
		_follow_round()
	if boons and Engine.get_process_frames() % 15 == 0:
		_marks()
	if player.downs or online:
		_mind_each_other(real)
	if hosting():
		_say_t -= real
		if _say_t <= 0.0:
			_say_t = SAY_EVERY
			var now := director.told()
			if now != _said:
				_said = now
				tell(&"_mission", [now])


func _physics_process(_delta: float) -> void:
	_paid.clear()


func _exit_tree() -> void:
	super()
	if current == self:
		current = null
	BuySpot.open = false
	SaveSlots.touch()


func _on_settings() -> void:
	_set_reflex()
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		e.fit_difficulty()


func _set_reflex() -> void:
	if player.dead:
		return
	var on: bool = Game.settings.reflex and data.meta.get("reflex", true) == true and not Net.is_online() and player.can_reflex
	if player.reflex_enabled and not on:
		player.stop_reflex()
	player.reflex_enabled = on


func _start() -> Dictionary:
	var starts := level.spawn_points("S")
	return Game.start_at(starts[0] if not starts.is_empty() else {"pos": Vector3(4.5, 0, 4.5), "rot": 0, "opts": {}})


## Who is played: in this order, by the menu, the command line, the start cell, the level.
func _runner() -> String:
	if online:
		var mine_: Dictionary = Net.roster.get(local_id, {})
		return str(mine_.get("char", Game.runner))
	var runner: String = Game.params.get("runner", "")
	if runner == "":
		runner = str(Game.args.get("runner", ""))
	if runner == "":
		runner = (_start().opts as Dictionary).get("runner", data.meta.get("runner", Game.runner))
	if checkpoint.has("player"):
		runner = checkpoint.player.who
	return runner if Registry.characters.has(runner) else str(Registry.character_order[0])


## `at`, `face`: where, if that isn't the start (a guest, by the host's side).
func _spawn_player(at := Vector3.INF, face := 0.0) -> void:
	var back: Dictionary = checkpoint.get("player", {})
	if guest():
		back = _kept.get("player", {}) if not checkpoint.is_empty() and int(_kept.get("level", 0)) == int(checkpoint.level) else {}
	var start := _start()
	var runner: String = entries[local_id].char
	player = ForgePlayer.new()
	var brain: ActorBrain = LocalBrain.new()
	if Game.flag("autoplay"):
		var bb := BotBrain.new()
		bb.difficulty = 2
		if not waves.is_empty():
			bb.waves = WaveBot.new()
		brain = bb
	player.setup(runner, brain, true)
	Progress.equip(player.profile, runner)
	_set_reflex()
	Game.settings_changed.connect(_on_settings)
	player.position = start.pos + Vector3.UP * 0.1
	player.rotation.y = -int(start.rot) * PI / 2.0
	if online:
		_enter(local_id, player)
		_set_reflex()
	else:
		entries[local_id].node = player
	add_child(player)
	if at != Vector3.INF:
		player.global_position = at + Vector3.UP * 0.1
		player.set_facing(face)
	elif not back.is_empty():
		player.global_position = (back.pos as Vector3) + Vector3.UP * 0.1
		player.set_facing(float(back.yaw))
		for n: ForgeNPC in get_tree().get_nodes_in_group("escort"):
			if n.following:
				n.leader = player
	hud.bind(player)
	var buffs: Dictionary = Game.params.get("buffs", {})
	if buffs.has("gauge_mult"):
		player.gauge_max *= float(buffs.gauge_mult)
		player.gauge = player.gauge_max
	if bool(Game.params.get("story", false)) and not online:
		var st := Game.state_for(runner)
		if st.has("hp"):
			player.hp = clampf(float(st.hp), 25.0, player.max_hp)
	Checkpoint.restore_player(player, back if not back.is_empty() else Campaign.kit_for(Game.params), back.is_empty())
	player.weapons.give_gifts(player.profile)
	earned = int(checkpoint.get("earned", 0))
	if Progress.on():
		Story.event_fired.connect(_on_story)
		_earn(0)


func _on_story(ev: String, d: Dictionary) -> void:
	if ev == "enemy_killed":
		_earn(Progress.bounty(d.kind))
	elif ev == "objective_done":
		_earn(int(Progress.worth("optional" if d.get("optional", false) == true else "objective")))


func _earn(n: int) -> void:
	earned += n
	hud.experience(Progress.level(player.char_id), earned)


func _spawn_party() -> void:
	party = Party.new()
	add_child(party)
	party.setup(level, player)
	if checkpoint.is_empty():
		for id: String in Party.ids_for(Game.params, data.meta, player.char_id):
			party.join(id, Vector3.INF, 0.0, true)
	else:
		party.load_state(checkpoint.get("party", []))
	party.joined.connect(_on_joined)
	for c in party.members:
		_on_joined(c)
	# whoever is with you already isn't also standing there waiting to be asked, and nobody meets themselves
	for n: ForgeNPC in get_tree().get_nodes_in_group("npc"):
		if n.companion != "" and (party.find(n.companion) != null or Party.character_of(n.companion) == player.char_id):
			n.queue_free()


func _spawn_enemies() -> void:
	for c in level.markers:
		var lc: Dictionary = Registry.level_char(c)
		if lc.get("kind", "") != "enemy":
			continue
		for m: Dictionary in level.markers[c]:
			if not checkpoint.is_empty() and not (checkpoint.alive as Array).has(LevelData.key(m.cell.z, m.cell.x, m.cell.y)):
				continue
			var e := Enemy.create(lc.id, m.opts)
			e.placed = m.cell
			e.area = str(LevelAreas.of(data, m.cell).get("id", ""))
			e.position = m.pos + Vector3.UP * 0.05
			e.rotation.y = -int(m.rot) * PI / 2.0
			level.entities.add_child(e)
	_spawn_guards()
	for o: Dictionary in checkpoint.get("others", []):
		var e := Enemy.create(o.kind, o.opts)
		e.wave = true
		e.area = o.area
		e.position = o.pos + Vector3.UP * 0.05
		level.entities.add_child(e)
		e.alert_to(player.global_position)


## What guards something out in space: it stands in no cell, so the sidecar says where (§10.19).
func _spawn_guards() -> void:
	if level.space == null:
		return
	var list: Array = level.space.meta.get("foes", [])
	for i in list.size():
		var f: Dictionary = list[i]
		if int(f.get("crew", 1)) > _crew() or not checkpoint.is_empty() and not (checkpoint.alive as Array).has("space:%d" % i):
			continue
		var o := f.duplicate()
		for k: String in ["kind", "at", "crew"]:
			o.erase(k)
		o["guard"] = i
		var e := Enemy.create(str(f.kind), o)
		e.position = Space.vec(f.at)
		if not f.has("up"):
			e.rotation.y = deg_to_rad(float(f.get("yaw", 0.0)))
		level.entities.add_child(e)


func _crew() -> int:
	return maxi(Net.roster.size(), 1) if online else 1


## Host: what's only there for more people than there are goes away, and whoever begins in an Exoframe gets into it.
func _send_home() -> void:
	for k: String in level.placed.keys():
		var n: Variant = level.placed[k]
		if is_instance_valid(n) and int((n as Node).get_meta("crew", 1)) > _crew():
			level.vehicles.erase(n)                # gone at once for whoever gets in next
			(n as Node).queue_free()


func _aboard(p: ForgePlayer) -> void:
	if guest() or level.space == null or level.space.meta.get("aboard", false) != true:
		return
	for v in level.vehicles:
		var f := v as Exoframe
		if f == null or f.wrecked or f.rider(0) != null or int(f.get_meta("crew", 1)) > _crew():
			continue
		if checkpoint.is_empty() or f.global_position.distance_to(p.global_position) < 4.0:
			f.put_in(0, p)
			return


# ------------------------------------------------------------------ checkpoints (§7.8)

func _save_checkpoint(label: String, area: String) -> void:
	if data.meta.get("checkpoints", true) != true or director.finished or not (player.is_alive() or online):
		return
	if area != "" and checkpoint.get("area", "") == area:
		return                        # back at the one we came from
	var el := level.riding(player)
	if el:                            # between two floors: once they're out of the way of the doors
		el.arrived.connect(func(_stop: int) -> void: _save_checkpoint(label, area), CONNECT_ONE_SHOT)
		return
	checkpoint = Checkpoint.take(self, label, area)
	checkpoint["area"] = area
	if online:
		tell(&"_checkpoint", [int(checkpoint.level)])
		_everybody_back()
	else:
		Campaign.keep_checkpoint(Game.params, checkpoint)
	HUD.toast("Checkpoint", UiKit.OK, 2.0)


# ------------------------------------------------------------------ minding each other (§7.14, §16.4)

func _mind_each_other(real: float) -> void:
	var signs := []
	for id: int in entries:
		var p := body_of(id)
		if p == null:
			continue
		if not p.dead:
			_out.erase(id)
			continue
		if p.down:
			if p != player:
				signs.append({"pos": p.global_position + Vector3.UP * 0.9, "color": UiKit.WARN, "shape": "help", "text": p.display_name})
		elif not entries[id].bot:
			_out[id] = float(_out.get(id, 0.0)) + real
	hud.marks = signs
	_look_on()
	if director.finished:
		return
	hud.wait_text = "" if begun else hud.wait_text
	if player.down:
		hud.wait_text = Lang.t("Hold on: %d", ceili(player.down_t))
	elif player.dead:
		hud.wait_text = Lang.t("You're back when this wave is over") if not waves.is_empty() else (Lang.t("Back in %d", ceili(maxf(Coop.num("back") - float(_out.get(local_id, 0.0)), 0.0))) if Coop.num("back") > 0.0 else "")
	if guest():
		return
	if director.crowd().is_empty() and not (_all().any(func(p: ForgePlayer) -> bool: return p.down) and party.members.any(func(c: Companion) -> bool: return not c.dead)):
		director.everybody_is_dead()
		return
	if waves.is_empty() and Coop.num("back") > 0.0:
		for id: int in _out.keys():
			if float(_out[id]) >= Coop.num("back"):
				_bring_back(id)


func _all() -> Array[ForgePlayer]:
	var just_me: Array[ForgePlayer] = [player]
	return people() if online else just_me


## Host: somebody is out of it, and now they aren't any more. They come in beside whoever still stands.
func _bring_back(id: int) -> void:
	var p := body_of(id)
	_out.erase(id)
	if p == null or not p.dead:
		return
	var up := director.crowd()
	var at := p.global_position
	var face := p.yaw
	if not p.down and not up.is_empty():
		at = CompanionBrain.beside(level, up[0])
		face = up[0].yaw
	if p.puppet:
		_come_back.rpc_id(int(entries[id].peer), at, face)
	else:
		p.come_back(at, face)


func _everybody_back() -> void:
	for id: int in entries.keys():
		if not entries[id].bot:
			_bring_back(id)


@rpc("authority", "reliable")
func _come_back(at: Vector3, face: float) -> void:
	if player:
		player.come_back(at, face)


## Out of it for now: a look over somebody's shoulder.
func _look_on() -> void:
	var whom: ForgePlayer = null
	if player.dead and not player.down and not director.finished:
		for f: ForgePlayer in HUD.Friends.list():
			if not f.dead:
				whom = f
				break
	if whom == null:
		if _eyes:
			_eyes.queue_free()
			_eyes = null
			player._apply_view()
		return
	if _eyes == null:
		_eyes = Camera3D.new()
		add_child(_eyes)
		_eyes.make_current()
	var from := whom.global_position + Vector3.UP * 1.7
	var to := from + Vector3(0, 0.5, 2.8).rotated(Vector3.UP, whom.yaw)
	var hit := Combat.ray(get_world_3d().direct_space_state, from, to, [whom], Layers.WORLD)
	_eyes.global_position = to if hit.is_empty() else from.lerp(hit.position, 0.85)
	_eyes.look_at(from + Vector3(0, 0, -6.0).rotated(Vector3.UP, whom.yaw))


# ------------------------------------------------------------------ waves (§7.14)

func _wave_key() -> String:
	var m := str(Game.params.get("mission", ""))
	return m if m != "" else level_path.get_file().get_basename()


func _wave_now() -> int:
	for o: ObjectiveBase in director.objectives:
		if o is WaveGame:
			return (o as WaveGame).wave
	return int(_said.get("wave", 1))


## Points for what our own player has done to somebody.
func _pay(target: Node, r: Dictionary) -> void:
	if not target is Enemy:
		return
	var killed: bool = r.get("killed", false) == true
	var id := target.get_instance_id()
	if not killed and _paid.has(id):
		return
	_paid[id] = true
	_earned(WaveGame.pay_hit(waves, r.get("headshot", false) == true, killed, killed and player.weapons.is_melee()))


## Points for our own player, as many as they're worth just now.
@rpc("authority", "reliable")
func _earned(n: int) -> void:
	if player and is_instance_valid(player):
		player.earn(roundi(n * (boons.factor("points") if boons else 1.0) * float(WaveRounds.row(director.round_id).get("pay", 1.0))))


## Host: points for somebody, whichever machine they're at.
func pay(p: ForgePlayer, n: int) -> void:
	if waves.is_empty() or n <= 0 or p == null or p is Companion:
		return
	if p.puppet:
		_earned.rpc_id(int(entries[id_of(p)].peer), n)
	else:
		_earned(n)


## Host: `p` has put a plank back (Boards).
func plank_up(p: ForgePlayer) -> void:
	if waves.is_empty() or int(_planks.get(p, 0)) >= int(waves.planks):
		return
	_planks[p] = int(_planks.get(p, 0)) + 1
	pay(p, int(waves.plank))


## Between two waves?
func in_pause() -> bool:
	for o: ObjectiveBase in director.objectives:
		if o is WaveGame:
			return (o as WaveGame).pause > 0.0
	return director.round_id == "" and hud.timer_value > 0.0


## A wave that's different has begun, or is over: what goes with it, here.
func _follow_round() -> void:
	_round = director.round_id
	var r := WaveRounds.row(_round)
	level.blackout(r.get("dark", false) == true)
	if guest() or not level.weather.on:
		return
	if str(r.get("weather", "")) != "":
		_sky = level.weather.kind if _sky == "" else _sky
		level.weather.change(str(r.weather), 4.0)
	elif _sky != "":
		level.weather.change(_sky, 8.0)
		_sky = ""


## In a game of waves the disc of a zone or of the way out is only there while there's something to do in it.
func _marks() -> void:
	for z: TriggerZone in get_tree().get_nodes_in_group("zone") + get_tree().get_nodes_in_group("exit"):
		if z.mark:
			z.mark.visible = director.objectives.any(func(o: ObjectiveBase) -> bool:
				return o.active and (o.def.get("type", "") == "reach" if z.is_exit else str(o.def.get("zone", "")) == z.trigger_id))


## Host: something there was to do is done.
func _on_goal(o: ObjectiveBase) -> void:
	var n := int(o.def.get("pay", 0))
	if n > 0:
		tell(&"_goal_paid", [n])
		_goal_paid(n)
	if o.def.has("boon") and boons:
		boons.give(str(o.def.boon))


@rpc("authority", "reliable")
func _goal_paid(n: int) -> void:
	if player and is_instance_valid(player):
		player.earn(n)
		HUD.toast(Lang.n("+%d point", "+%d points", n), UiKit.GOLD)


@rpc("authority", "reliable")
func _boon_lies(key: int, id: String, at: Vector3) -> void:
	if boons:
		boons.lie(key, id, at)


@rpc("authority", "reliable")
func _boon_gone(key: int) -> void:
	if boons:
		boons.gone(key)


@rpc("authority", "reliable")
func _boon_works(id: String, by: String) -> void:
	if boons:
		boons.works(id, by)


## Somebody has come in later: what's running, and what's lying about.
@rpc("authority", "reliable")
func _boons_now(on: Dictionary, lying: Array) -> void:
	if boons:
		boons.on = on
		for b: Array in lying:
			boons.lie(b[0], b[1], b[2])


func _on_wave_cleared(n: int) -> void:
	_planks.clear()
	_everybody_back()
	tell(&"_wave_over", [n])
	_wave_over(n)


@rpc("authority", "reliable")
func _wave_over(n: int) -> void:
	if player and player.is_alive():
		_earned(int(waves.get("cleared", 0)))
	if not from_editor:
		Campaign.note_wave(_wave_key(), n)


## A game without an end is over: what it was worth. `out`: they've found the way out.
func _waves_end(out := false) -> void:
	var n := maxi(_wave_now(), 1)
	var got := _bank()
	if not from_editor:
		Campaign.note_wave(_wave_key(), n)
		if out:
			Campaign.note_escape(_wave_key(), n)
	var line := Lang.t("You got to wave %d.", n) if not out else Lang.t("You got out in wave %d.", n)
	if _best > 0:
		line += "  " + (Lang.t("Your best before: %d.", _best) if n > _best else Lang.t("Your best: %d.", _best))
	var b := _end_buttons(false)
	hud.end_screen(Lang.t("OUT OF THERE") if out else Lang.t("WAVE %d", n), "%s\n%s%s%s" % [Lang.t(data.meta.get("name", "")), line, _who_did_what(), got], out or n > _best, b)


# ------------------------------------------------------------------ the end

## Kills of everybody, if there's more than one.
func _who_did_what() -> String:
	if not online:
		return "\n" + Lang.t("Kills %d", player.kills)
	var out := ""
	for id: int in entries:
		out += "\n%s   %d" % [entries[id].name, int(entries[id].kills)]
	return out


## Host: it's over for everybody.
func _tell_end(success: bool, reason: String) -> void:
	if hosting():
		var kills := {}
		for id: int in entries:
			kills[id] = int(entries[id].kills)
		tell(&"_mission", [director.told()])
		tell(&"_over", [success, reason, director.elapsed, kills])


@rpc("authority", "reliable")
func _over(success: bool, reason: String, elapsed: float, kills: Dictionary) -> void:
	if director == null or director.finished:
		return
	director.finished = true
	director.elapsed = elapsed
	for id: int in kills:
		if entries.has(id):
			entries[id].kills = kills[id]
	if success:
		_on_complete()
	else:
		Sfx.play("fail", 0.0, 0.0)
		_on_failed(reason)


func _on_complete() -> void:
	_tell_end(true, "")
	if director.got_out and not waves.is_empty():
		_waves_end(true)
		get_tree().paused = false
		player.brain.set("enabled", false)
		_report(true)
		return
	var reward := int(data.meta.get("reward", 0))
	var t := "%d:%02d" % [int(director.elapsed) / 60, int(director.elapsed) % 60]
	Game.state_for(player.char_id)["hp"] = player.hp
	var got := _bank()
	Campaign.finished(Game.params, {"time": director.elapsed, "kills": player.kills}, Checkpoint.player_state(player))
	var last := Campaign.of(Game.params) != "" and Campaign.next(Game.params) == ""
	_results(Lang.t("CAMPAIGN COMPLETE") if last else Lang.t("MISSION COMPLETE"), "%s\n%s%s%s%s%s" % [Lang.t(data.meta.get("name", "")), Lang.t("Time %s   Kills %d", [t, player.kills]), _who_did_what() if online else "", "   " + Lang.t("Reward %d", reward) if reward > 0 else "", _told_by_goals() + ("\n" + level.stealth.summary() if level.stealth.on else ""), got])
	get_tree().paused = false
	player.brain.set("enabled", false)
	_report(true)


func _told_by_goals() -> String:
	var out := ""
	for o: ObjectiveBase in director.objectives:
		if o.done and o.result() != "":
			out += "\n" + o.result()
	return out


func _results(head: String, text: String) -> void:
	var b := _end_buttons(true)
	if Progress.on() and not from_editor:
		b.push_front([UpgradesUI.button_text(player.char_id), func() -> void:
			UpgradesUI.open(player.char_id).closed.connect(func() -> void: _results(head, text))])
	hud.end_screen(head, text, true, b)


## What the mission paid, and a line about it. Trying a level from the editor pays nothing.
func _bank() -> String:
	if not Progress.on() or from_editor:
		return ""
	var first := Game.params.has("procgen") or Campaign.best(str(Game.params.get("mission", "-"))).is_empty()
	if Game.params.get("story", false) == true:
		first = Game.params.has("procgen") or Story.get_flag("job_done_" + str(Game.params.get("job", ""))) != true
	elif not Game.params.has("mission") and not Game.params.has("procgen"):
		first = false                 # a level file opened by hand: nobody knows whether you've been here
	var n := Progress.pay(earned, data.meta, first)
	var up := Progress.add_xp(player.char_id, n)
	return "\n" + Lang.t("+%d experience", n) + ("   " + Lang.t("Level %d!", Progress.level(player.char_id)) if up > 0 else "")


func _on_failed(reason: String) -> void:
	_tell_end(false, reason)
	if waves.is_empty():
		_failed_screen(reason)
	else:
		_waves_end()
	player.brain.set("enabled", false)
	_report(false)


func _failed_screen(reason: String) -> void:
	var b := _end_buttons(false)
	if Difficulty.on() and SettingsTable.offered("difficulty") and not guest():
		b.insert(b.size() - 1, [Lang.t("Difficulty: %s", Difficulty.title()), func() -> void:
			SettingsMenu.open("difficulty").closed.connect(_failed_screen.bind(reason))])
	hud.end_screen("MISSION FAILED", reason, false, b)


func _report(success: bool) -> void:
	if bool(Game.params.get("story", false)):
		if player:
			player.survival.hand_back()
		Life.mission_finished({"success": success, "job": Game.params.get("job", ""), "mission": data.meta.get("id", level_path.get_file().get_basename()),
			"reward": int(data.meta.get("reward", 0))})


func _end_buttons(success: bool) -> Array:
	var b := []
	if online:
		return _end_buttons_online(success)
	if from_editor:
		b.append([Lang.later("Back to editor  [F5]"), _back_to_editor])
	if success and Campaign.next(Game.params) != "":
		var to := Campaign.next(Game.params)
		b.append([Lang.t("Next: %s", Registry.mission(to).get("name", to)), func() -> void: Campaign.play(to, Campaign.of(Game.params))])
	if not success and not checkpoint.is_empty():
		b.append([Lang.later("Back to the checkpoint"), _to_checkpoint])
	if not success or not bool(Game.params.get("story", false)):
		b.append([Lang.later("Restart mission") if not success and not checkpoint.is_empty() else Lang.later("Retry"), _retry])
	var ret: String = Game.params.get("return_scene", "")
	if ret != "":
		b.append([Lang.later("Continue"), func() -> void: Game.goto(ret, {"returning": true})])
	b.append([Lang.later("Main menu"), Game.goto_menu])
	return b


## With others it's the host who says what comes next.
func _end_buttons_online(success: bool) -> Array:
	var b := []
	if hosting():
		if success and Campaign.next(Game.params) != "":
			var to := Campaign.next(Game.params)
			b.append([Lang.t("Next: %s", Registry.mission(to).get("name", to)), func() -> void:
				Net.start_match(Campaign.params_for(to, Campaign.of(Game.params)).merged({"scene": "mission_scene"}))])
		if not success and not checkpoint.is_empty():
			b.append([Lang.later("Back to the checkpoint"), _to_checkpoint])
		b.append([Lang.later("Again from the start"), _retry])
		b.append(["Back to the lobby", Net.to_lobby])
	b.append([Lang.later("Leave"), func() -> void:
		Net.leave()
		Game.goto_menu()])
	return b


## From the very beginning.
func _retry() -> void:
	var p := Game.params.duplicate()
	p.erase("checkpoint")
	if online:
		Net.start_match(p)
		return
	Campaign.keep_checkpoint(p, {})
	Game.goto(scene_file_path, p)


func _to_checkpoint() -> void:
	var p := Game.params.duplicate()
	p["checkpoint"] = checkpoint
	if online:
		Net.start_match(p)
	else:
		Game.goto(scene_file_path, p)


func _back_to_editor() -> void:
	Game.goto(Registry.path("editor_scene", "res://game/scenes/level_editor.tscn"), {"level": level_path, "level_data": data, "returning": true})


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and (e as InputEventKey).physical_keycode == KEY_F5:
		if from_editor:
			_back_to_editor()
	elif ModalPanel.any_open() or director == null:
		return
	elif e.is_action_pressed("pause") and not director.finished:
		var extra := []
		if from_editor:
			extra.append([Lang.later("Back to editor"), _back_to_editor])
		if not checkpoint.is_empty() and not guest():
			extra.append([Lang.later("Back to the checkpoint"), _to_checkpoint])
		extra.append([Lang.later("Map"), _open_map])
		if player and player.survival.on:
			extra.append(["What you carry", InventoryUI.open])
		extra.append(["Quest log", InventoryUI.open.bind("quests")])
		if hosting():
			extra.append(["Back to the lobby", Net.to_lobby])
		PauseMenu.open_menu(extra, _retry if not guest() else Callable()).on_leave = Net.leave
	elif e.is_action_pressed("quest_log"):
		InventoryUI.open("quests")
	elif e.is_action_pressed("map"):
		_open_map()
	elif e.is_action_pressed("bearings"):
		way.ask()
	elif e.is_action_pressed("inventory") and player and player.survival.on:
		InventoryUI.open()


func _open_map() -> void:
	MapPanel.open(way.seen, way, player)


# ------------------------------------------------------------------ online (§16.4)

## Somebody has come along, or been met on the way.
## In a game of waves health comes back by itself after a while without being hurt; a companion's does anyway.
func _breathes(p: ForgePlayer) -> void:
	p.recover = float(waves.get("recover", 0.0))
	p.recover_after = float(waves.get("recover_after", 5.0))


func _on_joined(c: Companion) -> void:
	if not online:
		player.downs = not waves.is_empty() or data.meta.get("downs", false) == true
		return
	var id := FRIEND_ID + entries.size()
	while entries.has(id):
		id += 1
	_add_entry(id, c.char_id, c.display_name, 0, true, 1)
	entries[id]["companion"] = c.id
	entries[id].node = c
	c.set_meta("net_id", id)
	tell(&"_spawn_remote", _card(id))


func _card(id: int) -> Array:
	var e: Dictionary = entries[id]
	var p := body_of(id)
	return [id, e.char, e.name, e.bot, int(e.peer), p.global_position if p else Vector3.ZERO, p.yaw if p else 0.0, str(e.get("companion", ""))]


## Host: a guest has the level up. They get a body beside ours, and hear who and what there is.
@rpc("any_peer", "reliable")
func _client_ready() -> void:
	var to := _from()
	if not Net.is_host() or to == 0 or director == null or entries.has(to):
		return
	var r: Dictionary = Net.roster.get(to, {})
	var n := people().size()
	var who := str(r.get("char", ""))
	_add_entry(to, who if Registry.characters.has(who) else str(Registry.character_order[0]), str(r.get("name", "Player")), 0, false, to)
	var starts := level.spawn_points("S")
	var at := CompanionBrain.beside(level, player, 1.5 + 0.7 * n)
	var face := player.yaw
	if checkpoint.is_empty() and not begun and starts.size() > n:
		at = starts[n].pos
		face = -int(starts[n].rot) * PI / 2.0
	_spawn_other(to, at, face)
	callv(&"rpc_id", [to, &"_spawn_remote"] + _card(to))
	for id: int in entries:
		if id != to:
			callv(&"rpc_id", [to, &"_spawn_remote"] + _card(id))
	tell(&"_spawn_remote", _card(to))
	_welcome(to)
	foes.welcome(to)
	_mission.rpc_id(to, director.told())
	if boons:
		_boons_now.rpc_id(to, boons.on, boons.lying.keys().filter(func(k: int) -> bool: return is_instance_valid(boons.lying[k])).map(func(k: int) -> Array: return [k, boons.lying[k].id, boons.lying[k].global_position]))
	if begun:
		_go.rpc_id(to)


func _spawn_other(id: int, at: Vector3, face: float) -> void:
	var e: Dictionary = entries[id]
	var p: ForgePlayer
	if str(e.get("companion", "")) != "":
		var c := Companion.create(str(e.companion))
		c.leader = player
		p = c
	else:
		p = ForgePlayer.new()
		p.setup(e.char, null, false)
	_enter(id, p)
	p.downs = true
	p.position = at + Vector3.UP * 0.1
	p.rotation.y = face
	add_child(p)
	if not p is Companion:
		_name_tag(p, Color(str(p.profile.get("color", "#8fe388"))).lerp(Color.WHITE, 0.3))
		if not guest():
			p.fired.connect(director._on_player_fired)
			_aboard(p)


@rpc("authority", "reliable")
func _spawn_remote(id: int, char_id: String, nm: String, bot: bool, peer: int, at: Vector3, face: float, companion: String) -> void:
	if body_of(id) != null:
		return
	_add_entry(id, char_id, nm, 0, bot, peer)
	entries[id]["companion"] = companion
	if id == local_id:
		_spawn_player(at, face)
		_set_up()
	else:
		_spawn_other(id, at, face)


@rpc("authority", "reliable")
func _go() -> void:
	if player and not begun:
		_begin()


@rpc("authority", "reliable")
func _mission(how: Dictionary) -> void:
	_said = how
	if director:
		director.take(how)


@rpc("authority", "reliable")
func _checkpoint(stamp: int) -> void:
	_kept = {"level": stamp, "player": Checkpoint.player_state(player)}
	HUD.toast("Checkpoint", UiKit.OK, 2.0)


@rpc("authority", "reliable")
func _done(id: String, optional: bool) -> void:
	Story.emit_event("objective_done", {"id": id, "mission": data.meta.get("id", ""), "optional": optional})


@rpc("authority", "reliable")
func _reveal(what: String) -> void:
	if way:
		way.seen.reveal(what)
