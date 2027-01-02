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
var _ammo_box: Control
var _belt: BeltView
var _wheels: VehicleView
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
var _haze: ColorRect                # a few drinks too many (§4.15)
var _frost: ColorRect               # cold and heat (§7.15)
var _needs: NeedsView
var _cards: Emblem.Cards              # the keycards in their pocket
var _flash: ColorRect
var _overlay: Overlay
var _friends: Friends
var _breath: ProgressBar
var _hub_info: Label
var _minimap: Minimap
var _kind := "off"                 # what it shows (Minimap.kind)
var _bearings: BearingsView
var map: SeenMap                # what the player has seen of the level, null: no map here
var way: Wayfinder              # missions: where to go
var _end: Control
var _boss_rows := {}
var extra: Control              # game modes add their own widgets here (scoreboards...)
var timer_value := -1.0
var marks: Array = []          # what everybody may know of, over the picture and on the map (MarksView)
var rings: Array = []          # circles and ways to draw on the map (MapDraw.shapes): a closing ring
var watching: Node3D:           # whoever we look on at, out of the game ourselves (Spectator)
	set(n):
		watching = n
		_apply_mode()
var ended := ""                  # what the end screen says, "" while there is none
var wait_text := ""            # while the player can't do anything: "Back in 3"
var _points: Label
var _paid := 0.0               # how brightly the points still shine
var _wait: Label
var _banner: VBoxContainer
var _banner_t := 0.0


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
	_haze = _full_rect(Color.WHITE)               # under everything else: the numbers stay easy to read
	var swim := ShaderMaterial.new()
	swim.shader = preload("res://forge/shaders/tipsy.gdshader")
	_haze.material = swim
	_haze.visible = false
	_frost = _full_rect(Color.WHITE)
	var ice := ShaderMaterial.new()
	ice.shader = preload("res://forge/shaders/frost.gdshader")
	_frost.material = ice
	_frost.visible = false
	_vignette = _full_rect(Color(0.8, 0.0, 0.05, 0.0))
	_flash = _full_rect(Color(1, 1, 1, 0))
	_overlay = Overlay.new()
	_overlay.hud = self
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_overlay)
	var out_there := FrameView.new()
	out_there.hud = self
	root.add_child(out_there)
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
	root.add_child(_minimap)
	_bearings = BearingsView.new()
	_bearings.hud = self
	root.add_child(_bearings)
	var sneak := StealthView.new()
	sneak.hud = self
	root.add_child(sneak)
	var signs := MarksView.new()
	signs.hud = self
	root.add_child(signs)
	_banner = UiKit.vbox(0)
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.position = Vector2(-400, 150)
	_banner.custom_minimum_size = Vector2(800, 0)
	_banner.modulate.a = 0.0
	root.add_child(_banner)
	for px: int in [40, 19]:
		var l := UiKit.label("", px, UiKit.TEXT)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.add_theme_color_override("font_outline_color", Color.BLACK)
		l.add_theme_constant_override("outline_size", 8)
		_banner.add_child(l)
	_wait = _label_at(Control.PRESET_CENTER, Vector2(-300, 100), Vector2(600, 34), 24, UiKit.TEXT)
	_wait.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_wait.add_theme_color_override("font_outline_color", Color.BLACK)
	_wait.add_theme_constant_override("outline_size", 6)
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
	_show_map()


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
	if preset in [Control.PRESET_TOP_RIGHT, Control.PRESET_BOTTOM_RIGHT]:
		l.grow_horizontal = Control.GROW_DIRECTION_BEGIN       # longer words go inwards, not off the screen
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
	_hp = UiKit.bar(Palette.of("hp"), 260, 16)
	bars.add_child(_hp)
	_armor = UiKit.bar(Palette.of("armor"), 260, 8)
	bars.add_child(_armor)
	_gauge = UiKit.bar(UiKit.ACCENT, 200, 8)
	bars.add_child(_gauge)
	_meter = UiKit.bar(UiKit.WARN, 200, 8)
	bars.add_child(_meter)
	_breath = UiKit.bar(Color(0.75, 0.93, 1.0), 200, 8)
	_breath.visible = false
	bars.add_child(_breath)
	_needs = NeedsView.new()
	_needs.visible = false
	bars.add_child(_needs)
	bars.move_child(_needs, 0)
	_cards = Emblem.Cards.new()
	bars.add_child(_cards)
	bars.move_child(_cards, 0)
	Game.colors_changed.connect(_recolour)
	_xp = UiKit.label("", 14, UiKit.GOLD)
	_xp.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_xp.add_theme_constant_override("outline_size", 4)
	_xp.visible = false
	bars.add_child(_xp)
	_points = UiKit.label("", 20, UiKit.GOLD)
	_points.add_theme_color_override("font_outline_color", Color(0, 0, 0))
	_points.add_theme_constant_override("outline_size", 5)
	_points.visible = false
	bars.add_child(_points)


