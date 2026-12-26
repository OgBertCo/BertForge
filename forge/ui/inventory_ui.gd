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
	body.add_child(UiKit.button("Close  [%s]" % Keys.label("pause"), close))
	_fill()


func _fill() -> void:
	var c: VBoxContainer = body.get_node("Content")
	for ch in c.get_children():
		ch.queue_free()
	match page:
		"inventory":
			c.add_child(UiKit.label("Money: %d      %s" % [Life.money, Life.time_string()], 18, UiKit.GOLD))
			for k in Life.needs:
				var row := UiKit.hbox(8)
				var l := UiKit.label(k.capitalize(), 15)
				l.custom_minimum_size.x = 90
				row.add_child(l)
				var b := UiKit.bar({"hunger": UiKit.WARN, "energy": UiKit.ACCENT, "mood": UiKit.ACCENT2}.get(k, UiKit.OK), 300, 12)
				b.value = Life.needs[k]
				row.add_child(b)
				c.add_child(row)
			c.add_child(UiKit.label("Carried", 18, UiKit.ACCENT))
			if Life.carried.is_empty():
				c.add_child(UiKit.label("Nothing.", 15, UiKit.DIM))
			for id in Life.carried:
				var it: Dictionary = Registry.item(id)
				var row := UiKit.hbox(8)
				var l := UiKit.label("%s  x%d" % [it.get("name", id), int(Life.carried[id])], 16)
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
					c.add_child(UiKit.label("%s  [%s]" % [q.get("name", id), st], 16, col))
					if st == "active":
						c.add_child(UiKit.label("    " + Story.current_step_text(id), 14, UiKit.DIM))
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
				row.add_child(UiKit.label(Life.tier(id), 14, UiKit.DIM))
				c.add_child(row)
