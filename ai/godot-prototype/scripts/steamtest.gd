extends Node

## Headless test of scripts/steam_link.gd against a stand-in for Steam.
##
##   godot --headless --path . scenes/steamtest.tscn
##
## It proves we ask Steam for the right things and survive its answers. It cannot
## prove Steam's side: that takes two accounts, on two computers.

class FakeSteam:
	signal lobby_created(connect: int, lobby_id: int)
	signal lobby_joined(lobby: int, permissions: int, locked: bool, response: int)
	signal join_requested(lobby_id: int, steam_id: int)

	const ME := 100
	var calls := []
	var data := {}               # lobby -> {key: value}
	var members := {}            # lobby -> [ids], owner first
	var friends := {}            # id -> {name, state, game}

	func called(what: String) -> Array:
		return calls.filter(func(c): return c[0] == what)
	func run_callbacks() -> void: pass
	func initRelayNetworkAccess() -> void: calls.append(["relay"])
	func getPersonaName() -> String: return "Persona"
	func createLobby(type: int, most: int) -> void: calls.append(["create", type, most])
	func joinLobby(id: int) -> void: calls.append(["join", id])
	func leaveLobby(id: int) -> void: calls.append(["leave", id])
	func setLobbyJoinable(id: int, on: bool) -> bool:
		calls.append(["joinable", id, on])
		return true
	func setLobbyData(id: int, k: String, v: String) -> bool:
		data.get_or_add(id, {})[k] = v
		return true
	func getLobbyData(id: int, k: String) -> String: return data.get(id, {}).get(k, "")
	func requestLobbyData(_id: int) -> bool: return true
	func getLobbyOwner(id: int) -> int: return members[id][0]
	func getNumLobbyMembers(id: int) -> int: return members.get(id, []).size()
	func getLobbyMemberByIndex(id: int, i: int) -> int: return members[id][i]
	func inviteUserToLobby(id: int, who: int) -> bool:
		calls.append(["invite", id, who])
		return true
	func getFriendCount(_f: int) -> int: return friends.size()
	func getFriendByIndex(i: int, _f: int) -> int: return friends.keys()[i]
	func getFriendPersonaName(id: int) -> String: return friends[id].name
	func getFriendPersonaState(id: int) -> int: return friends[id].state
	func getFriendGamePlayed(id: int) -> Dictionary: return friends[id].game

var checks := 0
var failures := 0
var said := ""
var dialled := 0

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _peer(host: bool) -> MultiplayerPeer:
	var p := ENetMultiplayerPeer.new()
	return p if (p.create_server(7731, 8) if host else p.create_client("127.0.0.1", 7731)) == OK else null

