extends Node

## Networking and the lobby. Autoloaded, so it survives the menu -> lobby ->
## match scene changes and sits at the same path (/root/Net) on every peer,
## which is what lets its RPCs resolve.
##
## MODEL: the host is authoritative and also plays. Clients simulate nothing --
## they send input up and render the snapshots that come back. That is the only
## model that can honour ai/notes/Vision and Information.md, which requires the
## body's client to never be SENT ghost positions rather than merely to not draw
## them; anything a client is told can be read out of it.
##
## TRANSPORT: whatever MultiplayerPeer it is handed. host_lobby() and join_lobby()
## make an ENet one, for playing by address; scripts/steam_link.gd makes a Steam
## one and calls host_with() or join_with(). Nothing past that point can tell.

## Raise this whenever two copies of the game stop being able to play together.
const VERSION := 4
const PORT := 7717
const MAX_PLAYERS := 8           # ai/notes: the design targets 2-8
const SERVER_ID := 1

signal lobby_changed()
signal match_started()
## The host took everybody back to the lobby.
signal lobby_returned()
signal left(reason: String)
## Every time a connection is dropped, by us or by them.
signal closed()

## Peer id -> {name, body_role, ghost_role, ready}
var players := {}
var config := {
	"mode": "koth",              # "koth" | "fragments"
	"map": "manor",              # one of Maps.ORDER
	"first_body": 0,             # peer id, or 0 for random
	"fragments": 8,
	"seed": 0,
	"bots": 0,                   # NPC ghosts filling empty seats
	"bot_skill": 1,              # Match.DIFFICULTY
	"bots_body": true,           # may one of them win the body?
	# Decided afresh by the host each time a match starts:
	"bot_list": [],              # [{name, body_role, ghost_role}], seated after the people
	"starter": 0,                # player index
	"match": 0,                  # counts up, so nothing from the last one lands in this one
}

var is_online := false
var is_host := false
var local_name := "Player"

## The live World while a match runs. The match RPCs live on this autoload
## rather than on World because /root/Net resolves on every peer at all times,
## while the match scene appears at slightly different moments on each.
var world: Node = null

## Why the last connection ended, shown once by the main menu.
var last_notice := ""

## Development only: pretend the line is a real one. NET_LAG="40,15,2" is 40 ms
## each way, up to 15 ms more at random, and 2 in 100 lost.
var _lag := PackedFloat64Array()
var port := PORT                 # NET_PORT, so that several tests can run at once

func _line_drops() -> bool:
	if _lag.size() < 3:
		return false
	await get_tree().create_timer((_lag[0] + randf() * _lag[1]) / 1000.0, true, false, true).timeout
	return randf() * 100.0 < _lag[2]

func _ready() -> void:
	if OS.is_debug_build() and OS.has_environment("NET_PORT"):
		port = int(OS.get_environment("NET_PORT"))
	if OS.is_debug_build() and OS.has_environment("NET_LAG"):
		_lag = OS.get_environment("NET_LAG").split_floats(",")
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected)
	multiplayer.connection_failed.connect(func(): _fail("Could not reach that host."))
	multiplayer.server_disconnected.connect(func(): _fail("The host closed the lobby."))

# ---------------------------------------------------------------------------
# Transport
# ---------------------------------------------------------------------------

func host_lobby(player_name: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS)
	if err != OK:
		return "Could not open port %d (error %d)." % [port, err]
	host_with(peer, player_name)
	return ""

func join_lobby(address: String, player_name: String) -> String:
	leave()
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(address.strip_edges(), port)
	if err != OK:
		return "Could not dial %s (error %d)." % [address, err]
	join_with(peer, player_name)
	return ""

func host_with(peer: MultiplayerPeer, player_name: String) -> void:
	local_name = player_name
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = true
	_seen = {}
	players = {}
	_add_player(SERVER_ID, player_name)
	config.first_body = 0
	lobby_changed.emit()

