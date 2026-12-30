class_name Pickup
extends Area3D
## Health, armour, ammo, keycards, collectibles, weapons and life-sim items lying in the level.
## Anyone with give_pickup(kind, id, amount) -> bool can take it (players and arena bots).

signal taken(by: Node, pickup: Pickup)

var kind := "health"           # health | armor | ammo | key | collectible | weapon | item
var id := ""                   # ammo type, key colour, weapon key, item id
var amount := 25.0
var respawn := 0.0             # seconds; 0 = once
var rounds := -1               # in a gun that somebody has put down: what's left in it
var left_by: Node              # and who that was: they don't take it again until they've stepped away
var model_root: Node3D
var _t := 0.0
var _away := 0.0
var _rests := false             # nobody is near enough to see it (PickupMap)
var _glow: OmniLight3D

const COLORS := {"health": Color(1, 0.3, 0.3), "armor": Color(0.3, 0.6, 1), "ammo": Color(0.9, 0.8, 0.35),
	"key": Color(1, 1, 1), "collectible": Color(1, 0.85, 0.2), "weapon": Color(0.8, 0.9, 1), "item": Color(0.6, 1, 0.7)}

const SOUNDS := {"health": "pickup_health", "armor": "pickup_armor", "ammo": "pickup_ammo", "weapon": "pickup_gun", "key": "pickup_key", "collectible": "pickup_find", "item": "pickup_item"}


func _ready() -> void:
	add_to_group("pickup")
	collision_layer = Layers.INTERACT
	collision_mask = Layers.PLAYER | Layers.ACTOR
	monitoring = true
	var cs := CollisionShape3D.new()
	var sp := SphereShape3D.new()
	sp.radius = 0.9
	cs.shape = sp
	cs.position.y = 0.6
	add_child(cs)
	model_root = Node3D.new()
	model_root.position.y = 0.55
	add_child(model_root)
	_build_model()
	Still.make(model_root)
	body_entered.connect(_on_body)
	body_exited.connect(func(b: Node) -> void:
		if b == left_by:
			left_by = null)
	_tell_level.call_deferred()              # it may be put in its place only after this


func _tell_level() -> void:
	var lv := get_tree().get_first_node_in_group("level") as GridLevel if is_inside_tree() else null
	if lv and lv.pickups and not is_queued_for_deletion():
		lv.pickups.add(self)


func rest(on: bool) -> void:
	_rests = on
	model_root.visible = not on
	if _glow:
		_glow.visible = not on
	set_process(not on or _away > 0.0)


func _build_model() -> void:
	var col: Color = COLORS.get(kind, Color.WHITE)
	if kind == "key":
		col = Door.LOCK_COLORS.get(id, Color.WHITE)
	if kind == "weapon" or kind == "item" and Belt.is_aid(id):
		var w: Dictionary = Registry.weapon(id)
		if kind == "item":
			col = Palette.of("hp" if float(Belt.aid(id).get("hp", 0.0)) > 0.0 else "armor")
		elif Tiers.of(id) != "":
			col = Tiers.color(Tiers.of(id))
			_letter(Tiers.of(id), col)
		if AmericanoLook.active and AmericanoProp.has("gun_" + str(w.get("model", id))):
			var g := BodyUtil.weapon_model(w, 0.02)
			model_root.add_child(g)
			g.rotation.y = PI / 2.0
			g.position.y = 0.05
			_glow_base(col)
			return
		var path := Registry.vox("weapons", w.get("model", id))
		if FileAccess.file_exists(path):
			var vm := VoxModel.make(path, 0.02, null)
			vm.use_custom_origin = false
			model_root.add_child(vm)
			vm.rotation.y = PI / 2.0
			vm.position.y = -0.1
			_glow_base(col)
			return
	if kind == "item":
		var it: Dictionary = Registry.item(id)
		col = Color(it.get("color", "#9affb0"))
		var ip := Registry.vox("props", it.get("model", ""))
		if it.has("model") and FileAccess.file_exists(ip):
			model_root.add_child(VoxModel.make(ip, 0.04))
			_glow_base(col)
			return
	var mi := MeshInstance3D.new()
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.emission_enabled = true
	m.emission = col
	m.emission_energy_multiplier = 1.2
	match kind:
		"health":
			var a := BoxMesh.new()
			a.size = Vector3(0.5, 0.16, 0.16)
			mi.mesh = a
			var b := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.16, 0.5, 0.16)
			b.mesh = bm
			b.material_override = m
			model_root.add_child(b)
		"armor":
			var p := PrismMesh.new()
			p.size = Vector3(0.45, 0.5, 0.15)
			mi.mesh = p
		"ammo":
			var bx := BoxMesh.new()
			bx.size = Vector3(0.42, 0.26, 0.28) if id != "rockets" else Vector3(0.2, 0.2, 0.7)
			mi.mesh = bx
			m.emission_energy_multiplier = 0.3
		"key":
			var k := BoxMesh.new()
			k.size = Vector3(0.36, 0.24, 0.03)
			mi.mesh = k
			for s: float in [-1.0, 1.0]:
				if Emblem.KEYS.has(id):
					Emblem.plate(model_root, Emblem.KEYS[id], 0.085, Vector3(0, 0, s * 0.015), Vector3(0, 0, s), Color("#14161d"), false)
			Game.colors_changed.connect(func() -> void:
				m.albedo_color = Door.LOCK_COLORS.get(id, Color.WHITE)
				m.emission = m.albedo_color)
		"collectible":
			var s := SphereMesh.new()
			s.radius = 0.2
			s.height = 0.4
			s.radial_segments = 6
			s.rings = 3
			mi.mesh = s
		_:
			var d := BoxMesh.new()
			d.size = Vector3(0.3, 0.3, 0.3)
			mi.mesh = d
	mi.material_override = Fx.keep(m)
	model_root.add_child(mi)
	_glow_base(col)