func _ready() -> void:
	await get_tree().process_frame
	var link := SteamLink
	link.change_scenes = false
	link.failed.connect(func(r: String): said = r)
	link.make_host_peer = func(): return _peer(true)
	link.make_client_peer = func(owner_id: int):
		dialled = owner_id
		return _peer(false)

	print("\n--- the addon ---")
	check(Engine.has_singleton("Steam") and ClassDB.class_exists("SteamMultiplayerPeer"), "GodotSteam loads in this version of Godot, multiplayer included")
	var real: Object = ClassDB.instantiate("SteamMultiplayerPeer")
	for m in ["create_host", "create_client", "get_steam_id_for_peer_id"]:
		check(real.has_method(m), "it has %s()" % m)
	var fake := FakeSteam.new()
	var steam := Engine.get_singleton("Steam")
	var missing := []
	for m in fake.get_script().get_script_method_list():
		if m.name not in ["called", "_init"] and not m.name.begins_with("@") and not steam.has_method(m.name):
			missing.append(m.name)
	for g in fake.get_script().get_script_signal_list():
		if not steam.has_signal(g.name):
			missing.append(g.name)
	check(missing.is_empty(), "the stand-in only has things the real Steam has %s" % [missing if not missing.is_empty() else ""])

	link.attach(fake)
	const V := "version"
	var ver := str(Net.VERSION)
	print("\n--- hosting ---")
	link.host("  ")
	check(fake.called("create") == [["create", 1, 8]], "it asks for a friends-only lobby of 8")
	check(not Net.is_online, "and nothing is open until Steam answers")
	fake.members[7] = [FakeSteam.ME]
	fake.lobby_created.emit(1, 7)
	fake.lobby_joined.emit(7, 0, false, 1)
	check(Net.is_host and Net.count() == 1 and link.on_steam(), "then we are hosting")
	check(Net.players[1].name == "Persona", "under our Steam name, having typed none")
	check(fake.data[7] == {"game": link.TAG, V: ver}, "and the lobby says what game and version it is")
	fake.friends = {
		1: {"name": "Zed", "state": 1, "game": {"id": 480, "lobby": 0}},
		2: {"name": "Amy", "state": 1, "game": {}},
		3: {"name": "Off", "state": 0, "game": {}},
		4: {"name": "Inside", "state": 1, "game": {"id": 480, "lobby": 7}},
	}
	fake.members[7].append(4)
	check(link.online_friends().map(func(f): return f.name) == ["Zed", "Amy"], "friends to invite: online, not here yet, those in the game first")
	check(link.invite(2) and fake.called("invite") == [["invite", 7, 2]], "inviting one goes through Steam")
	Net.set_my_ready(true)
	Net.start_match()
	check(fake.called("joinable") == [["joinable", 7, false]], "starting the match closes the lobby")
	Net.return_to_lobby()
	check(fake.called("joinable") == [["joinable", 7, false], ["joinable", 7, true]] and link.on_steam(), "coming back afterwards opens it again")
	check(not Net.everyone_ready(), "and everybody has to say they are ready again")
	Net.leave()
	check(fake.called("leave") == [["leave", 7]] and not link.on_steam(), "leaving leaves the Steam lobby too")
	link.host("Me")
	fake.lobby_created.emit(2, 0)
	check(said.contains("could not open") and not Net.is_online, "if Steam refuses, it says so")

	print("\n--- joining ---")
	for l in [20, 21, 22]:
		fake.members[l] = [900 + l, FakeSteam.ME]
		fake.data[l] = {"game": link.TAG, V: ver}
	fake.data[21][V] = "0"
	fake.data[22]["game"] = "somebody_else"
	fake.friends = {
		5: {"name": "Host", "state": 1, "game": {"id": 480, "lobby": 20}},
		6: {"name": "Old", "state": 1, "game": {"id": 480, "lobby": 21}},
		7: {"name": "Other", "state": 1, "game": {"id": 480, "lobby": 22}},
		8: {"name": "Chess", "state": 1, "game": {"id": 99, "lobby": 23}},
	}
	var open: Array = link.hosting_friends()
	check(open.map(func(f): return f.name) == ["Host", "Old"], "it lists friends hosting this game, and not other games")
	check(open[0].note == "" and open[1].note == "different version", "and marks a different version")
	link.join(21, "Me")
	fake.lobby_joined.emit(21, 0, false, 1)
	check(said.contains("different versions") and fake.called("leave").back() == ["leave", 21], "a different version is turned away")
	link.join(22, "Me")
	fake.lobby_joined.emit(22, 0, false, 1)
	check(said.contains("not a Mayhem Manor"), "so is another game")
	link.join(20, "Me")
	fake.lobby_joined.emit(20, 0, false, 4)
	check(said.contains("full"), "a full lobby says so")
	check(dialled == 0 and not Net.is_online, "none of which connected to anybody")
	fake.join_requested.emit(20, 5)
	check(fake.called("join").back() == ["join", 20], "accepting an invite asks to join")
	fake.lobby_joined.emit(20, 0, false, 1)
	check(dialled == 920 and Net.is_online and not Net.is_host, "and connects to whoever owns the lobby")
	Net.leave()
	check(not link.on_steam(), "and leaves cleanly")
	link._waited = 0.0
	link.join(20, "Me")
	link._waited = link.PATIENCE
	await get_tree().process_frame
	await get_tree().process_frame
	check(said.contains("did not answer") and link.busy == "", "if Steam never answers, we stop waiting")

	print("\n  %d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
