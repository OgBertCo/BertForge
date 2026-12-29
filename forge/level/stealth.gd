class_name Stealth
extends Node
## Sneaking (BERT-FORGE §7.13): what it takes to be noticed, who has found out what, the alarm, and the bodies.
## Every level has one. In an ordinary level it only means that enemies need a moment to notice somebody who creeps, and
## can be taken down from behind. A level made for sneaking says so in its sidecar, and is played by SNEAKING:
##   "stealth": true            or its own numbers on top: "stealth": {"notice": 1.4, "dark": 0.2}
## A game changes the numbers for all its levels with STEALTH in the manifest: the keys of RULES, and "sneaking" for those
## of SNEAKING. "everywhere": true makes every mission one for sneaking.

signal noticed(by: Node3D)              # somebody has found the player out
signal alarm_changed(on: bool)
signal body_found(by: Node3D)

const RULES := {
	"notice": 0.0,        # seconds it takes to notice somebody who stands in the light 15 m away. Nearer is quicker
	"crouched": 1.0,      # as many more if they crouch
	"sight": 1.0,         # how far enemies see, as a share of the "sight" in their row
	"low_sight": 1.0,     # and of that, somebody who crouches
	"dark": 1.0,          # and of that, somebody in complete darkness. 1: light doesn't matter
	"steps": 0.0,         # metres from which walking is heard. Running twice as far, creeping not at all
	"surprise": 1.0,      # damage to somebody who doesn't know you're there
	"shout": 0.0,         # seconds from finding you out to telling the others: the time you have to stop them
	"takedown": true,     # from behind, with the key for using things
	"bodies": false,      # bodies stay where they fall, are found, and can be carried off
	"lamps": false,       # hanging lamps can be shot out
	"pebbles": false,     # there's a key for throwing one, and they go to see what that was
	"search": 14.0,       # seconds they look for you once they've lost you
	"alarm": 45.0,        # seconds the alarm rings
}
const SNEAKING := {"notice": 1.0, "crouched": 0.9, "sight": 0.62, "low_sight": 0.75, "dark": 0.3, "steps": 7.0,
	"surprise": 2.0, "shout": 1.4, "bodies": true, "lamps": true, "pebbles": true, "search": 20.0}
const WONDER := 0.5                      # noticed this far, they come and look
const CALM := ["idle", "patrol", "return", "curious"]
const DIM := 0.09                        # light() under this is complete darkness
const BRIGHT := 0.5                      # and over this it's as good as day
const MOST_BODIES := 24
const PEBBLE := {"speed": 16.0, "gravity": 14.0, "color": "#8d8f96", "size": 0.09, "life": 5.0}
const PEBBLE_HEARD := 13.0               # metres
const PEBBLE_EVERY := 0.9                # seconds
const LINES := {
	"wonder": ["Huh?", "What was that?", "Somebody there?", "Did you hear that?"],
	"lost": ["Must have been nothing.", "I'm hearing things.", "Nobody here."],
	"shout": ["Over here!", "Intruder!", "I see them!"],
	"body": ["Somebody's down here!", "They got one of us!"],
	"alarm": ["Hit the alarm!"],
}

var level: GridLevel
var on := false                          # is this a level made for sneaking?
var rules := RULES
var alarm := false
var alarm_left := 0.0
var seen := 0                            # how often the player was found out
var takedowns := 0
var bodies_found := 0
var alarms := 0
var watch: Array[Dictionary] = []        # who's looking at the player right now: {who, amount, t}, for the HUD
var panels: Array[AlarmPanel] = []
var cameras: Array[WatchCamera] = []
var bodies: Array[Dictionary] = []       # {rag, found}
var _lamps: Array[Light3D] = []
var _out := {}                           # the lamps somebody shot out, by the names in GridLevel.placed
var _ambient := 0.0
var _lit := {}                           # who -> [until when, how much]
var _said := -99.0
var _t := 0.0


func setup(lv: GridLevel) -> void:
	level = lv
	name = "Stealth"
	rules = rules_of(lv.data)
	on = sneaking(lv.data)


## Is a level made for sneaking?
static func sneaking(d: LevelData) -> bool:
	var said: Variant = d.meta.get("stealth", Registry.stealth.get("everywhere", false) == true and d.mode() == "mission")
	return said is Dictionary or said == true


