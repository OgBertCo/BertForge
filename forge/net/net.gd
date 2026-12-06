extends Node
## Net: ENet listen-server multiplayer (one player hosts, others join by IP / LAN).
## Holds the lobby roster and starts matches on every peer. The match itself (ArenaMatch) sends
## per-player state and routes hits to the victim's owner ("victim-authoritative": each machine
## owns its own player's health; the host owns the bots, scores and respawns).

signal status_changed(text: String)
signal roster_changed
signal connected_ok
signal disconnected

const DEFAULT_PORT := 24680
const MAX_PEERS := 12

var roster := {}               # peer id -> {name, char, team, ready}
var lobby_params := {}         # match settings chosen by the host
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
		_status("Could not host on port %d (%s)" % [port, error_string(err)])
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	roster = {1: _my_info()}
	_status("Hosting on port %d" % port)
	roster_changed.emit()
	return true


func join(ip: String, port := DEFAULT_PORT) -> bool:
	leave()
	_peer = ENetMultiplayerPeer.new()
	var err := _peer.create_client(ip, port)
	if err != OK:
		_status("Could not connect (%s)" % error_string(err))
		_peer = null
		return false
	multiplayer.multiplayer_peer = _peer
	_status("Connecting to %s:%d ..." % [ip, port])
	return true


func leave() -> void:
	if _peer:
		_peer.close()
	_peer = null
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	roster.clear()
	roster_changed.emit()


func _my_info() -> Dictionary:
	return {"name": str(Game.settings.player_name), "char": Game.runner, "team": 0, "ready": false}


func _status(t: String) -> void:
	print("[net] ", t)
	status_changed.emit(t)


func _on_connected() -> void:
	_status("Connected")
	_register.rpc_id(1, _my_info())
	connected_ok.emit()


func _on_peer_connected(id: int) -> void:
	if multiplayer.is_server():
		_status("Peer %d connected" % id)


func _on_peer_disconnected(id: int) -> void:
	roster.erase(id)
	roster_changed.emit()
	if multiplayer.is_server():
		_sync_roster.rpc(roster)
	if ArenaMatch.current:
		ArenaMatch.current.on_peer_left(id)


@rpc("any_peer", "reliable")
func _register(info: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	var id := multiplayer.get_remote_sender_id()
	info["team"] = roster.size() % 2
	roster[id] = info
	_sync_roster.rpc(roster)
	roster_changed.emit()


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


## Host only: every peer loads the arena with the same settings.
func start_match(params: Dictionary) -> void:
	if not multiplayer.is_server():
		return
	params["online"] = true
	params["roster"] = roster
	_start.rpc(params)


@rpc("authority", "call_local", "reliable")
func _start(params: Dictionary) -> void:
	roster = params.get("roster", roster)
	ModalPanel.open_count = 0
	Game.goto(Registry.path("arena_scene", "res://game/scenes/arena.tscn"), params)
