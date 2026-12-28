class_name FlagGame
extends Node
## Capture the Flag (BERT-FORGE §16.3): take the other team's flag, bring it to where your own stands, and yours has to be
## there. Whoever falls loses it where they stood; its own team sends it home by touching it, the others pick it up again,
## and left alone it goes home by itself. The host says what happens to the flags, the guests hear of it.
## It also tells bots what to do: some stay home, some go for the flag, and all of them drop that when something happens.

const LIE := 20.0                # seconds a dropped flag stays there
const NEAR := 1.7                # metres
const GUARDS := 0.34             # share of a team's bots that stay at home

var scene: ArenaMatch
var flags: Array[Dictionary] = []        # one per team: {home, at, how: "home" | "carried" | "lying", by (id), left, node}
var caps := [0, 0]


func setup(s: ArenaMatch) -> void:
	scene = s
	for t in 2:
		var home := FlagStand.home_in(s.level, t)
		var node := FlagStand.cloth(FlagStand.COLORS[t], t)
		s.add_child(node)
		node.global_position = home
		flags.append({"home": home, "at": home, "how": "home", "by": -1, "left": 0.0, "node": node})
	for st in s.level.flag_stands:
		st.visible = true
	if s.level.flag_stands.is_empty():
		for t in 2:
			var st := FlagStand.make({"flag": FlagStand.TEAMS[t]})
			s.add_child(st)
			st.global_position = flags[t].home
			st.visible = true


## Whose flag somebody carries, -1 for nobody's.
func carried_by(id: int) -> int:
	for t in 2:
		if flags[t].how == "carried" and flags[t].by == id:
			return t
	return -1


func _physics_process(delta: float) -> void:
	for t in 2:
		var f := flags[t]
		FlagStand.wave(f.node)
		var who := scene.body_of(f.by) if f.how == "carried" else null
		if who:
			f.node.global_position = who.global_position + who.global_basis.z * 0.28 + Vector3.UP * 0.35
			f.node.rotation = Vector3(0.18, who.rotation.y, 0)
			f.node.scale = Vector3.ONE
			if who == scene.body_of(scene.local_id):           # our own: small, and to the side we aren't looking past
				f.node.scale = Vector3.ONE * 0.55
				if who.tp_cam and who.tp_cam.shoulder_side > 0.0:
					f.node.rotation = Vector3(-0.18, who.rotation.y + PI, 0)
			f.at = who.global_position
		else:
			f.node.scale = Vector3.ONE
			f.node.global_position = (f.node.global_position as Vector3).lerp(f.at, minf(delta * 14.0, 1.0))
			f.node.rotation = Vector3(0.0 if f.how == "home" else 0.35, 0, 0)
		if f.how == "lying":
			f.left = maxf(f.left - Game.real_delta(delta), 0.0)
	if not scene.over and Net.is_host():
		_rule()
	_show()


# ------------------------------------------------------------------ the rules, at the host's

func _rule() -> void:
	for t in 2:
		var f := flags[t]
		if f.how == "carried":
			var who := scene.body_of(f.by)
			if who == null or not who.is_alive():
				_drop(t, who)
			elif flags[1 - t].how == "home" and _at(who, flags[1 - t].home):
				_capture(t, f.by)
			continue
		if f.how == "lying" and f.left <= 0.0:
			_say(t, "home", -1, f.home)
			continue
		for id: int in scene.entries:
			var n := scene.body_of(id)
			if n == null or not n.is_alive() or not _at(n, f.at):
				continue
			var theirs := int(scene.entries[id].team) % 2 == t
			if not theirs and carried_by(id) < 0:
				_say(t, "carried", id, f.at)
				break
			if theirs and f.how == "lying":
				_say(t, "home", id, f.home)
				break


static func _at(n: Node3D, p: Vector3) -> bool:
	return Vector2(n.global_position.x - p.x, n.global_position.z - p.z).length() < NEAR and absf(n.global_position.y - p.y) < 1.8


## It lies where they fell, or goes home from where nobody could get it.
func _drop(t: int, who: ForgePlayer) -> void:
	var at: Vector3 = who.global_position if who else flags[t].at
	var down := scene.level.nearest_floor(at)
	if absf(down.y - at.y) > LevelData.STOREY or Vector2(down.x - at.x, down.z - at.z).length() > LevelData.CELL * 1.5 or at.y < -1.0:
		_say(t, "home", -1, flags[t].home)
		return
	var hit := Combat.ray(scene.get_world_3d().direct_space_state, at + Vector3.UP, at + Vector3.DOWN * 3.0, [who] if who else [], Layers.WORLD)
	_say(t, "lying", -1, hit.position if not hit.is_empty() else down)


func _capture(t: int, by: int) -> void:
	_say(t, "captured", by, flags[t].home)
	scene.flag_captured()


func _say(t: int, what: String, by: int, at: Vector3) -> void:
	scene.tell(&"_flag", [t, what, by, at, caps])
	hear(t, what, by, at)


# ------------------------------------------------------------------ what has happened, everywhere

