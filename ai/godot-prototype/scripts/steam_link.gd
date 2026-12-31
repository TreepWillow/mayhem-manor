extends Node

## Playing with Steam friends. Autoloaded as SteamLink.
##
## Steam does two jobs here: its lobby is how friends find each other, and its
## relay carries the traffic, so nobody types an address or opens a port. Once
## two people are connected this file is out of the way -- Net runs the same
## lobby and the same RPCs over SteamMultiplayerPeer as it does over ENet.
##
## Nothing here names the `Steam` singleton directly. The game has to start, and
## every test has to run, on a machine with no Steam and no addon.
##
## Steam is only started when somebody opens "Play online": from then on friends
## see you as playing, which is not something to do behind a match against bots.

## 480 is Valve's public test app, "Spacewar". Replace it with the game's own id
## once it has a page on Steam; nothing else changes.
const APP_ID := 480
## 480 is shared with every other game in development, so ours are labelled.
const TAG := "mayhem_manor"
const LOBBY_FRIENDS_ONLY := 1
const FRIEND_IMMEDIATE := 4
const RESULT_OK := 1
const ENTER_OK := 1
const PATIENCE := 15.0           # seconds to wait for Steam to answer
const VET_AFTER := 6.0           # seconds a stranger has to turn up in the lobby

const LOBBY_SCENE := "res://scenes/lobby.tscn"
const MENU_SCENE := "res://scenes/menu.tscn"

signal failed(reason: String)

## The Steam singleton, or a stand-in under test. Null until start() succeeds.
var api: Object = null
var lobby := 0
## Waiting on Steam: "", "host" or "join".
var busy := ""

## Overridden by scripts/steamtest.gd, which has no Steam to talk to.
var make_host_peer := func() -> MultiplayerPeer: return _steam_peer("create_host", [0])
var make_client_peer := func(owner_id: int) -> MultiplayerPeer: return _steam_peer("create_client", [owner_id, 0])
var change_scenes := true

var _name := ""
var _wanted := 0                 # the lobby we asked to join
var _waited := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS          # Steam wants answering while paused
	Net.closed.connect(_leave_lobby)
	Net.match_started.connect(func():
		if Net.is_host and lobby != 0:
			api.setLobbyJoinable(lobby, false))
	Net.lobby_returned.connect(func():
		if Net.is_host and lobby != 0:
			api.setLobbyJoinable(lobby, true))
	# Accepting an invite with the game closed makes Steam start it like this.
	var args := OS.get_cmdline_args()
	var i := args.find("+connect_lobby")
	if i >= 0 and i + 1 < args.size() and int(args[i + 1]) != 0 and start().is_empty():
		join.call_deferred(int(args[i + 1]), my_name())

func _process(delta: float) -> void:
	if api == null:
		return
	api.run_callbacks()
	if not busy.is_empty():
		_waited += delta / Engine.time_scale
		if _waited > PATIENCE:
			_fail("Steam did not answer. Check that you are online, then try again.")

# ---------------------------------------------------------------------------
# Getting going
# ---------------------------------------------------------------------------

## Connect to the Steam client. Returns "" or what is wrong, in words. Safe to
## call again: somebody without Steam open will open it and come back.
func start() -> String:
	if api != null:
		return ""
	if not Engine.has_singleton("Steam") or not ClassDB.class_exists("SteamMultiplayerPeer"):
		return "This copy of the game came without its Steam files."
	var steam := Engine.get_singleton("Steam")
	var r: Dictionary = steam.steamInitEx(APP_ID, false)
	match int(r.get("status", 1)):
		0: pass
		2: return "Steam is not running. Open it, sign in, then press Try again."
		3: return "Your Steam is out of date. Let it update, then press Try again."
		_: return "Steam would not start (%s). Is it open and signed in?" % str(r.get("verbal", "no reason given"))
	if not steam.loggedOn():
		return "Steam is open but offline. Sign in, then press Try again."
	attach(steam)
	return ""

func attach(steam: Object) -> void:
	api = steam
	api.lobby_created.connect(_on_lobby_created)
	api.lobby_joined.connect(_on_lobby_joined)
	api.join_requested.connect(_on_join_requested)
	api.initRelayNetworkAccess()          # finding a relay takes a few seconds, so start now

func my_name() -> String:
	return api.getPersonaName() if api != null else Net.local_name

func on_steam() -> bool:
	return lobby != 0

# ---------------------------------------------------------------------------
# Hosting and joining
# ---------------------------------------------------------------------------

func host(player_name: String) -> void:
	if api == null or not busy.is_empty():
		return
	Net.leave()
	_name = _clean(player_name)
	_wait_for("host")
	api.createLobby(LOBBY_FRIENDS_ONLY, Net.MAX_PLAYERS)

func join(lobby_id: int, player_name: String) -> void:
	if api == null or not busy.is_empty():
		return
	Net.leave()
	_name = _clean(player_name)
	_wanted = lobby_id
	_wait_for("join")
	api.joinLobby(lobby_id)

func _clean(player_name: String) -> String:
	var n := player_name.strip_edges()
	return n if not n.is_empty() else my_name()

func _wait_for(what: String) -> void:
	busy = what
	_waited = 0.0

