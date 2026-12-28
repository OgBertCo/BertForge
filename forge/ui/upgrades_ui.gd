class_name UpgradesUI
extends ModalPanel
## Where experience is spent (BERT-FORGE §7.10): somebody's level, their points, and every upgrade they can
## have. Opened from the results of a mission, the Missions page, a hub's menu, or anything in a hub or a
## conversation that says "upgrades".

var who := ""
var _level: Label
var _bar: ProgressBar
var _points: Label
var _why: Label
var _rows := {}                 # id -> {pips, desc, button}


static func open(id := "") -> UpgradesUI:
	var s := UpgradesUI.new()
	s.who = id if id != "" else Game.runner
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(s)
	return s


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(760, 0)
	var c := Registry.character(who)
	title("Upgrades" if Progress.rules().shared == true else str(c.get("name", who)), Color(c.get("color", "#3de0ff")))
	var top := UiKit.hbox(12)
	body.add_child(top)
	_level = UiKit.label("", 18)
	top.add_child(_level)
	_bar = UiKit.bar(UiKit.GOLD, 260, 12)
	_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(_bar)
	_points = UiKit.label("", 18, UiKit.GOLD)
	_points.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	top.add_child(_points)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(736, 400)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var list := UiKit.vbox(6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var ids := Progress.offered(who)
	var groups := Registry.upgrade_groups.duplicate()
	for id: String in ids:
		var g := str(Registry.upgrades[id].get("group", ""))
		if not groups.has(g):
			groups.append(g)
	for g: String in groups:
		var mine := ids.filter(func(id: String) -> bool: return str(Registry.upgrades[id].get("group", "")) == g)
		if mine.is_empty():
			continue
		if g != "":
			list.add_child(UiKit.label(g, 17, UiKit.ACCENT))
		for id: String in mine:
			list.add_child(_row(id))
	_why = UiKit.label("", 15, UiKit.DIM)
	body.add_child(_why)
	var foot := UiKit.hbox(8)
	body.add_child(foot)
	foot.add_child(UiKit.button(Lang.t("Done  [%s]", Keys.label("pause")), close))
	if Progress.rules().respec == true:
		foot.add_child(UiKit.button("Take every point back", func() -> void:
			Progress.give_back(who)
			_refresh("Every point is yours to spend again.")))
	_refresh()


func _row(id: String) -> Control:
	var u: Dictionary = Registry.upgrades[id]
	var row := UiKit.hbox(10)
	var text := UiKit.vbox(0)
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	var head := UiKit.hbox(8)
	text.add_child(head)
	head.add_child(UiKit.label(u.get("name", id), 17))
	var pips := UiKit.label("", 15, UiKit.GOLD)
	head.add_child(pips)
	var d := UiKit.label(Keys.fill(u.get("desc", "")), 14, UiKit.DIM)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.add_child(d)
	# never disabled: the pick would jump away on a controller, and pressing it says what's missing
	var b := UiKit.button("", func() -> void:
		var no := Progress.refusal(who, id)
		if no != "":
			Sfx.play("dry_fire", -6.0, 0.0)
			_refresh(Lang.t("%s: %s.", [u.get("name", id), no]))
		elif Progress.buy(who, id):
			Sfx.play("objective", -6.0, 0.0)
			_refresh(Lang.t("%s, rank %d.", [u.get("name", id), Progress.rank(who, id)])), 170.0)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(b)
	_rows[id] = {"pips": pips, "button": b}
	return row


func _refresh(say := "") -> void:
	var s := Progress.standing(who)
	var left := Progress.points(who)
	_level.text = Lang.t("Level %d", s.level)
	_bar.max_value = maxi(s.need, 1)
	_bar.value = s.have if s.need > 0 else 1
	_points.text = Lang.n("%d point to spend", "%d points to spend", left)
	_why.text = say if say != "" else (Lang.t("%d of %d experience to level %d.", [s.have, s.need, s.level + 1]) if s.need > 0 else Lang.t("The highest level there is."))
	for id: String in _rows:
		var have := Progress.rank(who, id)
		var of := Progress.ranks_of(id)
		var no := Progress.refusal(who, id)
		_rows[id].pips.text = "●".repeat(have) + "○".repeat(of - have)
		var b: Button = _rows[id].button
		var cost := Lang.n("%d point", "%d points", Progress.cost(id, have))
		if Progress.price(id, have) > 0:
			cost += " + %d" % Progress.price(id, have)
		b.text = Lang.t("Done") if have >= of else cost if no == "" or Progress.only_short(who, id) else no
		b.modulate = Color.WHITE if no == "" else Color(1, 1, 1, 0.5)


## "Upgrades  (2 to spend)", for buttons that lead here.
static func button_text(id: String) -> String:
	var n := Progress.points(id)
	return Lang.t("Upgrades") + ("  " + Lang.n("(%d to spend)", "(%d to spend)", n) if n > 0 else "")
