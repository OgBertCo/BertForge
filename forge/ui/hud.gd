class_name HUD
extends CanvasLayer
## The in-game HUD (BERT-FORGE §13.1): portrait + health / armour / gauge / meter, ammo per hand
## and loadout, ability slots 1-5, crosshair that opens with spread, hit markers, damage
## direction arcs, interact prompt, objectives and timer, boss bars, toasts, subtitles, the
## story lead line, hub money / clock / needs, a minimap and the end screen.
## Static helpers (HUD.toast, HUD.boss, ...) reach whichever HUD is current.

const MAX_TOASTS := 6

static var current: HUD

var player: ForgePlayer
var mode := "mission"          # mission | arena | hub
var root: Control
var _hp: ProgressBar
var _armor: ProgressBar
var _gauge: ProgressBar
var _meter: ProgressBar
var _xp: Label
var _portrait: ColorRect
var _face: Label
var _ammo: Label
var _reserve: Label
var _loadout: Label
var _slots: AbilitySlots
var _cross: Crosshair
var _prompt: Label
var _objectives: VBoxContainer
var _timer: Label
var _lead: Label
var _bosses: VBoxContainer
var _toasts: VBoxContainer
var _subtitle: Label
var _sub_t := 0.0
var _vignette: ColorRect
var _flash: ColorRect
var _overlay: Overlay
var _friends: Friends
var _breath: ProgressBar
var _hub_info: Label
var _minimap: Minimap
var _end: Control
var _boss_rows := {}
var extra: Control              # game modes add their own widgets here (scoreboards...)
var timer_value := -1.0


func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS


func _ready() -> void:
	current = self
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = UiKit.theme()
	add_child(root)
	_vignette = _full_rect(Color(0.8, 0.0, 0.05, 0.0))
	_flash = _full_rect(Color(1, 1, 1, 0))
	_overlay = Overlay.new()
	_overlay.hud = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_overlay)
	_cross = Crosshair.new()
	_cross.hud = self
	_cross.set_anchors_preset(Control.PRESET_CENTER)
	_cross.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_cross)
	_build_vitals()
	_build_ammo()
	_slots = AbilitySlots.new()
	_slots.hud = self
	_slots.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_slots.position = Vector2(-170, -84)
	_slots.size = Vector2(340, 70)
	_slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_slots)
	_prompt = _label_at(Control.PRESET_CENTER, Vector2(-300, 60), Vector2(600, 30), 20, UiKit.TEXT)
	_prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle = _label_at(Control.PRESET_CENTER_BOTTOM, Vector2(-500, -170), Vector2(1000, 60), 20, UiKit.TEXT)
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_subtitle.add_theme_constant_override("outline_size", 6)
	var tl := UiKit.vbox(4)
	tl.position = Vector2(20, 18)
	root.add_child(tl)
	_timer = UiKit.label("", 26, UiKit.GOLD)
	tl.add_child(_timer)
	_objectives = UiKit.vbox(2)
	tl.add_child(_objectives)
	_lead = UiKit.label("", 16, UiKit.GOLD)
	tl.add_child(_lead)
	_bosses = UiKit.vbox(4)
	_bosses.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_bosses.position = Vector2(-260, 16)
	_bosses.custom_minimum_size = Vector2(520, 0)
	root.add_child(_bosses)
	_toasts = UiKit.vbox(4)
	_toasts.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_toasts.position = Vector2(-430, 240)
	_toasts.custom_minimum_size = Vector2(410, 0)
	_toasts.alignment = BoxContainer.ALIGNMENT_BEGIN
	root.add_child(_toasts)
	_hub_info = _label_at(Control.PRESET_TOP_RIGHT, Vector2(-330, 16), Vector2(310, 120), 17, UiKit.TEXT)
	_hub_info.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_minimap = Minimap.new()
	_minimap.hud = self
	_minimap.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	_minimap.position = Vector2(-206, 16)
	_minimap.size = Vector2(190, 190)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap.clip_contents = true
	root.add_child(_minimap)
	extra = Control.new()
	extra.set_anchors_preset(Control.PRESET_FULL_RECT)
	extra.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(extra)
	Sfx.subtitle_requested.connect(subtitle)
	Game.settings_changed.connect(_fit)
	_fit()
	Story.notice.connect(_on_notice)     # a method, not a loose func: it goes when this HUD goes
	_apply_mode()


