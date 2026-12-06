class_name LobbyUI
extends ModalPanel
## The online lobby: who's connected, their operator and team; the host starts the match.

var _list: VBoxContainer
var _start: Button


static func open() -> void:
	var l := LobbyUI.new()
	l.pause_game = false
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(l)


func _build(root: Control) -> void:
	super(root)
	title("Lobby")
	body.add_child(UiKit.label("Operator: %s   (pick on the main menu before hosting / joining)" % Registry.character(Game.runner).get("name", ""), 14, UiKit.DIM))
	_list = UiKit.vbox(4)
	body.add_child(_list)
	var row := UiKit.hbox(6)
	body.add_child(row)
	row.add_child(UiKit.button("Switch team", func() -> void:
		var me: Dictionary = Net.roster.get(Net.my_id(), {})
		Net.update_me({"team": 1 - int(me.get("team", 0))})))
	_start = UiKit.button("Start match", func() -> void:
		var p := Net.lobby_params.duplicate()
		Net.start_match(p))
	row.add_child(_start)
	row.add_child(UiKit.button("Leave", func() -> void:
		Net.leave()
		close()))
	Net.roster_changed.connect(_refresh)
	Net.disconnected.connect(close)
	Net.update_me({"char": Game.runner})
	_refresh()


func _refresh() -> void:
	if not is_inside_tree():
		return
	for c in _list.get_children():
		c.queue_free()
	for id in Net.roster:
		var r: Dictionary = Net.roster[id]
		var t := "%s%s  ·  %s  ·  team %s" % [r.get("name", "?"), " (host)" if int(id) == 1 else "", Registry.character(r.get("char", "")).get("name", "?"), ["red", "blue"][int(r.get("team", 0)) % 2]]
		_list.add_child(UiKit.label(t, 16, UiKit.TEXT if int(id) != Net.my_id() else UiKit.ACCENT))
	_start.visible = Net.is_online() and multiplayer.is_server()
