class_name WatchCamera
extends StaticBody3D
## A camera that watches for the player (BERT-FORGE §7.13): a row {"camera": "sweep"} in the sidecar's "props". It shines on
## what it sees, turns from side to side, and rings the alarm when it has had a good look. Being dark or low is no help; being
## out of its light is. It can be shot, stunned, worked by a wire ("on"), and turns one on itself when it finds you out ("wire").
##
## Row keys: pos, yaw (the way it looks), sweep (degrees to either side; 0 stays put), period (s, there and back), range (m),
## fov (degrees), tilt (degrees down), time (s it takes to be sure), on, wire.

const KINDS := {"sweep": {"name": "Camera", "hint": "Turns from side to side"}, "still": {"name": "Camera that stays put", "hint": "Watches one spot"}}
const REST := {"sweep": 40.0, "period": 9.0, "range": 13.0, "fov": 40.0, "tilt": 24.0, "time": 1.3}
static var CALM: Color:
	get: return Palette.of("calm")
static var WARY: Color:
	get: return Palette.of("wary")
static var FOUND: Color:
	get: return Palette.of("found")

var level: GridLevel
var row := {}
var team := Combat.TEAM_ENEMY
var material := "machine"
var dead := false
var amount := 0.0                # how sure it is, 1 = found somebody
var hp := 18.0
var _on := true
var _stun := 0.0
var _t := 0.0
var _look := 0.0
var _hold := 0.0                 # stays on whoever it found
var _call := 0.0
var _at: Node3D                  # who it sees
var _arm: Node3D
var _eye: Node3D
var _beam: SpotLight3D
var _cone: MeshInstance3D
var _lamp: StandardMaterial3D


static func make(p: Dictionary) -> WatchCamera:
	var c := WatchCamera.new()
	c.row = p
	return c


static func val(p: Dictionary, k: String) -> float:
	return 0.0 if k == "sweep" and str(p.get("camera", "")) == "still" else float(p.get(k, REST[k]))


## Where one goes that's put at `at`: on a wall if there's one beside it, looking away from it; else it hangs there and looks
## where it's turned.
static func place(d: LevelData, at: Vector3, yaw: float, out := 0.3) -> Dictionary:
	var c := LevelData.world_to_cell(at)
	var mid := LevelData.cell_center(c.x, c.y, 0)
	var best := {"pos": at, "yaw": yaw, "wall": false}
	var near := LevelData.CELL * 0.5 + 0.05
	for s: Vector2i in LevelData.SIDES.values():
		if not d.ch(c.x + s.x, c.y + s.y, clampi(c.z, 0, d.floors() - 1)) in ["#", "&"]:
			continue
		var way := Vector3(s.x, 0, s.y)
		var gap := LevelData.CELL * 0.5 - Vector3(at.x - mid.x, 0, at.z - mid.z).dot(way)
		if gap < near:
			near = gap
			best = {"pos": at + way * (gap - out), "yaw": rad_to_deg(atan2(way.x, way.z)), "wall": true}
	return best


## What's wrong with this one, "" for nothing.
static func problem(d: LevelData, p: Dictionary) -> String:
	if not KINDS.has(str(p.get("camera", ""))):
		return "A camera is \"%s\", not '%s'." % ["\" or \"".join(KINDS.keys()), p.get("camera", "")]
	var pos := GrapplePoint.at(p)
	var c := LevelData.world_to_cell(pos)
	if not d.inside(c.x, c.y, clampi(c.z, 0, d.floors() - 1)) or c.z < d.floors() and LevelData.is_solid(d.ch(c.x, c.y, c.z)):
		return "This camera is inside a wall."
	if seen_cells(d, p).is_empty():
		return "This camera looks at nothing anybody could walk through."
	return ""


## The cells it sees somebody in, for the editor and the validator.
static func seen_cells(d: LevelData, p: Dictionary) -> Array[Vector3i]:
	var out: Array[Vector3i] = []
	var pos := GrapplePoint.at(p)
	var far := val(p, "range")
	var half := val(p, "fov") * 0.5
	var c := LevelData.world_to_cell(pos)
	var n := ceili(far / LevelData.CELL)
	var yaw := deg_to_rad(float(p.get("yaw", 0.0)))
	var tilt := deg_to_rad(val(p, "tilt"))
	for f in range(maxi(c.z - 2, 0), mini(c.z, d.floors() - 1) + 1):
		for y in range(maxi(c.y - n, 0), mini(c.y + n, d.height - 1) + 1):
			for x in range(maxi(c.x - n, 0), mini(c.x + n, d.width - 1) + 1):
				if not Ladder.stands(d, Vector3i(x, y, f)):
					continue
				var to := LevelData.cell_center(x, y, f) + Vector3.UP * 1.1 - pos
				if to.length() > far:
					continue
				var side := rad_to_deg(absf(wrapf(atan2(-to.x, -to.z) - yaw, -PI, PI)))
				var down := rad_to_deg(absf(atan2(-to.y, Vector2(to.x, to.z).length()) - tilt))
				if side < half + val(p, "sweep") and down < half and d.in_the_way(pos, pos + to) == "":
					out.append(Vector3i(x, y, f))
	return out


