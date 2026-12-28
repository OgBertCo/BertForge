class_name LobbyUI
extends ModalPanel
## The online lobby (BERT-FORGE §16.1): who's connected, their operator and team, and what will be played, which is the
## host's to choose.

var _list: VBoxContainer
var _start: Button
var _team: Button
var _what: Label
var _setup: MatchSetup            # the host's


static func open() -> LobbyUI:
	var l := LobbyUI.new()
	l.pause_game = false
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(l)
	return l


func _hosting() -> bool:
	return Net.is_online() and multiplayer.is_server()


func _build(root: Control) -> void:
	super(root)
	title("Lobby")
	var row := UiKit.hbox(8)
	body.add_child(row)
	row.add_child(UiKit.label("You play", 15))
	var who := OptionButton.new()
	for id: String in Registry.character_order:
		who.add_item(str(Registry.character(id).get("name", id)))
		who.set_item_metadata(who.item_count - 1, id)
		if id == Game.runner:
			who.selected = who.item_count - 1
	who.item_selected.connect(func(i: int) -> void:
		Game.runner = who.get_item_metadata(i)
		Net.update_me({"char": Game.runner}))
	row.add_child(who)
	_team = UiKit.button("Other team", func() -> void:
		var me: Dictionary = Net.roster.get(Net.my_id(), {})
		Net.update_me({"team": 1 - int(me.get("team", 0))}))
	row.add_child(_team)
	_list = UiKit.vbox(4)
	body.add_child(_list)
	_what = UiKit.label("", 16, UiKit.GOLD)
	_what.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_what.custom_minimum_size.x = 420
	body.add_child(_what)
	if _hosting():
		_setup = MatchSetup.new()
		body.add_child(_setup)
		_setup.changed.connect(_say)
	var foot := UiKit.hbox(6)
	body.add_child(foot)
	_start = UiKit.button("Start", start)
	foot.add_child(_start)
	foot.add_child(UiKit.button("Leave", func() -> void:
		Net.leave()
		close()))
	Net.roster_changed.connect(_refresh)
	Net.disconnected.connect(close)
	Net.update_me({"char": Game.runner})
	_say()
	_refresh()


## Host: everybody hears what it will be.
func _say() -> void:
	if _setup:
		Net.tell_lobby({"about": _setup.about(), "teams": _setup.has_teams()})


func start() -> void:
	if _setup and _setup.refusal(Net.roster.size()) == "":
		Net.start_match(_setup.params(true))


func _refresh() -> void:
	if not is_inside_tree():
		return
	for c in _list.get_children():
		c.queue_free()
	var teams: bool = Net.lobby.get("teams", false)
	for id in Net.roster:
		var r: Dictionary = Net.roster[id]
		var t := "%s%s  ·  %s" % [r.get("name", "?"), " (%s)" % Lang.t("host") if int(id) == 1 else "", Lang.t(Registry.character(r.get("char", "")).get("name", "?"))]
		if teams:
			t += "  ·  " + (Lang.t("team blue") if int(r.get("team", 0)) % 2 else Lang.t("team red"))
		_list.add_child(UiKit.label(t, 16, UiKit.TEXT if int(id) != Net.my_id() else UiKit.ACCENT))
	_team.visible = teams
	_start.visible = _setup != null
	if _setup:
		var no := _setup.refusal(Net.roster.size())
		_what.text = no
		_what.visible = no != ""
		_start.disabled = no != ""
	else:
		_what.text = Lang.t(str(Net.lobby.get("about", ""))) if Net.is_online() else Lang.t("Connecting...")