func _build_ammo() -> void:
	var v := UiKit.vbox(0)
	v.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	v.position = Vector2(-300, -120)
	v.custom_minimum_size = Vector2(280, 0)
	v.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	v.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(v)
	_ammo_box = v
	_belt = BeltView.new()
	_belt.hud = self
	_belt.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_belt.visible = false
	root.add_child(_belt)
	_wheels = VehicleView.new()
	_wheels.hud = self
	_wheels.visible = false
	root.add_child(_wheels)
	_ammo = UiKit.label("", 44, UiKit.TEXT)
	_ammo.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_ammo)
	_reserve = UiKit.label("", 16, UiKit.DIM)
	_reserve.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_reserve)
	_loadout = UiKit.label("", 17, UiKit.ACCENT)
	_loadout.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_child(_loadout)
	for l: Label in [_ammo, _reserve, _loadout]:
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
		l.add_theme_constant_override("outline_size", 5)


func bind(p: ForgePlayer) -> void:
	player = p
	if p == null:
		return
	_portrait.color = Color(p.profile.get("color", "#3de0ff"))
	_face.text = str(p.profile.get("name", "?")).substr(0, 1)
	p.hit_confirmed.connect(func(head: bool, killed: bool) -> void: _cross.hit(head, killed))
	p.damaged.connect(_on_damaged)
	p.earned.connect(func(_n: int) -> void: _paid = 1.0)
	_meter.visible = p.profile.has("meter")
	_apply_mode()