## The player's HUD and subtitle size. A scaled layer covers more or less than the screen, so its root
## is made to fit again.
func _fit() -> void:
	var k := float(Game.settings.hud_scale)
	scale = Vector2.ONE * k
	root.anchor_right = 1.0 / k
	root.anchor_bottom = 1.0 / k
	_subtitle.add_theme_font_size_override("font_size", roundi(20.0 * float(Game.settings.text_scale)))


func _exit_tree() -> void:
	if current == self:
		current = null


func _full_rect(c: Color) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(r)
	return r


func _label_at(preset: int, pos: Vector2, sz: Vector2, font: int, col: Color) -> Label:
	var l := UiKit.label("", font, col)
	l.set_anchors_preset(preset)
	l.position = pos
	l.size = sz
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(l)
	return l


func _build_vitals() -> void:
	var box := UiKit.hbox(10)
	box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	box.position = Vector2(20, -128)
	root.add_child(box)
	_portrait = ColorRect.new()
	_portrait.custom_minimum_size = Vector2(96, 96)
	box.add_child(_portrait)
	_face = UiKit.label("", 40, Color(0, 0, 0, 0.6))
	_face.set_anchors_preset(Control.PRESET_FULL_RECT)
	_face.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_face.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_portrait.add_child(_face)
	_friends = Friends.new()
	_friends.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_friends.position = Vector2(20, -140)
	_friends.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_friends)
	var bars := UiKit.vbox(5)
	box.add_child(bars)
	_hp = UiKit.bar(UiKit.DANGER, 260, 16)
	bars.add_child(_hp)
	_armor = UiKit.bar(Color(0.35, 0.6, 1.0), 260, 8)
	bars.add_child(_armor)
	_gauge = UiKit.bar(UiKit.ACCENT, 200, 8)
	bars.add_child(_gauge)
	_meter = UiKit.bar(UiKit.WARN, 200, 8)
	bars.add_child(_meter)
	_breath = UiKit.bar(Color(0.75, 0.93, 1.0), 200, 8)
	_breath.visible = false
	bars.add_child(_breath)
	_xp = UiKit.label("", 14, UiKit.GOLD)
	_xp.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_xp.add_theme_constant_override("outline_size", 4)
	_xp.visible = false
	bars.add_child(_xp)


func _build_ammo() -> void:
	var v := UiKit.vbox(0)
	v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	v.position = Vector2(-300, -120)
	v.custom_minimum_size = Vector2(280, 0)
	v.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(v)
	_ammo = UiKit.label("", 44, UiKit.TEXT)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_ammo)
	_reserve = UiKit.label("", 16, UiKit.DIM)
	_reserve.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_reserve)
	_loadout = UiKit.label("", 17, UiKit.ACCENT)
	_loadout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_loadout)


func bind(p: ForgePlayer) -> void:
	player = p
	if p == null:
		return
	_portrait.color = Color(p.profile.get("color", "#3de0ff"))
	_face.text = str(p.profile.get("name", "?")).substr(0, 1)
	p.hit_confirmed.connect(func(head: bool, killed: bool) -> void: _cross.hit(head, killed))
	p.damaged.connect(_on_damaged)
	_meter.visible = p.profile.has("meter")
	_apply_mode()


## The level and what this mission has earned so far. It lights up when that grows.
func experience(level: int, earned: int) -> void:
	_xp.visible = true
	_xp.text = "Level %d" % level + ("   +%d" % earned if earned > 0 else "")
	if earned > 0:
		_xp.modulate = Color(2, 2, 1.6)
		_xp.create_tween().set_ignore_time_scale(true).tween_property(_xp, "modulate", Color(1, 1, 1, 0.8), 0.8)