# ------------------------------------------------------------------ the editor's

## What the palette has for a level where they watch out: cameras and the alarm.
static func palette() -> Array:
	return [
		{"id": "watch:sweep", "label": "Camera", "row": {"camera": "sweep"}, "color": "#7fe0a0", "high": 3.3,
			"desc": "Watches what's in its light and turns from side to side. It takes a moment to be sure, then rings the alarm. Goes on the nearest wall by itself. Shots and pulses put it out; a switch can (select it, N)."},
		{"id": "watch:still", "label": "Camera that stays put", "row": {"camera": "still"}, "color": "#7fe0a0", "high": 3.3,
			"desc": "Watches one spot: a door, a safe, a stair."},
		{"id": "watch:alarm", "label": "Alarm", "row": {"alarm": "panel"}, "color": "#ff5a4a", "high": 1.4,
			"desc": "Whoever finds the player out runs to the nearest one and rings it. Everybody comes, and what you connect it to (N) goes on for as long as it rings. The player can cut it, or turn it off. Goes on the nearest wall by itself."}]


## The row for the sidecar when one of them is put at `at`.
static func put(d: LevelData, what: Dictionary, at: Vector3, yaw: float) -> Dictionary:
	var spot := place(d, at, yaw, 0.12 if what.has("alarm") else 0.3)
	var p: Vector3 = spot.pos
	return what.merged({"pos": [snappedf(p.x, 0.01), snappedf(p.y, 0.01), snappedf(p.z, 0.01)], "yaw": snappedf(fposmod(float(spot.yaw), 360.0), 0.1)})


# ------------------------------------------------------------------ in the game

func _ready() -> void:
	add_to_group("watch_camera")
	add_to_group("damageable")
	add_to_group("electric")
	collision_layer = Layers.BARRIER
	collision_mask = 0
	_t = float(row.get("start", 0.0))
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.45, 0.5, 0.7)
	cs.shape = bs
	add_child(cs)
	_lamp = Elevator._lamp(CALM, 3.0)
	_arm = model(self, row, level.data if level else null, _lamp)
	_eye = _arm.get_node("Eye")
	_beam = SpotLight3D.new()
	_beam.set_meta("no_shine", true)               # what it sees isn't lit for the others
	_beam.spot_angle = val(row, "fov") * 0.5
	_beam.spot_range = val(row, "range")
	_beam.spot_attenuation = 0.6
	_beam.spot_angle_attenuation = 0.35
	_beam.light_energy = 3.0
	_beam.shadow_enabled = true
	_eye.add_child(_beam)
	_cone = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.03
	cm.bottom_radius = 1.0
	cm.height = 1.0
	cm.cap_top = false
	cm.cap_bottom = false
	cm.radial_segments = 28
	cm.rings = 1
	_cone.mesh = cm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	_cone.material_override = m
	_cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_eye.add_child(_cone)
	_paint(CALM)
	_reach()


func works() -> bool:
	return _on and not dead and _stun <= 0.0


func set_power(yes: bool) -> void:
	_on = yes
	_show()


func emp(sec: float) -> void:
	stun(sec)


func stun(sec: float) -> void:
	_stun = maxf(_stun, sec)
	_show()


func is_alive() -> bool:
	return not dead