## Other colours were chosen while this was already up. What's drawn every time asks for them itself.
func _recolour() -> void:
	for r: Array in [[_hp, "hp"], [_armor, "armor"], [_gauge, "accent"], [_meter, "warn"]]:
		((r[0] as ProgressBar).get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Palette.of(r[1])
	for l: Label in [_xp, _points]:
		l.add_theme_color_override("font_color", UiKit.GOLD)
	_loadout.add_theme_color_override("font_color", UiKit.ACCENT)
	_cards.queue_redraw()


## The level and what this mission has earned so far. It lights up when that grows.
func experience(level: int, earned: int) -> void:
	_xp.visible = true
	_xp.text = Lang.t("Level %d", level) + ("   +%d" % earned if earned > 0 else "")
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
		(n as CanvasItem).visible = combat and player != null and watching == null
	_show_belt()
	if player and not player.profile.has("meter"):
		_meter.visible = false
	elif not combat:
		_meter.visible = false
	_hub_info.visible = mode == "hub"
	_show_map()


## The item bar, for whoever has one; the rounds go above it.
func _show_belt() -> void:
	var b: Belt = player.weapons.belt if is_instance_valid(player) and player.weapons else null
	_belt.visible = b != null and mode != "hub" and watching == null
	if b == null:
		return
	var w := BeltView.wide(b.slots.size())
	_belt.position = root.size + Vector2(-20 - w, -88)
	_belt.size = Vector2(w, 70)
	_ammo_box.offset_top = -216.0
	_ammo_box.offset_bottom = -96.0


## Gives the HUD something to draw a map from. `w`: the mission's Wayfinder, null in an arena.
func chart(m: SeenMap, w: Wayfinder = null) -> void:
	map = m
	way = w
	_show_map()


func _show_map() -> void:
	if _minimap == null:
		return
	var kind := Minimap.kind(map.data) if map else "off"
	_kind = kind
	_minimap.visible = mode != "hub" and player != null and kind != "off" and _on_a_floor()
	if map:
		map.whole = kind == "whole" or mode == "arena"
		if kind != "off" and is_instance_valid(map.level) and map.level.wide():        # painting a big one takes a while: now, not on the way
			for f in map.data.used():
				map.picture(f)
	_toasts.position.y = 240.0 if _minimap.visible else 20.0


## Out in space there's nothing for a small map to show, and then there is.
func _on_a_floor() -> bool:
	return Space.here == null or is_instance_valid(player) and player.ride.on == null and Space.on_deck(player.global_position)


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


## Large, in the middle, for a moment: a wave begins, a flag is home.
static func banner(big: String, small := "", color := UiKit.TEXT, time := 2.6) -> void:
	if current:
		current._show_banner(big, small, color, time)


static func subtitle_line(text: String, time := 3.0) -> void:
	if current:
		current.subtitle(text, time)


## Shows / updates a boss bar. ratio < 0 removes it. `ticks`: where on it something happens (a boss's phases).
static func boss(who: Node, label: String, ratio: float, color := UiKit.DANGER, ticks := []) -> void:
	if current:
		current._boss(who, label, ratio, color, ticks)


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


## Moves the subtitles up by so many pixels, for something that goes under them.
func _show_banner(big: String, small: String, color: Color, time: float) -> void:
	(_banner.get_child(0) as Label).text = Keys.fill(big)
	(_banner.get_child(0) as Label).add_theme_color_override("font_color", color.lightened(0.25))
	(_banner.get_child(1) as Label).text = Keys.fill(small)
	(_banner.get_child(1) as Label).visible = small != ""
	_banner_t = time


func lift_subtitles(px: float) -> void:
	_subtitle.offset_top = -170.0 - px
	_subtitle.offset_bottom = -110.0 - px


func subtitle(text: String, time := 3.0) -> void:
	_subtitle.text = Keys.fill(text)
	_sub_t = time


func _boss(who: Node, label: String, ratio: float, color: Color, ticks: Array) -> void:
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
		for m: float in ticks:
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
	(row.get_node("Name") as Label).text = Lang.t(label)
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

## `table`: something to show under the words. However much there is to say, the buttons stay in sight.
func end_screen(title_text: String, sub: String, success: bool, buttons: Array, table: Control = null) -> void:
	if _end:
		_end.queue_free()
	ended = title_text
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
	var told := UiKit.vbox(10)
	told.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if sub != "":
		var s := UiKit.label(sub, 18, UiKit.TEXT)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		told.add_child(s)
	if table:
		told.add_child(table)
	var scroll := FitScroll.new(p)
	scroll.add_child(told)
	v.add_child(scroll)
	for b in buttons:
		v.add_child(UiKit.button(str(b[0]), b[1]))
	MenuNav.add(_end, false, 0.7)      # not right under a thumb that's still jumping


func hide_end_screen() -> void:
	if _end:
		_end.queue_free()
		_end = null
		ended = ""


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	var real := Game.real_delta(delta)
	_sub_t -= real
	_subtitle.visible = _sub_t > 0.0
	_vignette.color.a = maxf(_vignette.color.a - real * 0.8, 0.0)
	_banner_t = maxf(_banner_t - real, 0.0)
	_banner.modulate.a = 0.0 if Cutscene.active() else clampf(_banner_t / 0.5, 0.0, 1.0)
	_wait.text = wait_text
	_lead.text = ("> " + Keys.fill(Story.lead())) if Story.lead() != "" and mode != "arena" else ""
	if mode == "hub":
		var n := Life.needs
		var sky := Weather.here(get_tree())
		var needs := [Lang.t("Hunger %d", int(n.hunger)), Lang.t("Energy %d", int(n.energy)), Lang.t("Mood %d", int(n.mood))]
		if n.has("thirst"):
			needs.insert(1, Lang.t("Thirst %d", int(n.thirst)))
		_hub_info.text = "%s%s\n%s\n%s" % [Life.time_string(), "   " + sky.label() if sky else "", Lang.t("Money  %d", Life.money), "  ".join(PackedStringArray(needs))]
		if not Life.party.is_empty():
			_hub_info.text += "\n" + Lang.t("With you: %s", ", ".join(Life.party.map(func(id: String) -> String: return Lang.t(Party.name_of(id)))))
	if timer_value >= 0.0:
		_timer.text = "%d:%02d" % [int(timer_value) / 60, int(timer_value) % 60]
	else:
		_timer.text = ""
	if player == null or not is_instance_valid(player):
		return
	var p := player
	_needs.follow(p, real)
	var drives := p.ride.drives()
	_ammo_box.visible = not drives and (not p.ride.on or p.ride.shoots())
	_wheels.follow(real, (96.0 if _belt.visible else 20.0) + (0.0 if drives else 124.0))
	_slots.visible = not p.ride.on is Exoframe
	_cross.modulate.a = 0.0 if drives and not p.ride.on is Exoframe else 1.0
	_cards.who = p
	_cards.look()
	var chill := p.survival.warmth if _needs.visible and p.survival.has("warmth") else 0.0
	_frost.visible = absf(chill) > 25.0
	if _frost.visible:
		var ice := _frost.material as ShaderMaterial
		ice.set_shader_parameter("cold", clampf((-chill - 25.0) / 75.0, 0.0, 1.0))
		ice.set_shader_parameter("heat", clampf((chill - 25.0) / 75.0, 0.0, 1.0))
		ice.set_shader_parameter("size", _frost.size)
	_haze.visible = p.tipsy.seen > 0.005
	if _haze.visible:
		p.tipsy.show_on(_haze.material as ShaderMaterial)
	_hp.value = 100.0 * p.hp / p.max_hp
	_armor.value = p.armor
	_armor.visible = p.armor > 0.0 and mode != "hub" and watching == null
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
		if w.belt or _belt.visible:
			_show_belt()
			_belt.queue_redraw()
		if w.is_melee():
			_ammo.text = ""
			_reserve.text = ""
		elif w.is_aid() and w.belt:
			_ammo.text = "x%d" % int(w.belt.count.get(w.right, 0))
			_reserve.text = Keys.fill(Lang.t("{key:fire} to use  ·  %s s", String.num(float(Belt.aid(w.right).get("time", 4.0)), 1)))
		elif w.left != "":
			_ammo.text = "%d | %d" % [w.mag("l"), w.mag("r")]
			_reserve.text = "%d   %d" % [w.reserve_for("l"), w.reserve_for("r")]
		else:
			_ammo.text = "%d" % w.mag("r") if int(d.get("mag", 0)) > 0 else ""
			_reserve.text = "/ %d %s" % [w.reserve_for("r"), Lang.c("ammo", str(d.get("ammo", "")))] if int(d.get("mag", 0)) > 0 else ""
		_loadout.text = w.loadout_name() + ("   " + Lang.t("RELOADING") if w.reloading() else "")
		_loadout.add_theme_color_override("font_color", Tiers.color(Tiers.of(w.right)).lightened(0.2) if Tiers.of(w.right) != "" else UiKit.ACCENT)
	_paid = maxf(_paid - real * 2.0, 0.0)
	_points.visible = BuySpot.open and mode == "mission"
	_points.text = Lang.n("%d point", "%d points", p.score) + ("   " + ", ".join(p.perks.values().map(func(r: Dictionary) -> String: return Lang.t(str(r.get("name", ""))))) if not p.perks.is_empty() else "")
	_points.modulate = Color.WHITE.lerp(Color(1.6, 1.6, 1.3), _paid)
	if p.down:
		_flash.color = Color(0.25, 0.0, 0.02, 0.32)
	else:
		_flash.color = Color(1, 1, 1, _flash.color.a)
	_prompt.text = Keys.prompt("interact", p.focus_prompt) if not ModalPanel.any_open() else ""
	_cross.queue_redraw()
	_slots.queue_redraw()
	_overlay.queue_redraw()
	_friends.queue_redraw()
	_minimap.queue_redraw()
	if Space.here and map and _minimap.visible != (_kind != "off" and _on_a_floor()):
		_show_map()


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
		var melee := p.weapons and (p.weapons.is_melee() or p.weapons.is_aid())
		if p.weapons and not melee:
			var sp := p.weapons.spread_now(p.weapons.wr())
			gap = 4.0 + sp * 3.2
		if p.ride.on is Exoframe:
			pass                                         # that has one of its own (FrameView)
		elif melee:
			draw_circle(Vector2.ZERO, 3.0, col)
		else:
			for d in [Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1), Vector2(0, -1)]:
				draw_line(d * gap, d * (gap + 9.0), Color(0, 0, 0, 0.6), 4.0)
				draw_line(d * gap, d * (gap + 9.0), col, 2.0)
			draw_rect(Rect2(-1, -1, 2, 2), col)
		if _hit > 0.0:
			var hc := Color(Palette.of("hit_kill") if _kill else Palette.of("hit_head") if _head else Color.WHITE, _hit)
			var s := (14.0 if _kill else 10.0) + (1.0 - _hit) * 4.0
			for d in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
				draw_line(d * 5.0, d * s, hc, 4.0 if _kill else 2.5)
		var ch := p.charge_ratio()
		if ch > 0.0:
			draw_rect(Rect2(-40, 26, 80, 6), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(-40, 26, 80 * ch, 6), UiKit.GOLD)
		if p.weapons and p.weapons.belt and p.weapons.belt.what != "":
			var b := p.weapons.belt
			var r := Rect2(-90, 44, 180, 10)
			draw_rect(r.grow(3), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(r.position, Vector2(r.size.x * b.done(), r.size.y)), Palette.of("hp" if float(Belt.aid(b.what).get("hp", 0.0)) > 0.0 else "armor"))
			var font := get_theme_default_font()
			var t := "%s   %s" % [Lang.t(str(p.weapons.wr().get("name", ""))), String.num(maxf(b.left, 0.0), 1)]
			var tw := font.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
			draw_string_outline(font, Vector2(-tw * 0.5, 38), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 5, Color(0, 0, 0, 0.85))
			draw_string(font, Vector2(-tw * 0.5, 38), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)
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
		var is_ready: bool = inf.get("ready", false)
		var fill: float = clampf(inf.get("fill", 1.0), 0.0, 1.0)
		var passive: bool = inf.get("passive", false)
		AbilityIcon.card(self, r, col, drawn)
		var icon := AbilityIcon.texture(id, drawn)
		var at := r.grow(-5 if drawn else -6)
		if icon == null:
			var glyph: String = row.get("glyph", str(inf.get("name", "?")).substr(0, 2))
			draw_string(font, r.position + Vector2(0, 40), glyph, HORIZONTAL_ALIGNMENT_CENTER, S, 22, AbilityIcon.INK if drawn else Color(col, 1.0 if is_ready else 0.5))
		elif passive and fill < 1.0:
			# pale until it's ready, and the colour rises up it as it charges
			draw_texture_rect(icon, at, false, Color(0.6, 0.6, 0.65, 0.35))
			var ts := icon.get_size()
			draw_texture_rect_region(icon, Rect2(at.position + Vector2(0, at.size.y * (1.0 - fill)), Vector2(at.size.x, at.size.y * fill)),
				Rect2(0, ts.y * (1.0 - fill), ts.x, ts.y * fill))
		else:
			draw_texture_rect(icon, at, false, Color(1, 1, 1, 1.0 if is_ready or passive else 0.6))
		if fill < 1.0 and not passive:
			_sweep(r.grow(-2), 1.0 - fill, Color(AbilityIcon.INK, 0.62) if drawn else Color(0, 0, 0, 0.62))
			var left := float(inf.get("cooldown", 0.0))
			if left > 0.0:
				var txt := str(ceili(left))
				var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
				_text(font, r.get_center() + Vector2(-tw * 0.5, 9), txt, 24, Color.WHITE)
		if inf.get("on", false) or inf.get("active", false):
			_frame(r.grow(2), UiKit.ACCENT if not drawn else col, 4)
		elif passive and is_ready and not drawn:
			_frame(r, UiKit.GOLD, 2)
		if int(inf.get("stacks", 0)) > 0:
			var st := "x%d" % int(inf.stacks)
			_text(font, r.end - Vector2(font.get_string_size(st, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 5, 6), st, 16, UiKit.GOLD)
		if str(inf.get("label", "")) != "":
			draw_string(font, r.position + Vector2(0, 74), Lang.t(str(inf.label)), HORIZONTAL_ALIGNMENT_CENTER, S, 11, UiKit.DIM)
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


## Whoever is on our side, companions and other players, above the player's own bars: name, health, what they're up to.
class Friends:
	extends Control
	const ROW := 34.0

	static func list() -> Array:
		var out := []
		if Party.current:
			out.append_array(Party.current.members)
		if PlayScene.here is MissionScene:
			for id: int in PlayScene.here.entries:
				var p := PlayScene.here.body_of(id)
				if p and id != PlayScene.here.local_id and not out.has(p):
					out.append(p)
		return out

	func _draw() -> void:
		var font := get_theme_default_font()
		var all := list()
		var y := -ROW * all.size()
		for c: ForgePlayer in all:
			var col := Color(str(c.profile.get("color", "#8fe388"))) if not c.dead else UiKit.WARN
			var note := ""
			if c.dead and not c.down:
				note = "out"
			elif c.dead:
				note = Lang.t("down   %d", ceili(c.down_t)) if c.down_t > 0.0 else Lang.t("needs help")
			elif c is Companion and (c as Companion).waiting:
				note = "waiting"
			elif c is Companion and (c.brain as CompanionBrain).ordered != null:
				note = Lang.t("on it")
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
			draw_arc(c, 120.0, ang - 0.35, ang + 0.35, 16, Color(Palette.of("hurt"), a.t * 0.8), 8.0)
		var p := hud.player
		if p and p.reflex_on:
			var k := (1.0 - p.reflex_ts) / 0.7
			draw_rect(Rect2(Vector2.ZERO, size), Color(0.2, 0.9, 1.0, 0.06 * k), false, 30.0)