## Its tier: a colour, and the letter for whoever can't go by that. One of a kind can be seen from further off.
func _letter(tier: String, col: Color) -> void:
	var best := tier == "sss"
	var l := Label3D.new()
	l.text = Tiers.letter(tier)
	l.font_size = 64
	l.pixel_size = 0.0036 if not best else 0.0048
	l.outline_size = 18
	l.modulate = col.lightened(0.25)
	l.outline_modulate = Color(0.05, 0.05, 0.08)
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.position.y = 0.52
	l.visibility_range_begin = 1.6
	l.visibility_range_end = 60.0 if best else 26.0
	model_root.add_child(l)
	if best:
		var beam := MeshInstance3D.new()
		var tube := CylinderMesh.new()
		tube.top_radius = 0.03
		tube.bottom_radius = 0.12
		tube.height = 2.6
		tube.cap_top = false
		tube.cap_bottom = false
		tube.radial_segments = 12
		beam.mesh = tube
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.albedo_color = Color(col, 0.2)
		m.distance_fade_mode = BaseMaterial3D.DISTANCE_FADE_PIXEL_ALPHA        # not in the face of whoever picks it up
		m.distance_fade_min_distance = 1.5
		m.distance_fade_max_distance = 5.0
		beam.material_override = Fx.keep(m)
		beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		beam.position.y = 0.6
		model_root.add_child(beam)


func _glow_base(col: Color) -> void:
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 0.6
	l.omni_range = 2.0
	l.position.y = 0.3
	add_child(l)
	_glow = l


func _process(delta: float) -> void:
	_t += delta
	model_root.rotation.y = _t * 1.6
	model_root.position.y = 0.55 + sin(_t * 2.4) * 0.08
	if _away > 0.0:
		_away -= delta
		if _away <= 0.0:
			_set_active(true)
			set_process(not _rests)
			Sfx.play_at("spawn", global_position)


## On several machines (§16.2): is there one of these for everybody together? In a match, yes. In a mission only of
## what there's only one of; health, ammunition and guns lie there for each player.
func shared() -> bool:
	return has_meta("key") and (ArenaMatch.current != null or kind in ["key", "collectible", "item"])


func _on_body(b: Node) -> void:
	if _away > 0.0 or not visible or is_queued_for_deletion():
		return
	if b == left_by or not b.has_method("give_pickup") or not PlayScene.mine(b):
		return
	if b.give_pickup(kind, id, amount, rounds) if rounds >= 0 else b.give_pickup(kind, id, amount):
		if PlayScene.here and PlayScene.here.online and shared():
			PlayScene.here.took(self, b)
		taken_away(b)


## With a full item bar (Belt): this, for what they have in hand.
func interact_prompt(p: ForgePlayer) -> String:
	var b := p.weapons.belt
	if b == null:
		return ""
	var gives := p.weapons.right if b.slots.has(p.weapons.right) else b.slots[b.at]
	return Lang.t("Take: %s   Leave: %s", [Tiers.title(id), Tiers.title(gives)])


func interact(p: ForgePlayer) -> void:
	if p.weapons.belt:
		p.weapons.belt.swap(self)


## An item can have a sound of its own: "sound" in its row.
func sound() -> String:
	return str(Registry.item(id).get("sound", SOUNDS.get(kind, "pickup"))) if kind in ["item", "collectible"] else str(SOUNDS.get(kind, "pickup"))


func taken_away(b: Node) -> void:
	taken.emit(b, self)
	Sfx.play_at(sound(), global_position)
	if kind == "weapon" and Tiers.rank(id) >= 3:
		Sfx.play_at("pickup_rare", global_position, -4.0)
	if respawn > 0.0:
		set_process(true)
		_away = respawn if not PlayScene.guest() or not shared() else respawn + 5.0        # the host says when it's back
		_set_active(false)
	else:
		queue_free()


func net_state() -> Dictionary:
	return {"away": true} if _away > 0.0 else {}


func net_load(d: Dictionary) -> void:
	if d.has("away") != (_away > 0.0):
		_away = respawn + 5.0 if d.has("away") else 0.0
		set_process(not _rests or _away > 0.0)
		_set_active(not d.has("away"))


## Worked by a switch (§10.11) it's only there while that is on.
func set_power(yes: bool) -> void:
	if _away <= 0.0:
		_set_active(yes)


func _set_active(on: bool) -> void:
	visible = on
	set_deferred("monitoring", on)
	if on:
		call_deferred("_recheck")


func _recheck() -> void:
	if not monitoring:
		await get_tree().physics_frame
	for b in get_overlapping_bodies():
		_on_body(b)
