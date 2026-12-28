class_name JobBoardUI
extends ModalPanel
## The job board: missions and side jobs on offer (Life.available_jobs), each launching a mission.

var giver := ""


static func open(g := "") -> void:
	var s := JobBoardUI.new()
	s.giver = g
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(s)


func _build(root: Control) -> void:
	super(root)
	title("Job Board", UiKit.ACCENT)
	var jobs := Life.available_jobs(giver)
	if jobs.is_empty():
		body.add_child(UiKit.label("Nothing on offer right now. Come back later.", 16, UiKit.DIM))
	for id in jobs:
		var j: Dictionary = Registry.job(id)
		var card := UiKit.panel()
		card.add_theme_stylebox_override("panel", UiKit.style(UiKit.PANEL_LIGHT, UiKit.LINE, 4, 1, 10))
		var v := UiKit.vbox(4)
		card.add_child(v)
		var head := UiKit.hbox(8)
		var nm := UiKit.label(j.get("name", id), 19, UiKit.TEXT)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(nm)
		head.add_child(UiKit.label("%d" % int(j.get("reward", 0)), 18, UiKit.GOLD))
		v.add_child(head)
		var desc := UiKit.label(j.get("desc", ""), 15, UiKit.DIM)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.custom_minimum_size.x = 520
		v.add_child(desc)
		var tags := []
		if j.has("type"):
			tags.append(Lang.c("job", str(j.type)).to_upper())
		if j.has("runner"):
			tags.append(Lang.t("Operator: %s", Registry.character(j.runner).get("name", j.runner)))
		if not tags.is_empty():
			v.add_child(UiKit.label("  ·  ".join(tags), 13, UiKit.ACCENT))
		var jid: String = id
		v.add_child(UiKit.button("Take job", func() -> void:
			close()
			Life.take_job(jid)))
		body.add_child(card)
	body.add_child(UiKit.button(Lang.t("Close  [%s]", Keys.label("pause")), close))