static func rules_of(d: LevelData) -> Dictionary:
	var out := RULES.merged(Registry.stealth, true)
	if sneaking(d):
		out.merge(SNEAKING, true)
		out.merge(Registry.stealth.get("sneaking", {}), true)
		if d.meta.get("stealth") is Dictionary:
			out.merge(d.meta.stealth, true)
	return out


static func here(tree: SceneTree) -> Stealth:
	for lv: GridLevel in tree.get_nodes_in_group("level"):
		return lv.stealth
	return null


func num(rule: String) -> float:
	return float(rules.get(rule, 0.0))


# ------------------------------------------------------------------ being seen

## Is somebody keeping low? A slide doesn't count: it's fast and loud.
static func low(who: Node) -> bool:
	return float(who.get("crouch_amt") if who.get("crouch_amt") != null else 0.0) > 0.6 and who.get("sliding") != true


## How far somebody whose eyes reach `far` metres sees `who`.
func sight(who: Node3D, far: float) -> float:
	var k := num("sight")
	if low(who):
		k *= num("low_sight")
	return far * k * lerpf(num("dark"), 1.0, lit(who))


## What a look of `sec` seconds adds to how much of `who` has been noticed (1 = found out). `d`: metres away. `ahead`: 1 =
## looks straight at them, 0 = out of the corner of an eye. `keen`: 1 on a quiet night, more for whoever is on their guard.
func look(who: Node3D, d: float, ahead: float, sec: float, keen := 1.0) -> float:
	var takes := num("notice") + (num("crouched") if low(who) else 0.0)
	takes *= clampf(d / 15.0, 0.12, 2.5) * lerpf(1.7, 1.0, clampf(ahead, 0.0, 1.0)) / lerpf(0.4, 1.0, lit(who))
	takes *= Difficulty.of("foe_notice") / maxf(keen, 0.1)
	return 1.0 if takes < 0.05 else sec / takes


## Tells the HUD that `by` has noticed so much of the player.
func watching(by: Node3D, who: Node3D, amount: float) -> void:
	if who == null or not who.is_in_group("player"):
		return
	for w in watch:
		if w.who == by:
			w.amount = amount
			w.t = _t
			return
	watch.append({"who": by, "amount": amount, "t": _t})


## Whoever isn't looking any more is dropped from the HUD.
func lost_sight(by: Node3D, amount: float) -> void:
	for w in watch:
		if w.who == by:
			w.amount = amount
			w.t = _t
	watch = watch.filter(func(w: Dictionary) -> bool: return w.who != by or amount > 0.02)


func found_out(by: Node3D, who: Node3D) -> void:
	watch = watch.filter(func(w: Dictionary) -> bool: return w.who != by)
	if who == null or not who.is_in_group("player"):
		return
	if not hunted(by):
		seen += 1
	noticed.emit(by)


## Is anybody after the player (but for `but`)?
func hunted(but: Node = null) -> bool:
	return get_tree().get_nodes_in_group("enemy").any(func(e: Node) -> bool: return e != but and e.get("state") == "chase")


# ------------------------------------------------------------------ light and dark

## How well lit somebody is, 0 (pitch dark) to 1. Always 1 where the rules don't care.
func lit(who: Node3D) -> float:
	if num("dark") >= 1.0:
		return 1.0
	var id := who.get_instance_id()
	var was: Array = _lit.get(id, [-1.0, 1.0])
	if float(was[0]) > _t:
		return was[1]
	var k := clampf((light(who.global_position + Vector3.UP * (0.6 if low(who) else 1.1), who) - DIM) / (BRIGHT - DIM), 0.0, 1.0)
	var w: Variant = who.get("weapons")
	if w is WeaponHandler and w.recently_fired():        # the flash of their own gun
		k = 1.0
	_lit[id] = [_t + 0.15, k]
	return k