func set_mode(m: String) -> void:
	mode = m
	_apply_mode()


func _apply_mode() -> void:
	if _hub_info == null:
		return
	var combat := mode != "hub"
	for n in [_hp, _armor, _gauge, _ammo, _reserve, _loadout, _slots, _cross, _portrait]:
		(n as CanvasItem).visible = combat and player != null
	if player and not player.profile.has("meter"):
		_meter.visible = false
	elif not combat:
		_meter.visible = false
	_hub_info.visible = mode == "hub"
	_minimap.visible = mode == "mission" and player != null


func _on_damaged(amount: float, from: Vector3) -> void:
	if player == null:
		return
	var to := from - player.global_position
	var local := player.global_basis.inverse() * to
	_overlay.arcs.append({"a": atan2(local.x, -local.z), "t": 1.0})
	_vignette.color.a = minf(_vignette.color.a + amount / 60.0, 0.55)


# ------------------------------------------------------------------ static API

static func toast(text: String, color := UiKit.TEXT, time := 3.5) -> void:
	if current:
		current._toast(text, color, time)


static func subtitle_line(text: String, time := 3.0) -> void:
	if current:
		current.subtitle(text, time)


## Shows / updates a boss bar. ratio < 0 removes it. `marks`: where on it something happens (a boss's phases).
static func boss(who: Node, label: String, ratio: float, color := UiKit.DANGER, marks := []) -> void:
	if current:
		current._boss(who, label, ratio, color, marks)


static func set_objectives(lines: Array) -> void:
	if current:
		current._set_objectives(lines)


func _on_notice(text: String, color: Color) -> void:
	_toast(text, color, 3.5)


func _toast(text: String, color: Color, time: float) -> void:
	var l := UiKit.label(Keys.fill(text), 17, color)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	l.add_theme_constant_override("outline_size", 5)
	_toasts.add_child(l)
	var tw := l.create_tween().set_ignore_time_scale(true)
	tw.tween_interval(time)
	tw.tween_property(l, "modulate:a", 0.0, 0.6)
	tw.tween_callback(l.queue_free)
	while _toasts.get_child_count() > MAX_TOASTS:
		var old := _toasts.get_child(0)
		_toasts.remove_child(old)
		old.queue_free()


func subtitle(text: String, time := 3.0) -> void:
	_subtitle.text = Keys.fill(text)
	_sub_t = time