func _on_lobby_created(result: int, id: int) -> void:
	if busy != "host":
		if result == RESULT_OK:
			api.leaveLobby(id)          # we had already given up on it
		return
	if result != RESULT_OK:
		_fail("Steam could not open a lobby (error %d)." % result)
		return
	lobby = id
	api.setLobbyData(id, "game", TAG)
	api.setLobbyData(id, "version", str(Net.VERSION))
	var peer: MultiplayerPeer = make_host_peer.call()
	if peer == null:
		_fail("Steam could not open a connection for others to join.")
		return
	busy = ""
	Net.host_with(peer, _name)
	_go(LOBBY_SCENE)

func _on_lobby_joined(id: int, _permissions: int, _locked: bool, response: int) -> void:
	if busy != "join":
		# Steam also says this to whoever opened the lobby. Anything else is an
		# answer that came after we stopped waiting.
		if busy != "host" and id != lobby and response == ENTER_OK:
			api.leaveLobby(id)
		return
	if id != _wanted:
		return
	if response != ENTER_OK:
		_fail("That lobby is full, closed, or already playing.")
		return
	lobby = id
	if api.getLobbyData(id, "game") != TAG:
		_fail("That is not a Mayhem Manor lobby.")
		return
	if api.getLobbyData(id, "version") != str(Net.VERSION):
		_fail("You and the host have different versions of the game. Get the same one, then try again.")
		return
	var peer: MultiplayerPeer = make_client_peer.call(api.getLobbyOwner(id))
	if peer == null:
		_fail("Steam could not connect you to the host.")
		return
	busy = ""
	Net.join_with(peer, _name)
	_go(LOBBY_SCENE)

## They accepted an invite, or pressed Join Game on a friend's name in Steam.
func _on_join_requested(id: int, _friend: int) -> void:
	if id != lobby:
		busy = ""
		join(id, Net.local_name if Net.local_name != "Player" else my_name())

func _steam_peer(method: String, args: Array) -> MultiplayerPeer:
	var peer: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	return peer if peer.callv(method, args) == OK else null

func _leave_lobby() -> void:
	if lobby != 0:
		api.leaveLobby(lobby)
	lobby = 0

func _fail(reason: String) -> void:
	busy = ""
	_wanted = 0
	Net.leave()
	_leave_lobby()
	if failed.get_connections().is_empty():          # nobody is on the online screen to read it
		Net.last_notice = reason
		_go(MENU_SCENE)
	failed.emit(reason)

func _go(scene: String) -> void:
	if change_scenes:
		get_tree().paused = false
		get_tree().change_scene_to_file(scene)

# ---------------------------------------------------------------------------
# Friends
# ---------------------------------------------------------------------------

## Friends with a lobby open that we could walk into: [{name, lobby, note}].
func hosting_friends() -> Array:
	var out := []
	for f in _friends():
		var game: Dictionary = api.getFriendGamePlayed(f.id)
		var id = game.get("lobby", 0)
		if not (id is int) or id == 0 or int(game.get("id", 0)) != APP_ID:
			continue
		api.requestLobbyData(id)          # answered in time for the next refresh
		if api.getLobbyData(id, "game") == TAG:
			var same: bool = api.getLobbyData(id, "version") == str(Net.VERSION)
			out.append({"name": f.name, "lobby": id, "note": "" if same else "different version"})
	return out

## Friends worth inviting, the ones already in the game first: [{id, name, here}].
func online_friends() -> Array:
	var inside := {}
	for i in api.getNumLobbyMembers(lobby):
		inside[api.getLobbyMemberByIndex(lobby, i)] = true
	var out := []
	for f in _friends():
		if not inside.has(f.id):
			out.append({"id": f.id, "name": f.name, "here": int(api.getFriendGamePlayed(f.id).get("id", 0)) == APP_ID})
	out.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0 if a.here == b.here else a.here)
	return out

func invite(friend: int) -> bool:
	return lobby != 0 and api.inviteUserToLobby(lobby, friend)

func _friends() -> Array:
	var out := []
	if api == null:
		return out
	for i in api.getFriendCount(FRIEND_IMMEDIATE):
		var id: int = api.getFriendByIndex(i, FRIEND_IMMEDIATE)
		if api.getFriendPersonaState(id) != 0:          # 0 is offline
			out.append({"id": id, "name": api.getFriendPersonaName(id)})
	return out

## Host: the lobby is friends-only, but the relay will carry anyone who knows our
## Steam ID. So whoever connects has to be in the lobby as well. They get a few
## seconds, because word of them can reach us by either road first.
func vet(peer_id: int) -> void:
	if lobby == 0:
		return
	var in_lobby := lobby
	await get_tree().create_timer(VET_AFTER, true, false, true).timeout
	var peer := multiplayer.multiplayer_peer
	if lobby != in_lobby or peer == null or not multiplayer.get_peers().has(peer_id) or not peer.has_method("get_steam_id_for_peer_id"):
		return
	var who: int = peer.get_steam_id_for_peer_id(peer_id)
	for i in api.getNumLobbyMembers(lobby):
		if api.getLobbyMemberByIndex(lobby, i) == who:
			return
	peer.disconnect_peer(peer_id)