func join_with(peer: MultiplayerPeer, player_name: String) -> void:
	local_name = player_name
	multiplayer.multiplayer_peer = peer
	is_online = true
	is_host = false
	_seen = {}

func leave() -> void:
	if multiplayer.multiplayer_peer != null \
			and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer:
		multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = null
	is_online = false
	is_host = false
	players = {}
	Settings.give_back()
	closed.emit()

func local_id() -> int:
	if not is_online:
		return SERVER_ID
	return multiplayer.get_unique_id()

func _fail(reason: String) -> void:
	leave()
	left.emit(reason)

# ---------------------------------------------------------------------------
# Lobby membership
# ---------------------------------------------------------------------------

func _add_player(id: int, who: String) -> void:
	players[id] = {
		"name": who,
		"body_role": Roles.body_roles()[0].id,
		"ghost_role": Roles.ghost_roles()[0].id,
		"ready": false,
	}

func _on_peer_connected(id: int) -> void:
	if not is_host:
		return
	# The client introduces itself; until then it holds a placeholder seat.
	if not players.has(id):
		_add_player(id, "Joining...")
	_push_lobby()
	SteamLink.vet(id)

func _on_peer_disconnected(id: int) -> void:
	if not is_host:
		return
	players.erase(id)
	if config.first_body == id:
		config.first_body = 0
	_push_lobby()
	if world != null:
		world.player_left(id)

func _on_connected() -> void:
	_introduce.rpc_id(SERVER_ID, local_name)

## Ordered peer ids. Player colour and index come from this, so every peer
## agrees on who is P1 without having to replicate it.
func ordered_ids() -> Array:
	var ids := players.keys()
	ids.sort()
	return ids

func index_of(id: int) -> int:
	return ordered_ids().find(id)

func count() -> int:
	return players.size()

func everyone_ready() -> bool:
	if players.is_empty():
		return false
	for id in players:
		if not players[id].ready:
			return false
	return true

# ---------------------------------------------------------------------------
# Lobby RPCs
# ---------------------------------------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _introduce(who: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if not players.has(id):
		_add_player(id, who)
	else:
		players[id].name = who
	_push_lobby()

@rpc("any_peer", "call_remote", "reliable")
func _set_roles(body_role: String, ghost_role: String) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id].body_role = body_role
		players[id].ghost_role = ghost_role
		_push_lobby()

@rpc("any_peer", "call_remote", "reliable")
func _set_ready(flag: bool) -> void:
	if not is_host:
		return
	var id := multiplayer.get_remote_sender_id()
	if players.has(id):
		players[id].ready = flag
		_push_lobby()

@rpc("authority", "call_remote", "reliable")
func _lobby_sync(p: Dictionary, c: Dictionary) -> void:
	players = p
	config = c
	Settings.borrow(c.get("rules", {}))
	lobby_changed.emit()

func _push_lobby() -> void:
	if not is_host:
		return
	config["rules"] = Settings.rules()
	_lobby_sync.rpc(players, config)
	lobby_changed.emit()

# ---------------------------------------------------------------------------
# Local edits (host applies directly, clients ask)
# ---------------------------------------------------------------------------

func set_my_roles(body_role: String, ghost_role: String) -> void:
	var id := local_id()
	if players.has(id):
		players[id].body_role = body_role
		players[id].ghost_role = ghost_role
	if is_host:
		_push_lobby()
	else:
		_set_roles.rpc_id(SERVER_ID, body_role, ghost_role)
		lobby_changed.emit()

func set_my_ready(flag: bool) -> void:
	var id := local_id()
	if players.has(id):
		players[id].ready = flag
	if is_host:
		_push_lobby()
	else:
		_set_ready.rpc_id(SERVER_ID, flag)
		lobby_changed.emit()

## Host only: the match rules.
func set_config(key: String, value: Variant) -> void:
	if not is_host:
		return
	config[key] = value
	_push_lobby()

## The host moved something in Settings. Everybody else follows, mid-match too.
func rules_changed() -> void:
	if is_online and is_host:
		_push_lobby()