func _boss(who: Node, label: String, ratio: float, color: Color, marks: Array) -> void:
	var key := who.get_instance_id() if who else 0
	if ratio < 0.0:
		if _boss_rows.has(key):
			(_boss_rows[key] as Control).queue_free()
			_boss_rows.erase(key)
		return
	if not _boss_rows.has(key):
		var v := UiKit.vbox(2)
		var l := UiKit.label(label, 18)
		l.name = "Name"
		v.add_child(l)
		var b := UiKit.bar(color, 520, 14)
		b.name = "Bar"
		v.add_child(b)
		for m: float in marks:
			var tick := ColorRect.new()
			tick.color = Color(1, 1, 1, 0.75)
			tick.anchor_left = m
			tick.anchor_right = m
			tick.anchor_bottom = 1.0
			tick.offset_left = -1.0
			tick.offset_right = 1.0
			tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
			b.add_child(tick)
		_bosses.add_child(v)
		_boss_rows[key] = v
	var row: Control = _boss_rows[key]
	var bar: ProgressBar = row.get_node("Bar")
	bar.value = ratio * 100.0
	(bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = color
	(row.get_node("Name") as Label).text = label
	(row.get_node("Name") as Label).add_theme_color_override("font_color", color.lightened(0.3))


func _set_objectives(lines: Array) -> void:
	for c in _objectives.get_children():
		c.queue_free()
	for l in lines:
		var d: Dictionary = l if l is Dictionary else {"text": str(l)}
		var col := UiKit.OK if d.get("done", false) else (UiKit.DANGER if d.get("failed", false) else (UiKit.DIM if d.get("optional", false) else UiKit.TEXT))
		var prefix := "[x] " if d.get("done", false) else ("[!] " if d.get("failed", false) else "[ ] ")
		var lab := UiKit.label(prefix + Keys.fill(str(d.get("text", ""))), 17, col)
		lab.add_theme_color_override("font_outline_color", Color(0, 0, 0))
		lab.add_theme_constant_override("outline_size", 5)
		_objectives.add_child(lab)


# ------------------------------------------------------------------ end screen

func end_screen(title_text: String, sub: String, success: bool, buttons: Array) -> void:
	if _end:
		_end.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_end = Control.new()
	_end.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(_end)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end.add_child(dim)
	var c := CenterContainer.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	_end.add_child(c)
	var p := UiKit.panel(Vector2(520, 0))
	c.add_child(p)
	var v := UiKit.vbox(10)
	p.add_child(v)
	v.add_child(UiKit.label(title_text, 40, UiKit.OK if success else UiKit.DANGER))
	var s := UiKit.label(sub, 18, UiKit.TEXT)
	s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(s)
	for b in buttons:
		v.add_child(UiKit.button(str(b[0]), b[1]))
	MenuNav.add(_end, false, 0.7)      # not right under a thumb that's still jumping


func hide_end_screen() -> void:
	if _end:
		_end.queue_free()
		_end = null


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	_sub_t -= real
	_subtitle.visible = _sub_t > 0.0
	_vignette.color.a = maxf(_vignette.color.a - real * 0.8, 0.0)
	_lead.text = ("> " + Keys.fill(Story.lead())) if Story.lead() != "" and mode != "arena" else ""
	if mode == "hub":
		var n := Life.needs
		_hub_info.text = "%s\nMoney  %d\nHunger %d  Energy %d  Mood %d" % [Life.time_string(), Life.money, int(n.hunger), int(n.energy), int(n.mood)]
		if not Life.party.is_empty():
			_hub_info.text += "\nWith you: " + ", ".join(Life.party.map(Party.name_of))
	if timer_value >= 0.0:
		_timer.text = "%d:%02d" % [int(timer_value) / 60, int(timer_value) % 60]
	else:
		_timer.text = ""
	if player == null or not is_instance_valid(player):
		return
	var p := player
	_hp.value = 100.0 * p.hp / p.max_hp
	_armor.value = p.armor
	_armor.visible = p.armor > 0.0 and mode != "hub"
	_gauge.max_value = p.gauge_max
	_gauge.value = p.gauge
	_meter.value = p.meter
	_breath.visible = p.swim.breath_max > 0.0 and p.swim.breath < p.swim.breath_max - 0.05
	_breath.value = 100.0 * p.swim.breath / maxf(p.swim.breath_max, 0.1)
	_breath.modulate = Color(1.0, 0.4, 0.4) if p.swim.breath < 5.0 and fmod(Time.get_ticks_msec() * 0.001, 0.5) < 0.25 else Color.WHITE
	var hurt := 1.0 - p.hp / p.max_hp
	_portrait.color = Color(p.profile.get("color", "#3de0ff")).lerp(Color(0.6, 0.05, 0.05), hurt * 0.7)
	_flash.color.a = clampf(p.flash_t, 0.0, 1.0)
	var w := p.weapons
	if w:
		var d := w.wr()
		if w.is_melee():
			_ammo.text = ""
			_reserve.text = ""
		elif w.left != "":
			_ammo.text = "%d | %d" % [w.mag("l"), w.mag("r")]
			_reserve.text = "%d   %d" % [w.reserve_for("l"), w.reserve_for("r")]
		else:
			_ammo.text = "%d" % w.mag("r") if int(d.get("mag", 0)) > 0 else ""
			_reserve.text = "/ %d %s" % [w.reserve_for("r"), d.get("ammo", "")] if int(d.get("mag", 0)) > 0 else ""
		_loadout.text = w.loadout_name() + ("   RELOADING" if w.reloading() else "")
	_prompt.text = Keys.prompt("interact", p.focus_prompt) if not ModalPanel.any_open() else ""
	_cross.queue_redraw()
	_slots.queue_redraw()
	_overlay.queue_redraw()
	_friends.queue_redraw()
	_minimap.queue_redraw()


# ------------------------------------------------------------------ widgets

class Crosshair:
	extends Control
	var hud: HUD
	var _hit := 0.0
	var _kill := false
	var _head := false

	func hit(head: bool, killed: bool) -> void:
		_hit = 1.0
		_kill = killed
		_head = head

	func _draw() -> void:
		var p := hud.player
		if p == null or p.dead:
			return
		_hit = maxf(_hit - 0.04, 0.0)
		var col := Color(Color(str(Game.settings.crosshair)), 0.9)
		var gap := 6.0
		var melee := p.weapons and p.weapons.is_melee()
		if p.weapons and not melee:
			var sp := p.weapons.spread_now(p.weapons.wr())
			gap = 4.0 + sp * 3.2
		if melee:
			draw_circle(Vector2.ZERO, 3.0, col)
		else:
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(d * gap, d * (gap + 9.0), Color(0, 0, 0, 0.6), 4.0)
				draw_line(d * gap, d * (gap + 9.0), col, 2.0)
			draw_rect(Rect2(-1, -1, 2, 2), col)
		if _hit > 0.0:
			var hc := Color(1, 0.2, 0.2, _hit) if _kill else (Color(1, 0.85, 0.2, _hit) if _head else Color(1, 1, 1, _hit))
			var s := 10.0 + (1.0 - _hit) * 4.0
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(d * 5.0, d * s, hc, 2.5)
		var ch := p.charge_ratio()
		if ch > 0.0:
			draw_rect(Rect2(-40, 26, 80, 6), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-40, 26, 80 * ch, 6), UiKit.GOLD)
		if p.weapons and p.weapons.melee.phase == "charging":
			var mc: float = p.weapons.melee.charge
			draw_rect(Rect2(-40, 34, 80, 6), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-40, 34, 80 * mc, 6), UiKit.ACCENT2)

	func _process(_d: float) -> void:
		queue_redraw()


