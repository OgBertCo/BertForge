class_name Switch
extends StaticBody3D
## A switch (BERT-FORGE §10.11) in a ")" cell: a lever (E: over and back), a button (E: on, for a while if it says how
## long), a pressure plate (on while somebody stands on it) or a target (shoot it). It turns the wire in its option "wire",
## and shows how that stands, so two levers on one wire move together. Facing -z at rot 0; with a wall at its back it hangs
## on that, otherwise it stands on a post.

const CHAR := ")"
const KINDS := {
	"lever": {"name": "Lever", "color": "#ffb03a", "desc": "E throws it, E again throws it back."},
	"button": {"name": "Button", "color": "#ff6a5a", "desc": "E presses it. With a time it lets go again after that many seconds."},
	"plate": {"name": "Pressure plate", "color": "#7dff8a", "desc": "On while somebody stands on it: you, a friend or an enemy."},
	"target": {"name": "Target", "color": "#ff7a9c", "desc": "Shoot it to throw it. With a time it swings back after that many seconds."},
}
const OUT := 0.35               # seconds between two uses

var kind := "lever"
var wire := ""
var time := 0.0                  # seconds until it goes back by itself, 0 = never
var once := false                # thrown once, it stays that way
var lock := ""                   # the keycard it takes
var prompt := ""
var color := Color("#4fd0ff")    # the wire's
var emblem := ""                 # and its sign (Wires.emblem_of)
var high := 1.25                 # its middle above the floor
var on_wall := false
var level: GridLevel
var _left := 0.0
var _wait := 0.0
var _look := 0.0
var _down := false               # a plate with somebody on it
var _amount := 0.0
var _arm: Node3D
var _lamp: StandardMaterial3D


## As the option table of a cell says. `behind`: is there a wall at its back?
static func make(o: Dictionary, behind: bool, col: Color) -> Switch:
	var s := Switch.new()
	s.kind = str(o.get("switch", "lever"))
	s.wire = str(o.get("wire", ""))
	s.time = float(o.get("time", 0.0))
	s.once = o.get("once", false) == true
	s.lock = str(o.get("lock", ""))
	s.prompt = str(o.get("prompt", ""))
	s.on_wall = behind and s.kind != "plate"
	s.color = col
	s.high = float(o.get("height", 2.1 if s.kind == "target" else 1.25))
	return s