func _physics_process(delta: float) -> void:
	if _stun > 0.0:
		_stun -= delta
		if _stun <= 0.0:
			_show()
	if not works() or level == null or level.preview:
		if amount > 0.0:
			_forget()
		return
	_look -= delta
	if _look <= 0.0:
		_watch(0.1 - _look)
		_look = 0.1
	var want := Vector2(0.0, deg_to_rad(-val(row, "tilt")))
	if is_instance_valid(_at) or _hold > 0.0:
		_hold -= delta
		if is_instance_valid(_at):                      # keeps its eye on whoever it sees, as far as it turns
			var to := global_basis.inverse() * (_at.global_position + Vector3.UP - global_position)
			var most := deg_to_rad(val(row, "sweep") + 12.0)
			want = Vector2(clampf(atan2(-to.x, -to.z), -most, most), clampf(atan2(to.y, Vector2(to.x, to.z).length()), -1.2, 0.3))
			_arm.rotation.y = move_toward(_arm.rotation.y, want.x, delta * (0.55 if amount < 1.0 else 2.2))
			_eye.rotation.x = move_toward(_eye.rotation.x, want.y, delta * 0.8)
	else:
		_t += delta
		want.x = clampf(sin(_t * TAU / maxf(val(row, "period"), 0.5)) * 1.3, -1.0, 1.0) * deg_to_rad(val(row, "sweep"))
		_arm.rotation.y = move_toward(_arm.rotation.y, want.x, delta * 1.6)
		_eye.rotation.x = move_toward(_eye.rotation.x, want.y, delta * 1.6)


## Does it see this one? In its light, with nothing between them.
func sees(p: Node3D) -> bool:
	if p.get("dead") == true or p is ForgePlayer and (p as ForgePlayer).kit.hides_player():
		return false
	var mid := p.global_position + Vector3.UP * (0.6 if Stealth.low(p) else 1.1)
	var to := mid - _eye.global_position
	if to.length() > val(row, "range") or rad_to_deg((-_eye.global_basis.z).angle_to(to)) > val(row, "fov") * 0.5:
		return false
	if level and level.weather and _eye.global_position.distance_to(mid) > val(row, "range") * level.weather.sees(global_position, p.global_position):
		return false
	return Combat.line_clear(get_world_3d().direct_space_state, _eye.global_position, mid, [p, self])


func _watch(sec: float) -> void:
	_at = null
	for p: Node3D in get_tree().get_nodes_in_group("player"):
		if sees(p):
			_at = p
	if _at == null:
		amount = maxf(amount - sec * 0.45, 0.0) if _hold <= 0.0 else amount
		level.stealth.lost_sight(self, amount if amount < 1.0 else 0.0)
		_paint(CALM.lerp(WARY, clampf(amount * 2.0, 0.0, 1.0)) if amount < 1.0 else FOUND)
		_reach()
		return
	var was := amount
	amount = minf(amount + sec / maxf(val(row, "time") * Difficulty.of("foe_notice"), 0.1), 1.0)
	if was <= 0.0:
		Sfx.play_at("beep", global_position, 0.0, 30.0)
	if amount >= 1.0:
		_call -= sec
		if was < 1.0:
			_call = 0.0
			level.stealth.found_out(self, _at)
			level.wires.turn(str(row.get("wire", "")), true)
			Sfx.play_at("enemy_alert", global_position, 2.0)
		if _call <= 0.0:
			_call = 1.5
			level.stealth.ring(_at.global_position)
		_hold = 4.0
	else:
		level.stealth.watching(self, _at, amount)
	_paint(CALM.lerp(WARY, clampf(amount * 2.5, 0.0, 1.0)) if amount < 1.0 else FOUND)
	_reach()


func _forget() -> void:
	amount = 0.0
	_at = null
	_hold = 0.0
	level.stealth.lost_sight(self, 0.0)


func take_damage(info: Dictionary) -> Dictionary:
	if dead:
		return {}
	Fx.sparks(self, info.get("point", global_position), -(info.get("dir", Vector3.FORWARD) as Vector3))
	var amt := float(info.get("amount", 0.0))
	hp -= amt
	Sfx.play_at("hit_metal", global_position)
	if hp <= 0.0:
		_break()
		Sfx.play_at("robot_die", global_position, -6.0)
		Fx.burst(self, global_position, Vector3.DOWN, Color(1.0, 0.8, 0.4), 16, 4.0)
	return {"dealt": amt, "killed": dead}


func _break() -> void:
	dead = true
	_show()
	_eye.rotation.x = -1.2                 # hangs its head
	_arm.rotation.z = 0.2


func save_state() -> Dictionary:
	return {"dead": true} if dead else {}


func load_state(_d: Dictionary) -> void:
	_break()


# ------------------------------------------------------------------ what it looks like

func _show() -> void:
	if _beam == null:
		return
	var yes := works()
	_beam.visible = yes
	_cone.visible = yes
	_lamp.emission_enabled = yes
	_lamp.albedo_color = CALM if yes else Color("#2a2d30")