## The light at a point: what the level has everywhere, the sun, and every lamp that shines on it. About 1 under a lamp.
func light(p: Vector3, who: Node3D = null) -> float:
	var space := level.get_world_3d().direct_space_state
	var not_these: Array = [who] if who is CollisionObject3D else []
	var sum := _ambient
	if level.sun and level.sun.visible and level.sun.light_energy > 0.02:
		if Combat.ray(space, p, p + level.sun.global_basis.z * 90.0, not_these, Layers.WORLD).is_empty():
			sum += level.sun.light_energy * level.sun.light_color.get_luminance()
	for l in _lamps:
		if not is_instance_valid(l) or not l.is_visible_in_tree():
			continue
		var to := l.global_position - p
		var d := to.length()
		var far := lamp_range(l)
		if d >= far:
			continue
		var k := l.light_energy * l.light_color.get_luminance() * pow(1.0 - pow(d / far, 4.0), 2.0) / maxf(d, 1.0)
		if l is SpotLight3D and to.normalized().dot(l.global_basis.z) < cos(deg_to_rad((l as SpotLight3D).spot_angle)):
			continue
		if k > 0.02 and Combat.ray(space, p, p + to * maxf(1.0 - 0.45 / d, 0.0), not_these, Layers.WORLD).is_empty():
			sum += k
	return sum


static func lamp_range(l: Light3D) -> float:
	return (l as OmniLight3D).omni_range if l is OmniLight3D else ((l as SpotLight3D).spot_range if l is SpotLight3D else 0.0)


## Call once the level stands, and again after lamps were added.
func count_lamps() -> void:
	_lamps.clear()
	for l: Node in level.entities.find_children("*", "Light3D", true, false):
		if lamp_range(l as Light3D) > 0.0 and not l.has_meta("no_shine"):
			_lamps.append(l as Light3D)
	if rules.get("lamps") == true:
		for k: String in level.placed:
			var n: Variant = level.placed[k]
			if is_instance_valid(n) and n is Node3D and (n as Node3D).has_meta("hanging") and (n as Node3D).get_node_or_null("Glass") == null:
				var g := Glass.new()
				g.key = k
				g.all = self
				g.name = "Glass"
				(n as Node3D).add_child(g)
	measure()


## The light there is everywhere, and again whenever the weather has changed it.
func measure() -> void:
	if level.env:
		var e := level.env.environment
		_ambient = e.ambient_light_energy * e.ambient_light_color.get_luminance() * 0.4