class AbilitySlots:
	extends Control
	var hud: HUD
	const S := 60.0

	func _draw() -> void:
		var p := hud.player
		if p == null:
			return
		var drawn := AbilityIcon.is_drawn(p.profile)
		for i in 5:
			_slot(p, i, Rect2(i * 68, 0, S, S), drawn)

	func _slot(p: ForgePlayer, i: int, r: Rect2, drawn: bool) -> void:
		var font := get_theme_default_font()
		var inf: Dictionary = p.kit.info(i)
		if inf.is_empty():
			AbilityIcon.card(self, r, Color.WHITE, drawn, true)
			_text(font, r.position + Vector2(6, 16), Keys.short("ability_%d" % (i + 1)), 12, Color(1, 1, 1, 0.4))
			return
		var id: String = p.kit.slots[i].row.get("key", "")
		var row: Dictionary = Registry.ability(id)
		var col := Color(row.get("color", "#3de0ff"))
		var ready: bool = inf.get("ready", false)
		var fill: float = clampf(inf.get("fill", 1.0), 0.0, 1.0)
		var passive: bool = inf.get("passive", false)
		AbilityIcon.card(self, r, col, drawn)
		var icon := AbilityIcon.texture(id, drawn)
		var at := r.grow(-5 if drawn else -6)
		if icon == null:
			var glyph: String = row.get("glyph", str(inf.get("name", "?")).substr(0, 2))
			draw_string(font, r.position + Vector2(0, 40), glyph, HORIZONTAL_ALIGNMENT_CENTER, S, 22, AbilityIcon.INK if drawn else Color(col, 1.0 if ready else 0.5))
		elif passive and fill < 1.0:
			# pale until it's ready, and the colour rises up it as it charges
			draw_texture_rect(icon, at, false, Color(0.6, 0.6, 0.65, 0.35))
			var ts := icon.get_size()
			draw_texture_rect_region(icon, Rect2(at.position + Vector2(0, at.size.y * (1.0 - fill)), Vector2(at.size.x, at.size.y * fill)),
				Rect2(0, ts.y * (1.0 - fill), ts.x, ts.y * fill))
		else:
			draw_texture_rect(icon, at, false, Color(1, 1, 1, 1.0 if ready or passive else 0.6))
		if fill < 1.0 and not passive:
			_sweep(r.grow(-2), 1.0 - fill, Color(AbilityIcon.INK, 0.62) if drawn else Color(0, 0, 0, 0.62))
			var left := float(inf.get("cooldown", 0.0))
			if left > 0.0:
				var txt := str(ceili(left))
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				_text(font, r.get_center() + Vector2(-tw * 0.5, 9), txt, 24, Color.WHITE)
		if inf.get("on", false) or inf.get("active", false):
			_frame(r.grow(2), UiKit.ACCENT if not drawn else col, 4)
		elif passive and ready and not drawn:
			_frame(r, UiKit.GOLD, 2)
		if int(inf.get("stacks", 0)) > 0:
			var st := "x%d" % int(inf.stacks)
			_text(font, r.end - Vector2(font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 5, 6), st, 16, UiKit.GOLD)
		if str(inf.get("label", "")) != "":
			draw_string(font, r.position + Vector2(0, 74), str(inf.label), HORIZONTAL_ALIGNMENT_CENTER, S, 11, UiKit.DIM)
		_text(font, r.position + Vector2(6, 16), Keys.short("ability_%d" % (i + 1)), 12, Color.WHITE)

	func _text(font: Font, at: Vector2, t: String, px: int, c: Color) -> void:
		draw_string_outline(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 5, Color(0, 0, 0, 0.85 * c.a))
		draw_string(font, at, t, HORIZONTAL_ALIGNMENT_LEFT, -1, px, c)

	func _frame(r: Rect2, c: Color, w: int) -> void:
		var b := StyleBoxFlat.new()
		b.draw_center = false
		b.border_color = c
		b.set_border_width_all(w)
		b.set_corner_radius_all(7)
		draw_style_box(b, r)

	## What's still cooling, as a shadow running out clockwise from the top.
	func _sweep(r: Rect2, frac: float, c: Color) -> void:
		var mid := r.get_center()
		var half := r.size * 0.5
		var pts := PackedVector2Array([mid])
		for i in 33:
			var a := -PI * 0.5 + TAU * (1.0 - frac) + TAU * frac * i / 32.0
			var d := Vector2(cos(a), sin(a))
			var t := minf(half.x / absf(d.x) if absf(d.x) > 0.001 else 1e9, half.y / absf(d.y) if absf(d.y) > 0.001 else 1e9)
			pts.append(mid + d * t)
		if frac > 0.01:
			draw_colored_polygon(pts, c)


