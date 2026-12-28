class_name InventoryUI
extends ModalPanel
## Inventory, needs and relationships at a glance (I), and the quest log (J).

var page := "inventory"


static func open(p := "inventory") -> void:
	var s := InventoryUI.new()
	s.page = p
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(s)


func _build(root: Control) -> void:
	super(root)
	panel.custom_minimum_size = Vector2(680, 420)
	var tabs := TabRow.new("Page", 6)
	body.add_child(tabs)
	for p: String in ["inventory", "quests", "people"]:
		tabs.add(p, p.capitalize())
	tabs.mark(page)
	tabs.turned.connect(func(p: String) -> void:
		page = p
		_fill())
	var content := UiKit.vbox(6)
	content.name = "Content"
	body.add_child(content)
	body.add_child(UiKit.button(Lang.t("Close  [%s]", Keys.label("pause")), close))
	_fill()


func _fill() -> void:
	var c: VBoxContainer = body.get_node("Content")
	for ch in c.get_children():
		ch.queue_free()
	match page:
		"inventory":
			var hero := HUD.current.player if HUD.current else null
			var out_there: Survival = hero.survival if is_instance_valid(hero) and hero.survival.on else null
			if out_there == null or Progress.in_story:
				c.add_child(UiKit.label(Lang.t("Money: %d", Life.money) + "      " + Life.time_string(), 18, UiKit.GOLD))
			var needs: Dictionary = Life.needs
			if out_there:                      # in a level with needs of its own (§7.15)
				needs = {}
				if out_there.has("warmth"):
					needs["warmth"] = 100.0 - absf(out_there.warmth)
				if out_there.has("food"):
					needs["hunger"] = out_there.food
				if out_there.has("water"):
					needs["thirst"] = out_there.water
			for k: String in needs:
				var row := UiKit.hbox(8)
				var l := UiKit.label(k.capitalize(), 15)
				l.custom_minimum_size.x = 90
				row.add_child(l)
				var b := UiKit.bar({"thirst": NeedsView.WATER, "warmth": NeedsView.WARM, "hunger": UiKit.WARN, "energy": UiKit.ACCENT, "mood": UiKit.ACCENT2}.get(k, UiKit.OK), 300, 12)
				b.value = needs[k]
				row.add_child(b)
				c.add_child(row)
			c.add_child(UiKit.label("Carried", 18, UiKit.ACCENT))
			if Life.carried.is_empty():
				c.add_child(UiKit.label("Nothing.", 15, UiKit.DIM))
			for id in Life.carried:
				var it: Dictionary = Registry.item(id)
				var row := UiKit.hbox(8)
				var l := UiKit.label("%s  x%d" % [Lang.t(it.get("name", id)), int(Life.carried[id])], 16)
				l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				row.add_child(l)
				var iid: String = id
				if not it.get("effects", {}).is_empty():
					row.add_child(UiKit.button("Use", func() -> void:
						Life.use_item(iid)
						_fill()))
				c.add_child(row)
		"quests":
			for type in ["main", "side"]:
				c.add_child(UiKit.label("Story" if type == "main" else "Side quests", 18, UiKit.GOLD if type == "main" else UiKit.ACCENT))
				var any := false
				for id in Story.quests:
					var q: Dictionary = Registry.quest(id)
					if q.get("type", "side") != type:
						continue
					any = true
					var st := Story.quest_state(id)
					var col := UiKit.TEXT if st == "active" else (UiKit.OK if st == "done" else UiKit.DANGER)
					c.add_child(UiKit.label("%s  [%s]" % [Lang.t(q.get("name", id)), Lang.c("quest", st)], 16, col))
					if st == "active":
						c.add_child(UiKit.label("    " + Lang.t(Story.current_step_text(id)), 14, UiKit.DIM))
				if not any:
					c.add_child(UiKit.label("None yet.", 14, UiKit.DIM))
		"people":
			for id in Registry.npcs:
				var n: Dictionary = Registry.npcs[id]
				if not bool(n.get("social", false)):
					continue
				var row := UiKit.hbox(8)
				var l := UiKit.label(n.get("name", id), 16, Color(n.get("color", "#ffffff")))
				l.custom_minimum_size.x = 160
				row.add_child(l)
				var b := UiKit.bar(UiKit.ACCENT2, 260, 12)
				b.min_value = -100
				b.max_value = 100
				b.value = Life.affection_of(id)
				row.add_child(b)
				row.add_child(UiKit.label(Lang.c("tier", Life.tier(id)), 14, UiKit.DIM))
				c.add_child(row)