## A lamp goes out for good.
func put_out(key: String) -> void:
	var n: Variant = level.placed.get(key)
	_out[key] = true
	if not is_instance_valid(n):
		return
	for x: Node in (n as Node3D).find_children("*", "", true, false):
		if x is Light3D or x is Glass:
			x.queue_free()
		elif x is MeshInstance3D and (x as MeshInstance3D).material_override is StandardMaterial3D and ((x as MeshInstance3D).material_override as StandardMaterial3D).emission_enabled:
			var m := ((x as MeshInstance3D).material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
			m.emission_enabled = false
			m.albedo_color = Color("#1c1d22")
			(x as MeshInstance3D).material_override = m
			x.remove_meta("lamp")                     # and its wire can't bring it back


## What there is of a hanging lamp to hit.
class Glass:
	extends StaticBody3D
	var key := ""
	var all: Stealth
	var team := Combat.TEAM_NEUTRAL

	func _ready() -> void:
		collision_layer = Layers.BARRIER
		collision_mask = 0
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = Vector3(0.75, 0.4, 0.75)
		cs.shape = bs
		cs.position.y = LevelData.STOREY - 0.8
		add_child(cs)

	func take_damage(info: Dictionary) -> Dictionary:
		var src: Node = info.get("source", null)
		if src == null or not is_instance_valid(src) or src.is_in_group("enemy"):
			return {}
		var at := global_position + Vector3.UP * (LevelData.STOREY - 0.8)
		Sfx.play_at("glass", at)
		Fx.sparks(self, at, Vector3.DOWN)
		all.put_out(key)
		all.rustle(at + Vector3.DOWN * 2.0, 9.0, src)
		return {"dealt": 0.0}


# ------------------------------------------------------------------ noises

## Something that makes them wonder and come to look, not a shot: steps, a pebble, a whistle.
func rustle(at: Vector3, radius: float, by: Node = null) -> void:
	if level.weather:
		radius *= level.weather.hears(at)
	if radius < 0.5:
		return
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e == by or not e.is_alive():
			continue
		var d := at.distance_to(e.global_position)
		if d > radius:
			continue
		var hops := level.room_hops(at, e.global_position)
		if hops == 0 or hops == 1 and d < radius * 0.6 or d < radius * 0.35:
			e.wonder(at)


## Somebody took a step, landed, or slid.
func step(who: ForgePlayer, k := 1.0) -> void:
	if num("steps") > 0.0 and who.is_in_group("player") and not low(who):
		if not who.kit.hides_player():
			rustle(who.global_position, num("steps") * k * float(who.profile.get("steps", 1.0)), who)


## A pebble, to make them look the other way.
func toss(who: ForgePlayer) -> void:
	var t := who.aim_transform()
	var dir := (-t.basis.z + Vector3.UP * 0.16).normalized()
	var p := Projectile.spawn(who, who.head.global_position + dir * 0.5 + who.global_basis.x * 0.15, dir, PEBBLE, who, 0.0)
	p.harmless = true
	p.velocity += who.velocity * 0.4
	var me := self
	p.on_impact = func(pos: Vector3, n: Vector3, _what: Node) -> bool:
		if is_instance_valid(me):
			me.rustle(pos + n * 0.3, PEBBLE_HEARD, who if is_instance_valid(who) else null)
			Sfx.play_at("pebble", pos, 2.0, 40.0)
			Fx.dust(me, pos, n)
		return true
	Sfx.play_at("swing", who.global_position + Vector3.UP * 1.4, -10.0, 12.0)


# ------------------------------------------------------------------ telling the others

## Somebody saw something and says so: whoever is near goes looking there.
func call_over(by: Enemy, at: Vector3, radius := 18.0) -> void:
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e != by and e.is_alive() and e.state in CALM and e.global_position.distance_to(by.global_position) < radius and level.room_hops(by.global_position, e.global_position) <= 1:
			e.look_for(at)


## The panel this one should run to, null if there's none, it's too far, or another is on the way.
func panel_for(e: Enemy) -> AlarmPanel:
	if alarm or e.boss or e.body_model == null or e._spd() < 1.0 or get_tree().get_nodes_in_group("enemy").any(func(o: Enemy) -> bool: return o != e and is_instance_valid(o._errand)):
		return null
	var best: AlarmPanel = null
	var near := 30.0
	for p in panels:
		if is_instance_valid(p) and p.works():
			var d := p.global_position.distance_to(e.global_position)
			if d < near:
				near = d
				best = p
	return best


## Rings the alarm: everybody who's awake looks for the player around `at`, the radio rows on "alarm" fire, and the wires of
## the panels go on.
func ring(at: Vector3) -> void:
	alarm_left = num("alarm")
	for e: Enemy in get_tree().get_nodes_in_group("enemy"):
		if e.is_alive() and e.state != "chase" and e._area_awake():
			e.look_for(at)
	if alarm:
		return
	alarm = true
	alarms += 1
	_tell()


func stop_alarm() -> void:
	if not alarm:
		return
	alarm = false
	alarm_left = 0.0
	_tell()


func _tell() -> void:
	for p in panels:
		if is_instance_valid(p) and p.wire != "":
			level.wires.turn(p.wire, alarm)
	if MissionDirector.current:
		if alarm:
			MissionDirector.current.raise_alarm()
		else:
			MissionDirector.current.radio_event("quiet")
	HUD.toast("The alarm is ringing" if alarm else "The alarm has stopped", UiKit.DANGER if alarm else UiKit.OK)
	alarm_changed.emit(alarm)


func _physics_process(delta: float) -> void:
	_t += delta
	if alarm:
		if hunted():
			alarm_left = maxf(alarm_left, 10.0)
		alarm_left -= delta
		if alarm_left <= 0.0:
			stop_alarm()


# ------------------------------------------------------------------ bodies

## An enemy has fallen. Where bodies matter, this one stays.
func fell(e: Enemy, rag: Node3D) -> void:
	if rag == null or rules.get("bodies") != true or e.material == "machine":
		return
	rag.set_meta("stays", true)
	bodies = bodies.filter(func(body: Dictionary) -> bool: return is_instance_valid(body.rag))
	if bodies.size() >= MOST_BODIES:
		(bodies.pop_front().rag as Node3D).queue_free()
	bodies.append({"rag": rag, "found": false})
	var b := Body.new()
	b.rag = rag
	rag.add_child(b)


## The middle of a body: the ragdoll's own node stays where it was made.
static func middle(rag: Node3D) -> Vector3:
	var t := torso(rag)
	return t.global_position if t else rag.global_position


static func torso(rag: Node3D) -> RigidBody3D:
	for c in rag.get_children():
		if c is RigidBody3D and c.has_meta("corpse"):
			return c
	return null


## The first body this one sees that nobody has found yet: {} if there's none.
func body_in_sight(e: Enemy) -> Dictionary:
	for b in bodies:
		if b.found or not is_instance_valid(b.rag) or (b.rag as Node3D).has_meta("carried"):
			continue
		var at := middle(b.rag) + Vector3.UP * 0.25
		var d := at.distance_to(e.eye())
		var far := float(e.def.get("sight", 42.0)) * num("sight") * 0.7
		if d > far or (at - e.eye()).normalized().dot(-e.global_basis.z) < 0.35:
			continue
		if d > far * lerpf(num("dark"), 1.0, clampf((light(at) - DIM) / (BRIGHT - DIM), 0.0, 1.0)):
			continue
		if Combat.line_clear(e.get_world_3d().direct_space_state, e.eye(), at, [e]):
			return b
	return {}


func find_body(e: Enemy, b: Dictionary) -> void:
	b.found = true
	bodies_found += 1
	body_found.emit(e)
	Story.emit_event("body_found", {})
	call_over(e, middle(b.rag))


## Something to pick a body up by.
class Body:
	extends Node3D
	var rag: Node3D

	func _ready() -> void:
		add_to_group("interactable")

	func _physics_process(_d: float) -> void:
		global_position = Stealth.middle(rag) - Vector3.UP * 0.5

	func interact_prompt(who: Node) -> String:
		if rag.has_meta("carried"):
			return Lang.later("Put the body down")
		return Lang.later("Pick up the body") if who is ForgePlayer and (who as ForgePlayer).carry.can() else ""

	func interact(who: Node) -> void:
		if who is ForgePlayer:
			if (who as ForgePlayer).carry.rag:
				(who as ForgePlayer).carry.drop()
			else:
				(who as ForgePlayer).carry.take(rag)


# ------------------------------------------------------------------ what they say

## A line from somebody within earshot of the player, not too many of them.
func say(by: Enemy, what: String) -> void:
	if not on or _t - _said < 2.5 or by.material == "machine":
		return
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if p.global_position.distance_to(by.global_position) < 16.0:
			var lines: Array = (Registry.stealth.get("lines", LINES) as Dictionary).get(what, [])
			if not lines.is_empty():
				_said = _t
				HUD.subtitle_line(Lang.t("%s: %s", [by.def.get("name", Lang.later("Guard")), lines.pick_random()]), 2.2)
			return


# ------------------------------------------------------------------ results and checkpoints (§7.8)

## A line for the end of a mission.
func summary() -> String:
	if not on:
		return ""
	var bits := [Lang.t("Never seen") if seen == 0 else Lang.t("Seen once") if seen == 1 else Lang.n("Seen %d time", "Seen %d times", seen)]
	if takedowns > 0:
		bits.append(Lang.n("%d taken down", "%d taken down", takedowns))
	if bodies_found > 0:
		bits.append(Lang.n("%d body found", "%d bodies found", bodies_found))
	if alarms > 0:
		bits.append(Lang.t("the alarm rang") if alarms == 1 else Lang.n("the alarm rang %d time", "the alarm rang %d times", alarms))
	return "   ".join(bits)


func save_state() -> Dictionary:
	return {"seen": seen, "takedowns": takedowns, "bodies": bodies_found, "alarms": alarms, "out": _out.keys()}


func load_state(d: Dictionary) -> void:
	seen = int(d.get("seen", 0))
	takedowns = int(d.get("takedowns", 0))
	bodies_found = int(d.get("bodies", 0))
	alarms = int(d.get("alarms", 0))
	for k: String in d.get("out", []):
		put_out(k)