func _paint(c: Color) -> void:
	if _lamp.emission == c and _beam.light_color == c:
		return
	_lamp.emission = c
	_lamp.albedo_color = c
	_beam.light_color = c
	(_cone.material_override as StandardMaterial3D).albedo_color = Color(c, 0.026)


## The light in the air ends where the light on the floor is.
func _reach() -> void:
	var far := val(row, "range")
	var hit := Combat.ray(get_world_3d().direct_space_state, _eye.global_position, _eye.global_position - _eye.global_basis.z * far, [self], Layers.WORLD) if is_inside_tree() else {}
	var beam := far if hit.is_empty() else maxf(_eye.global_position.distance_to(hit.position) * 1.06, 0.5)
	var wide := tan(deg_to_rad(val(row, "fov") * 0.5)) * beam
	_cone.transform = Transform3D(Basis(Vector3.RIGHT, PI / 2.0) * Basis.from_scale(Vector3(wide, beam, wide)), Vector3(0, 0, -beam * 0.5))


## Its bracket and its turning head, the pivot of which it returns; "Eye" in that is what looks.
static func model(on: Node3D, p: Dictionary, d: LevelData, lamp: Material) -> Node3D:
	var dark := Elevator._metal(Color("#2b2f38"))
	var pale := Elevator._metal(Color("#c9cdd6"))
	var pos := GrapplePoint.at(p)
	var yaw := float(p.get("yaw", 0.0))
	var spot := place(d, pos, yaw) if d else {"wall": true, "yaw": yaw}
	if spot.wall:                              # a bracket to the wall, wherever it looks
		var back := Basis(Vector3.UP, deg_to_rad(float(spot.yaw) - yaw))
		var b := Elevator._box(on, Vector3(0.09, 0.09, 0.3), back * Vector3(0, 0.2, 0.16), dark)
		b.basis = back
		var plate := Elevator._box(on, Vector3(0.26, 0.34, 0.05), back * Vector3(0, 0.2, 0.28), dark)
		plate.basis = back
	else:                                      # or a pole to the ceiling
		var up := maxf((floorf(pos.y / LevelData.STOREY) + 1.0) * LevelData.STOREY - 0.25 - pos.y, 0.35)
		Elevator._box(on, Vector3(0.08, up, 0.08), Vector3(0, up * 0.5 + 0.1, 0), dark)
	var arm := Node3D.new()
	on.add_child(arm)
	Elevator._box(arm, Vector3(0.12, 0.16, 0.12), Vector3(0, 0.12, 0), dark)
	var eye := Node3D.new()
	eye.name = "Eye"
	eye.rotation.x = deg_to_rad(-val(p, "tilt"))
	arm.add_child(eye)
	Elevator._box(eye, Vector3(0.24, 0.2, 0.46), Vector3(0, 0, 0.06), pale)
	Elevator._box(eye, Vector3(0.28, 0.03, 0.54), Vector3(0, 0.12, 0.02), dark)
	Elevator._box(eye, Vector3(0.18, 0.15, 0.06), Vector3(0, 0, -0.19), dark)
	Switch._ball(eye, 0.062, Vector3(0, 0, -0.215), lamp)
	Elevator._box(eye, Vector3(0.045, 0.045, 0.02), Vector3(0.08, 0.05, 0.3), lamp)
	return arm


## One to look at in the editor, with what it sees drawn on the floor.
static func stand_in(p: Dictionary, d: LevelData = null, sight := true) -> Node3D:
	var root := Node3D.new()
	model(root, p, d, Elevator._lamp(CALM, 2.0))
	if not sight:
		return root
	var fan := MeshInstance3D.new()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var half := deg_to_rad(val(p, "fov") * 0.5 + val(p, "sweep"))
	var far := val(p, "range")
	var high := GrapplePoint.at(p).y - floorf(GrapplePoint.at(p).y / LevelData.STOREY) * LevelData.STOREY if p.has("pos") else 3.0
	for i in 16:
		for a: Variant in [null, half - half * 2.0 * i / 16.0, half - half * 2.0 * (i + 1) / 16.0]:
			st.add_vertex(Vector3(0, 0.12 - high, 0) + (Vector3.ZERO if a == null else Vector3(-sin(a), 0, -cos(a)) * sqrt(maxf(far * far - high * high, 1.0))))
	fan.mesh = st.commit()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(CALM, 0.13)
	fan.material_override = m
	fan.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fan.set_meta("plain", true)
	root.add_child(fan)
	return root
