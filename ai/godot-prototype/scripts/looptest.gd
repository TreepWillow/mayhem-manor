extends Node

## Two processes, real scenes: lobby -> match with NPC ghosts -> straight into
## another -> back to the lobby -> and out again.
##
##   NET_ROLE=host   godot --headless --path . scenes/looptest.tscn &
##   NET_ROLE=client godot --headless --path . scenes/looptest.tscn

var failures := 0
var checks := 0
var host := OS.get_environment("NET_ROLE") == "host"

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  [%s] %s" % ["ok  " if cond else "FAIL", "host" if host else "client", what])

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	# Outlive the scene changes this is here to test.
	_run.call_deferred()

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

## Wait for a scene of this name that is not `old`.
func _scene(path: String, old := 0) -> Node:
	for i in 1500:
		var s := get_tree().current_scene
		if s != null and s != self and s.scene_file_path.ends_with(path) and s.get_instance_id() != old:
			await _wait(0.3)
			return s
		await _wait(0.01)
	check(false, "never got to " + path)
	return null

func _press(text: String) -> bool:
	for b in get_tree().current_scene.find_children("*", "Button", true, false):
		if b.text == text and not b.disabled:
			b.pressed.emit()
			return true
	return false

func _winner(w) -> bool:
	for i in 800:
		if not is_instance_valid(w):
			return false
		if w.winner != null:
			return true
		await _wait(0.01)
	return false

func _run() -> void:
	var tree := get_tree()
	get_parent().remove_child(self)
	tree.root.add_child(self)
	if host:
		check(Net.host_lobby("Host").is_empty(), "opened a lobby")
	else:
		await _wait(1.0)
		Net.join_lobby("127.0.0.1", "Guest")
		for i in 500:
			if Net.count() == 2: break
			await _wait(0.01)
	tree.change_scene_to_file("res://scenes/lobby.tscn")
	await _scene("lobby.tscn")
	if host:
		for i in 500:
			if Net.count() == 2: break
			await _wait(0.01)
		Net.set_config("bots", 3)
		Net.set_config("bot_skill", 2)
		Net.set_config("bots_body", false)
		Net.set_my_ready(true)
	else:
		Net.set_my_ready(true)
	await _wait(0.8)
	check(Net.config.bots == 3 and Net.bots_seated() == 3, "the lobby asks for three NPC ghosts")
	if host:
		check(Net.everyone_ready(), "NPCs do not hold up being ready")
		check(_press("Start match"), "Start match works")

	# --- first match
	var w: World = await _scene("main.tscn")
	var first_id := w.get_instance_id()
	check(w.players.size() == 5, "two people and three NPCs in the house")
	var bots := w.players.filter(func(p): return p.is_bot)
	check(bots.map(func(p): return [p.nick, p.body_role_id, p.ghost_role_id]) == Net.config.bot_list.map(func(b): return [b.name, b.body_role, b.ghost_role]),
		"and both of us agree who they are")
	check(not w.current_body_player.is_bot, "an NPC that may not have the body does not start in it")
	var i_see: bool = w.local_player() != w.current_body_player
	if not i_see and not host:
		check(bots.all(func(p): return p.net_hidden), "the body is not told where they are")
	var from := bots.map(func(p): return p.global_position)
	var doing := false
	for i in 60:
		await _wait(0.05)
		for k in bots.size():
			doing = doing or bots[k].state == Player.State.POSSESSING or bots[k].global_position.distance_to(from[k]) > 1.0
	check(doing or not i_see, "they get about")
	await _wait(0.5)
	if host:
		# However hard an NPC hits, the body goes to a person.
		for b in bots:
			b.damage_dealt = 500.0
		var was := w.current_body_player
		w.eject_body()
		check(not w.current_body_player.is_bot and w.current_body_player != was, "NPCs out-damaged everybody and still stay ghosts")
		w.current_body_player.body_time = Tuning.WIN_BODY_SECONDS
	check(await _winner(w), "somebody wins")
	await _wait(1.4)
	check(not _press("Back to the lobby") if not host else true, "only the host can move everybody on")
	if host:
		check(_press("Play again"), "the host can go straight into another")

	# --- second match, straight away
	var w2: World = await _scene("main.tscn", first_id)
	check(w2.winner == null and w2.players.size() == 5 and Net.count() == 2, "a fresh match, everybody still here")
	await _wait(0.5)
	check(w2.winner == null, "and nothing left over from the last one")
	if host:
		w2.current_body_player.body_time = Tuning.WIN_BODY_SECONDS
	check(await _winner(w2), "which can be won too")
	await _wait(1.4)
	if host:
		check(_press("Back to the lobby"), "the host takes everyone back")

	# --- the lobby again
	await _scene("lobby.tscn")
	check(Net.is_online and Net.count() == 2, "all still connected in the lobby")
	await _wait(0.3)
	check(not Net.players[Net.local_id()].ready, "and asked to get ready again")
	check(Net.config.bots == 3, "with the settings as they were")
	await _wait(1.0)
	if host:
		Net.set_config("map", "nursery")
		Net.set_config("bots", 6)
		Net.set_config("bots_body", true)
	for i in 300:
		if Net.config.bots == 6: break
		await _wait(0.01)
	Net.set_my_ready(true)
	await _wait(0.8)
	if host:
		check(_press("Start match"), "Start match works a second time")
	var w3: World = await _scene("main.tscn")
	check(w3.map_id() == "nursery" and w3.players.size() == 8, "the third match has the new house and a full table")
	if host:
		for p in w3.players:
			p.damage_dealt = 100.0 if p.is_bot else 0.0
		w3.eject_body()
		check(w3.current_body_player.is_bot, "and now an NPC can take the body")
	await _wait(1.0)
	print("\n--- %s loop: %d checks, %d failures ---\n" % ["host" if host else "client", checks, failures])
	if host:
		await _wait(1.5)
	tree.quit(1 if failures > 0 else 0)