# ---------------------------------------------------------------------------
# In-match traffic
# ---------------------------------------------------------------------------

## Both of these are sent many times a second and only the newest matters. They are
## numbered here because not every transport keeps unreliable messages in order.
var _seen := {}
var _sent := 0

func _stale(from: int, n: int) -> bool:
	if n <= _seen.get(from, 0):
		return true
	_seen[from] = n
	return false

@rpc("any_peer", "call_remote", "unreliable_ordered")
func _player_input(n: int, move: Vector2, aim: Vector2, buttons: int, seeing: float) -> void:
	var from := multiplayer.get_remote_sender_id()
	if not _lag.is_empty() and await _line_drops():
		return
	if not is_host or world == null or _stale(from, n):
		return
	world.receive_input(from, move, aim, buttons, n, seeing)

@rpc("authority", "call_remote", "unreliable_ordered")
func _snapshot(n: int, squashed: PackedByteArray) -> void:
	if not _lag.is_empty() and await _line_drops():
		return
	if world == null or _stale(SERVER_ID, n):
		return
	var snap: Variant = bytes_to_var(squashed.decompress_dynamic(1 << 18, FileAccess.COMPRESSION_DEFLATE))
	if snap is Dictionary and snap.get("m", 0) == config.match:
		world.view.arrived(snap)

func send_input(move: Vector2, aim: Vector2, buttons: int, seeing: float) -> int:
	_sent += 1
	_player_input.rpc_id(SERVER_ID, _sent, move, aim, buttons, seeing)
	return _sent

## A guest has seen enough of the house and would like to begin.
@rpc("any_peer", "call_remote", "reliable")
func _ready_up() -> void:
	if is_host and world != null:
		world.ready_up(world._player_for_peer(multiplayer.get_remote_sender_id()))

func say_ready() -> void:
	_ready_up.rpc_id(SERVER_ID)

func send_snapshot(peer: int, snap: Dictionary) -> void:
	_sent += 1
	# Squashed to about a third, so that one usually fits in a single packet and is
	# not lost whenever any one piece of it is.
	_snapshot.rpc_id(peer, _sent, var_to_bytes(snap).compress(FileAccess.COMPRESSION_DEFLATE))

# ---------------------------------------------------------------------------
# Starting the match
# ---------------------------------------------------------------------------

func start_match() -> void:
	if not is_host:
		return
	# One seed, chosen once, so every peer lays out fragments identically.
	config.seed = randi()
	config.match += 1
	config.bot_list = _cast_bots()
	config.starter = ordered_ids().find(config.first_body)
	if config.starter < 0:
		config.starter = randi() % (players.size() + (config.bot_list.size() if config.bots_body else 0))
	_push_lobby()
	_begin.rpc(config)          # call_local: this fires on the host too

## How many NPCs there is room for next to the people who are here.
func bots_seated() -> int:
	return clampi(config.get("bots", 0), 0, MAX_PLAYERS - players.size())

func _cast_bots() -> Array:
	var taken := players.values().map(func(p): return p.name)
	var names := Match.BOT_NAMES.filter(func(n): return not n in taken)
	names.shuffle()
	var out := []
	for i in bots_seated():
		out.append({"name": names[i], "body_role": Roles.body_roles().pick_random().id,
			"ghost_role": Roles.ghost_roles().pick_random().id})
	return out

## Host: everybody back to the lobby together, to change things or go again.
func return_to_lobby() -> void:
	if not is_host:
		return
	for id in players:
		players[id].ready = false
	_push_lobby()
	_return.rpc()

@rpc("authority", "call_local", "reliable")
func _return() -> void:
	lobby_returned.emit()

## Signals rather than changing the scene itself: whoever is showing the lobby
## owns that, and it keeps the start path drivable from a test.
@rpc("authority", "call_local", "reliable")
func _begin(c: Dictionary) -> void:
	config = c
	match_started.emit()