## Is there something to hang it on behind this cell?
static func wall_behind(d: LevelData, c: Vector3i, rot: int) -> bool:
	var back: Vector2i = [Vector2i(0, 1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i(1, 0)][posmod(rot, 4)]
	return d.ch(c.x + back.x, c.y + back.y, c.z) in ["#", "&"]


func _ready() -> void:
	add_to_group("switch")
	collision_mask = 0
	collision_layer = 0
	if kind in ["lever", "button"]:
		add_to_group("interactable")
	_build()
	_show(1.0 if is_on() else 0.0)


func is_on() -> bool:
	return level != null and level.wires.is_on(wire)


# ------------------------------------------------------------------ using it

func interact_prompt(actor: Node) -> String:
	if kind == "plate" or kind == "target" or once and is_on():
		return ""
	if needs(actor) != "":
		return Lang.t("Locked: needs the %s keycard", Lang.c("keycard", lock))
	if prompt != "":
		return prompt
	return Lang.later("Press the button") if kind == "button" else Lang.later("Pull the lever back") if is_on() else Lang.later("Pull the lever")


func needs(actor: Node) -> String:
	if lock == "" or actor == null:
		return ""
	var keys: Variant = actor.get("keys")
	return "" if keys is Dictionary and keys.get(lock, false) == true else lock


func interact(actor: Node) -> void:
	if _wait > 0.0:
		return
	_wait = OUT
	if needs(actor) != "":
		Sfx.play_at("door_locked", _mid())
		HUD.toast(Lang.t("It takes the %s keycard", Lang.c("keycard", lock)), Door.LOCK_COLORS.get(lock, UiKit.WARN))
		return
	use()


## Over it goes, whoever does it.
func use() -> void:
	if level == null or once and is_on():
		return
	if PlayScene.guest():
		PlayScene.here.ask_switch(get_meta("cell", Vector3i.ZERO))
		return
	if time > 0.0:
		_left = time
		level.wires.turn(wire, true, true)
	elif kind == "button":
		level.wires.turn(wire, true)
	else:
		level.wires.toggle(wire)
	Sfx.play_at("beep" if kind == "button" else "reload_in", _mid(), 2.0)


func take_damage(info: Dictionary) -> Dictionary:
	Fx.sparks(self, info.get("point", _mid()), -(info.get("dir", Vector3.FORWARD) as Vector3))
	if kind != "target" or _wait > 0.0:
		return {}
	var src: Node = info.get("source", null)
	if src == null or src.is_in_group("enemy"):
		return {}                    # a stray shot of theirs, or a blast nobody owns, opens no doors
	_wait = OUT
	Sfx.play_at("hit_metal", _mid(), 2.0)
	use()
	return {"dealt": 0.0}


func _physics_process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _left > 0.0 and Net.is_host():
		var was := _left
		_left -= delta
		var beat := 0.25 if _left < 2.0 else 1.0
		if int(was / beat) != int(_left / beat) and _left > 0.0:
			Sfx.play_at("beep", _mid(), -8.0, 30.0)
		if _left <= 0.0:
			level.wires.turn(wire, false)
	if kind == "plate":
		_weigh(delta)
	var to := 1.0 if is_on() else 0.0
	if kind == "plate":
		to = 1.0 if _down else 0.0
	if _amount != to:
		_show(move_toward(_amount, to, delta * (6.0 if kind != "button" else 12.0)))
	elif _lamp.emission_energy_multiplier < 1.0 and is_on() or _lamp.emission_energy_multiplier > 1.0 and not is_on():
		_show(_amount)


## Who's standing on it?
func _weigh(delta: float) -> void:
	_look -= delta
	if _look > 0.0:
		return
	_look = 0.05
	var yes := false
	for g: String in ["player", "companion", "enemy", "npc"]:
		for n: Node3D in get_tree().get_nodes_in_group(g):
			var p := n.global_position - global_position
			if absf(p.x) < 1.1 and absf(p.z) < 1.1 and p.y > -0.3 and p.y < 0.35 and (not n.has_method("is_alive") or n.is_alive()):
				yes = true
	if yes == _down:
		return
	_down = yes
	Sfx.play_at("reload_out" if yes else "reload_in", global_position, 0.0)
	if not Net.is_host():
		return
	if yes:
		_left = 0.0
		if once:
			level.wires.turn(wire, true)
		else:
			level.wires.hold(wire, self, true)
	elif not once:
		if time > 0.0:
			_left = time                 # it comes up slowly
			level.wires._held.get(wire, {}).erase(get_instance_id())
		else:
			level.wires.hold(wire, self, false)


# ------------------------------------------------------------------ what it looks like

func _mid() -> Vector3:
	return global_position + Vector3.UP * (0.1 if kind == "plate" else high)


func _build() -> void:
	var steel := Elevator._metal(Color("#4a4f5c"))
	var dark := Elevator._metal(Color("#2a2d36"))
	_lamp = Elevator._lamp(color, 2.0)
	if kind == "plate":
		Elevator._box(self, Vector3(2.3, 0.05, 2.3), Vector3(0, 0.025, 0), dark)
		_arm = Node3D.new()
		add_child(_arm)
		Elevator._box(_arm, Vector3(1.9, 0.1, 1.9), Vector3(0, 0.05, 0), steel)
		for i in 4:
			var along := i < 2
			Elevator._box(_arm, Vector3(1.9, 0.02, 0.09) if along else Vector3(0.09, 0.02, 1.9),
				Vector3(0, 0.105, 0.86 if i == 0 else -0.86) if along else Vector3(0.86 if i == 2 else -0.86, 0.105, 0), _lamp)
		if emblem != "":
			Emblem.plate(_arm, emblem, 0.4, Vector3(0, 0.105, 0), Vector3.UP, color, false)
		return
	var back := 1.5 if on_wall else 0.12                  # where the wall is, or the front of the post
	if not on_wall:
		Elevator._box(self, Vector3(0.5, 0.08, 0.5), Vector3(0, 0.04, 0), dark)
		Elevator._box(self, Vector3(0.16, high, 0.16), Vector3(0, high * 0.5, 0.04), steel, true)
		collision_layer = Layers.SNAG
	var at := Vector3(0, high, back)
	if emblem != "":
		Emblem.plate(self, emblem, 0.1, at + Vector3(0, {"lever": 0.48, "button": 0.34}.get(kind, 0.72), -0.02), Vector3.FORWARD)
	match kind:
		"lever":
			Elevator._box(self, Vector3(0.34, 0.62, 0.07), at + Vector3(0, 0, -0.035), steel)
			Elevator._box(self, Vector3(0.07, 0.44, 0.02), at + Vector3(0, 0, -0.075), dark)
			for y: float in [-0.25, 0.25]:
				Elevator._box(self, Vector3(0.24, 0.035, 0.02), at + Vector3(0, y, -0.075), _lamp)
			_arm = Node3D.new()
			_arm.position = at + Vector3(0, 0, -0.04)
			add_child(_arm)
			Elevator._box(_arm, Vector3(0.05, 0.05, 0.36), Vector3(0, 0, -0.18), dark)
			_ball(_arm, 0.07, Vector3(0, 0, -0.38), Elevator._metal(Color("#d8452f")))
		"button":
			Elevator._box(self, Vector3(0.34, 0.34, 0.08), at + Vector3(0, 0, -0.04), steel)
			_disc(self, 0.135, 0.03, at + Vector3(0, 0, -0.09), _lamp)
			_arm = Node3D.new()
			_arm.position = at + Vector3(0, 0, -0.1)
			add_child(_arm)
			_disc(_arm, 0.1, 0.08, Vector3(0, 0, -0.04), Elevator._metal(Color("#d8452f")))
		"target":
			add_to_group("damageable")
			collision_layer = Layers.WORLD | Layers.BARRIER
			Elevator._box(self, Vector3(0.12, 0.12, 0.16), at + Vector3(0, 0, -0.08), dark)
			_arm = Node3D.new()
			_arm.position = at + Vector3(0, 0, -0.18)
			add_child(_arm)
			for ring: Array in [[0.46, "#e8e2d4"], [0.33, "#d8452f"], [0.21, "#e8e2d4"]]:
				_disc(_arm, ring[0], 0.05, Vector3(0, 0, -0.02 - (0.46 - float(ring[0])) * 0.06), Elevator._metal(Color(str(ring[1]))))
			_disc(_arm, 0.1, 0.05, Vector3(0, 0, -0.045), _lamp)
			_disc(_arm, 0.5, 0.03, Vector3.ZERO, _lamp)
			Elevator._shape(self, Vector3(0.96, 0.96, 0.16), at + Vector3(0, 0, -0.18))


static func _disc(on: Node3D, r: float, thick: float, where: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = r
	cm.bottom_radius = r
	cm.height = thick
	cm.radial_segments = 24
	mi.mesh = cm
	mi.rotation.x = PI / 2.0
	mi.position = where
	mi.material_override = mat
	on.add_child(mi)


static func _ball(on: Node3D, r: float, where: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = r
	sm.height = r * 2.0
	mi.mesh = sm
	mi.position = where
	mi.material_override = mat
	on.add_child(mi)


## `k`: 0 = off, 1 = on. The lamps are bright while the wire is on, whatever this switch itself does.
func _show(k: float) -> void:
	_amount = k
	var lit := is_on()
	_lamp.emission_energy_multiplier = 3.0 if lit else 0.25
	_lamp.albedo_color = color if lit else color.darkened(0.55)
	match kind:
		"lever":
			_arm.rotation.x = lerpf(-0.75, 0.75, smoothstep(0.0, 1.0, k))
		"button":
			_arm.position.z = (1.5 if on_wall else 0.12) - 0.1 + 0.05 * k
		"plate":
			_arm.position.y = -0.06 * k
		"target":
			_arm.rotation.y = PI * smoothstep(0.0, 1.0, k)