func hear(t: int, what: String, by: int, at: Vector3) -> void:
	var f := flags[t]
	var mine := scene.my_team() == t
	var who: String = scene.entries[by].name if scene.entries.has(by) else ""
	f.by = by if what == "carried" else -1
	f.at = at
	f.left = LIE
	f.how = "home" if what == "captured" else what
	match what:
		"carried":
			if by == scene.local_id:
				HUD.banner("You have their flag", "Bring it to your own", FlagStand.COLORS[t])
			else:
				HUD.toast(Lang.t("%s has your flag", who) if mine else Lang.t("%s has their flag", who), UiKit.DANGER if mine else UiKit.OK)
			Sfx.play("flag_lost" if mine else "flag_taken", -2.0, 0.0)
		"lying":
			HUD.toast(Lang.later("Your flag is on the ground") if mine else Lang.later("Their flag is on the ground"), UiKit.WARN)
		"home":
			HUD.toast(Lang.later("Your flag is back home") if mine else Lang.later("Their flag is back home"), UiKit.OK if mine else UiKit.TEXT)
			Sfx.play("beep", -4.0, 0.0)
		"captured":
			caps[1 - t] += 1
			var ours := not mine
			if scene.entries.has(by):
				scene.entries[by]["caps"] = int(scene.entries[by].get("caps", 0)) + 1
			HUD.banner(Lang.later("Blue team scores") if t == 0 else Lang.later("Red team scores"), who, FlagStand.COLORS[1 - t])
			Sfx.play("flag_home" if ours else "flag_lost", 0.0, 0.0)


## One who joins late, or whose picture has to be put right.
func tell_state(to: int) -> void:
	for t in 2:
		scene._flag_is.rpc_id(to, t, flags[t].how, flags[t].by, flags[t].at, flags[t].left, caps)


func words() -> String:
	var me := scene.my_team()
	var out := []
	for t: int in [me, 1 - me]:
		var f := flags[t]
		var it := Lang.t("at home")
		if f.how == "carried":
			it = Lang.t("with you") if f.by == scene.local_id else Lang.t("with %s", scene.entries.get(f.by, {}).get("name", Lang.later("somebody")))
		elif f.how == "lying":
			it = Lang.t("on the ground, %d", ceili(f.left))
		out.append(Lang.t("Your flag: %s", it) if t == me else Lang.t("Their flag: %s", it))
	return "      ".join(PackedStringArray(out))


func _show() -> void:
	if scene.hud == null:
		return
	var out := []
	for t in 2:
		var f := flags[t]
		if f.how == "carried" and f.by == scene.local_id:
			out.append({"pos": flags[1 - t].home + Vector3.UP * 1.6, "color": FlagStand.COLORS[1 - t], "shape": "spot", "text": Lang.c("flag", "Home")})
			continue
		if f.how == "home" and flags[1 - t].how == "carried" and flags[1 - t].by == scene.local_id:
			continue                      # that's "Home" already
		out.append({"pos": (f.at as Vector3) + Vector3.UP * (2.5 if f.how == "carried" else 1.7), "color": FlagStand.COLORS[t], "shape": "flag", "sign": Emblem.TEAMS[t],
			"text": "" if f.how == "home" else ("%d" % ceili(f.left) if f.how == "lying" else str(scene.entries.get(f.by, {}).get("name", "")))})
	scene.hud.marks = out


# ------------------------------------------------------------------ bots

## Does this one stay at home when nothing is going on?
func guards(id: int) -> bool:
	var team := int(scene.entries[id].team) % 2
	var mates := scene.entries.keys().filter(func(i: int) -> bool: return scene.entries[i].bot and int(scene.entries[i].team) % 2 == team)
	mates.sort()
	return mates.find(id) < roundi(mates.size() * GUARDS)


## Where a bot should be going, INF: wherever it likes. `p` is always one of ours: only the host has bots.
func goal_for(p: ForgePlayer) -> Vector3:
	var id := PlayScene.id_of(p)
	if not scene.entries.has(id):
		return Vector3.INF
	var team := int(scene.entries[id].team) % 2
	var ours := flags[team]
	var theirs := flags[1 - team]
	if theirs.how == "carried" and theirs.by == id:
		return ours.home if ours.how != "home" or not _at(p, ours.home) else ours.home + _beside(id)
	var guard := guards(id)
	if ours.how == "lying" and (guard or p.global_position.distance_to(ours.at) < 24.0):
		return ours.at
	if ours.how == "carried" and (guard or theirs.how != "home" or id % 2 == 0):
		return ours.at                   # after them
	if theirs.how == "lying":
		return theirs.at if not guard else ours.home + _beside(id)
	if guard:
		return ours.home + _beside(id)
	if theirs.how == "carried":          # one of us has it: stay with them
		return (theirs.at as Vector3) + _beside(id)
	return theirs.at


## How much it wants to be there rather than fight on the way.
func hurry(p: ForgePlayer) -> float:
	return 2.6 if carried_by(PlayScene.id_of(p)) >= 0 else 1.0


## Not all on the same spot.
static func _beside(id: int) -> Vector3:
	return Vector3(3.4, 0, 0).rotated(Vector3.UP, id * 2.4 + float(Time.get_ticks_msec() / 6000 + id) * 1.1)