## The companions, above the player's own bars: name, health, and what they're up to.
class Friends:
	extends Control
	const ROW := 34.0

	func _draw() -> void:
		if Party.current == null:
			return
		var font := get_theme_default_font()
		var y := -ROW * Party.current.members.size()
		for c in Party.current.members:
			var col := c.color() if not c.dead else UiKit.WARN
			var note := ""
			if c.dead:
				note = "down   %d" % ceili(c.down_t) if c.down_t > 0.0 else "needs help"
			elif c.waiting:
				note = "waiting"
			elif (c.brain as CompanionBrain).ordered != null:
				note = "on it"
			var text := c.display_name + ("   " + note if note != "" else "")
			draw_string_outline(font, Vector2(0, y + 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color.BLACK)
			draw_string(font, Vector2(0, y + 13), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			draw_rect(Rect2(0, y + 18, 150, 6), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(0, y + 18, 150.0 * clampf(c.hp / c.max_hp, 0.0, 1.0), 6), col)
			y += ROW


class Overlay:
	extends Control
	var hud: HUD
	var arcs: Array = []

	func _draw() -> void:
		var c := size * 0.5
		for i in range(arcs.size() - 1, -1, -1):
			var a: Dictionary = arcs[i]
			a.t = float(a.t) - 0.02
			if a.t <= 0.0:
				arcs.remove_at(i)
				continue
			var ang: float = a.a - PI / 2.0
			draw_arc(c, 120.0, ang - 0.35, ang + 0.35, 16, Color(1, 0.15, 0.15, a.t * 0.8), 8.0)
		var p := hud.player
		if p and p.reflex_on:
			var k := (1.0 - p.reflex_ts) / 0.7
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.9, 1.0, 0.06 * k), false, 30.0)


