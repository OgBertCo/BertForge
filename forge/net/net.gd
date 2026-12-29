extends Node
## Net: ENet listen-server multiplayer (one player hosts, others join by IP / LAN).
## Holds the lobby roster and starts matches and missions on every peer (BERT-FORGE §16.1). What happens in them is up to
## PlayScene: each machine owns its own player, the host everything else.

signal status_changed(text: String)
signal roster_changed
signal connected_ok
signal disconnected

const DEFAULT_PORT := 24680
const MAX_PEERS := 15               # guests: sixteen people with the host
const PATIENCE := 90.0             # seconds a machine may be silent while it loads a level

var roster := {}               # peer id -> {name, char, team, ready}
var lobby := {}                # what the host means to play: {about, teams, refusal}
var _peer: ENetMultiplayerPeer


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func() -> void:
		_status("Connection failed")
		leave())
	multiplayer.server_disconnected.connect(func() -> void:
		_status("Host left")
		leave()
		disconnected.emit())


func is_online() -> bool:
	return _peer != null and multiplayer.multiplayer_peer == _peer and _peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func is_host() -> bool:
	return not is_online() or multiplayer.is_server()


func my_id() -> int:
	return multiplayer.get_unique_id() if is_online() else 1


func host(port := DEFAULT_PORT) -> bool:
	leave()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_server(port, MAX_PEERS)
	if err != OK:
		_status(Lang.t("Could not host on port %d (%s)", [port, error_string(err)]))
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	roster = {1: _my_info()}
	_status(Lang.t("Hosting on port %d", port))
	roster_changed.emit()
	return true


func join(ip: String, port := DEFAULT_PORT) -> bool:
	leave()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, port)
	if err != OK:
		_status(Lang.t("Could not connect (%s)", error_string(err)))
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	_status(Lang.t("Connecting to %s:%d ...", [ip, port]))
	return true


func leave() -> void:
	if _peer:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	roster.clear()
	lobby = {}
	roster_changed.emit()


func _my_info() -> Dictionary:
	return {"name": str(Game.settings.player_name), "char": Game.runner, "team": 0, "ready": false, "version": ForgeVersion.VERSION, "game": Registry.title, "build": _build()}


func _status(t: String) -> void:
	print("[net] ", t)
	status_changed.emit(t)


func _on_connected() -> void:
	_status("Connected")
	_register.rpc_id(1, _my_info())
	connected_ok.emit()


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_status(Lang.t("Peer %d connected", id))


func _on_peer_disconnected(id: int) -> void:
	roster.erase(id)
	roster_changed.emit()
	if multiplayer.is_server():
		_sync_roster.rpc(roster)
	if PlayScene.here:
		PlayScene.here.on_peer_left(id)


@rpc("any_peer", "reliable")
func _register(info: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	var no := _refusal(info)
	if no != "":
		_refused.rpc_id(id, no)
		get_tree().create_timer(1.0).timeout.connect(func() -> void:
			if _peer and multiplayer.get_peers().has(id):
				_peer.disconnect_peer(id))
		return
	info["team"] = roster.size() % 2
	roster[id] = info
	_sync_roster.rpc(roster)
	_sync_lobby.rpc_id(id, lobby)
	roster_changed.emit()


## Host: what will be played has changed.
func tell_lobby(d: Dictionary) -> void:
	if is_online() and multiplayer.is_server():
		_sync_lobby.rpc(d)


@rpc("authority", "call_local", "reliable")
func _sync_lobby(d: Dictionary) -> void:
	lobby = d
	roster_changed.emit()


## The game's own version, if it has one (Project Settings, Application, Config).
static func _build() -> String:
	return str(ProjectSettings.get_setting("application/config/version", ""))


## Two versions of a game don't know the same messages, or the same levels.
func _refusal(info: Dictionary) -> String:
	if str(info.get("game", "")) != Registry.title:
		return Lang.later("That is another game: %s", Registry.title)
	if str(info.get("version", "")) != ForgeVersion.VERSION:
		return Lang.later("The host's game is another version (engine %s, yours is %s)", [ForgeVersion.VERSION, info.get("version", Lang.later("older"))])
	if str(info.get("build", "")) != _build():
		return Lang.later("The host's game is another version (%s, yours is %s)", [_build(), info.get("build", "")])
	return ""


@rpc("authority", "reliable")
func _refused(why: String) -> void:
	_status(why)
	leave()
	disconnected.emit()
	_status(why)


@rpc("authority", "call_local", "reliable")
func _sync_roster(r: Dictionary) -> void:
	roster = r
	roster_changed.emit()


## Updates this peer's choices (character, team, ready) on everyone's roster.
func update_me(changes: Dictionary) -> void:
	if not is_online():
		return
	_update.rpc_id(1, changes)


@rpc("any_peer", "call_local", "reliable")
func _update(changes: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	if id == 0:
		id = 1
	if roster.has(id):
		(roster[id] as Dictionary).merge(changes, true)
	_sync_roster.rpc(roster)


## Host only: every peer loads the same level with the same settings. "scene" is the key of a scene in the manifest's
## PATHS: "arena_scene", or "mission_scene" for a mission together (§16.4).
func start_match(params: Dictionary) -> void:
	if not is_online() or not multiplayer.is_server():
		return
	var p := params.duplicate()
	p["online"] = true
	p["roster"] = roster
	p.erase("runner")                 # everybody has their own
	if p.has("level_data") or str(p.get("level", "")).begins_with("user://"):         # the others don't have this level
		var d := LevelData.from_params(p)
		if d:
			p["level_text"] = d.to_text()
			p["level_meta"] = d.meta
		p.erase("level_data")
		p.erase("from_editor")
	_start.rpc(p)


## Whoever loads a big level says nothing for seconds, and the network would take that for a broken line. Each machine is
## patient with the others from the start of a match until it hears from them again. 0: with all of them.
func be_patient(on: bool, peer := 0) -> void:
	if not is_online():
		return
	for id: int in (PackedInt32Array([peer]) if peer != 0 else multiplayer.get_peers()):
		var line := _peer.get_peer(id) if multiplayer.is_server() or id == 1 else null
		if line:
			line.set_timeout(32, int(PATIENCE * 1000.0) if on else 5000, int(PATIENCE * 1000.0) if on else 30000)


## Host only: everybody back to the menu, still together.
func to_lobby() -> void:
	if is_online() and multiplayer.is_server():
		_to_lobby.rpc()


@rpc("authority", "call_local", "reliable")
func _to_lobby() -> void:
	ModalPanel.open_count = 0
	Game.goto("res://game/scenes/main_menu.tscn", {"tab": "arena", "lobby": true})


@rpc("authority", "call_local", "reliable")
func _start(params: Dictionary) -> void:
	roster = params.get("roster", roster)
	ModalPanel.open_count = 0
	be_patient(true)
	var to := str(params.get("scene", "arena_scene"))
	Game.goto(Registry.path(to, "res://game/scenes/%s.tscn" % to.trim_suffix("_scene")), params)