class Minimap:
	extends Control
	var hud: HUD
	const PX := 5.0

	func _draw() -> void:
		var p := hud.player
		if p == null or p.level == null:
			return
		var d := p.level.data
		var cell := LevelData.world_to_cell(p.global_position)
		var f := clampi(cell.z, 0, d.floors() - 1)
		draw_rect(Rect2(Vector2.ZERO, size), Color(0, 0, 0, 0.5))
		var c := size * 0.5
		var span := int(size.x / PX / 2.0) + 1
		for y in range(cell.y - span, cell.y + span):
			for x in range(cell.x - span, cell.x + span):
				if not d.inside(x, y, f):
					continue
				var ch := d.ch(x, y, f)
				var col: Color
				if ch == "#" or ch == "&":
					col = Color(0.75, 0.78, 0.85, 0.9)
				elif LevelData.is_door(ch):
					col = Color(0.9, 0.6, 0.2, 0.9)
				elif LevelData.is_water(ch):
					col = Color(0.2, 0.55, 0.85, 0.75) if ch == "/" else Color(0.4, 0.72, 0.85, 0.6)
				elif ch == "|":
					col = Color(0.95, 0.8, 0.3, 0.9)
				elif LevelData.is_void(ch):
					continue
				else:
					col = Color(0.25, 0.28, 0.35, 0.6)
				var pos := c + Vector2(x - cell.x, y - cell.y) * PX - Vector2(PX, PX) * 0.5
				if Rect2(Vector2.ZERO, size).has_point(pos):
					draw_rect(Rect2(pos, Vector2(PX, PX)), col)
		for e in p.get_tree().get_nodes_in_group("enemy"):
			var en := e as Node3D
			var ec := LevelData.world_to_cell(en.global_position)
			if ec.z != f:
				continue
			var rel := Vector2(en.global_position.x - p.global_position.x, en.global_position.z - p.global_position.z) / LevelData.CELL * PX
			if rel.length() < size.x * 0.5:
				var st: String = en.get("state")
				draw_circle(c + rel, 2.5, Color(1, 0.3, 0.3) if st == "chase" else (Color(1, 0.8, 0.3) if st == "search" else Color(0.7, 0.7, 0.7)))
		if Party.current:
			for m in Party.current.members:
				var mr := Vector2(m.global_position.x - p.global_position.x, m.global_position.z - p.global_position.z) / LevelData.CELL * PX
				if mr.length() < size.x * 0.5:
					draw_circle(c + mr, 2.5, UiKit.WARN if m.dead else Color(0.4, 1.0, 0.5))
		var fwd := -p.global_basis.z
		var tip := Vector2(fwd.x, fwd.z).normalized() * 7.0
		draw_line(c, c + tip, UiKit.ACCENT, 2.0)
		draw_circle(c, 3.0, UiKit.ACCENT)
		draw_rect(Rect2(Vector2.ZERO, size), Color(1, 1, 1, 0.2), false, 1.0)
