extends Node

## Two-process networking smoke test.
##
##   NET_ROLE=host   godot --headless --path . scenes/nettest.tscn &
##   NET_ROLE=client godot --headless --path . scenes/nettest.tscn
##
## Run the host first. Each side asserts what it is responsible for knowing --
## and, just as importantly, what it must NOT know: the client holds the body
## here, so the whole point is that it never learns where the ghost is.
##
## Waits are wall-clock rather than frame counts because a headless peer runs
## uncapped and would otherwise race ahead of the one that is rendering.

var world = null
var failures := 0
var checks := 0
var tag := ""

func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok    [%s] %s" % [tag, what])
	else:
		failures += 1
		print("  FAIL  [%s] %s" % [tag, what])

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	tag = OS.get_environment("NET_ROLE")
	CameraRig.set_view(1 if tag == "client" else 2)      # must make no difference to the host
	Net.match_started.connect(func():
		world = load("res://scenes/main.tscn").instantiate()
		add_child(world))
	if tag == "host":
		await _host()
	else:
		await _client()
	print("\n--- %s: %d checks, %d failures ---\n" % [tag, checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout

func _until(what: Callable) -> void:
	for i in 400:
		if what.call():
			return
		await _wait(0.02)

func _await_peers(n: int) -> void:
	for i in 1200:
		if Net.count() >= n:
			return
		await get_tree().process_frame

func _host() -> void:
	check(Net.host_lobby("Host").is_empty(), "opened a lobby")
	await _await_peers(2)
	await _wait(1.0)
	check(Net.count() == 2, "the client joined")
	check(Net.players[Net.ordered_ids()[1]].name == "Guest", "its name arrived")
	check(Net.players[Net.ordered_ids()[1]].ghost_role == "shade",
		"the role it picked replicated to the host")

	# Hand the body to the client, so the client is the one kept in the dark.
	Net.set_my_roles("cleric", "banshee")
	Net.set_config("mode", "fragments")
	Net.set_config("map", "nursery")
	Net.set_config("fragments", 3)
	Net.set_config("first_body", Net.ordered_ids()[1])
	await _wait(0.5)
	Net.start_match()
	await _wait(1.5)

	var me = world.local_player()
	# Sampled before the client starts pushing: the body crosses the Entrance
	# Hall in well under a second, so a late sample just measures a wall.
	var start_pos = world.host_body.global_position
	check(world.players.size() == 2, "the match built one player per peer")
	check(me != world.current_body_player, "the client holds the body, not the host")
	check(me.ghost_role_id == "banshee", "the host's own locked-in ghost role is live")
	check(world.fragments.size() == 2, "a fragment set was dealt to each player")
	check(world.fragments[0].size() == 3 and world.fragments[1].size() == 3,
		"each set is the %d the lobby asked for" % 3)

	# Climb into a box; the client must see it is haunted but not by whom.
	var box = null
	for o in world.objects:
		if o is ObjBox:
			box = o
			break
	me.global_position = box.global_position
	me._try_possess()
	await _wait(1.5)
	check(box.occupant == me, "the host's ghost possessed a box")

	# The client is pushing right; the body it drives should have travelled.
	await _wait(1.5)
	var moved = world.host_body.global_position.distance_to(start_pos)
	check(moved > 0.5, "input from the client moved the body on the host (%.2f m)" % moved)

	# Furniture with legs, furniture that uses itself up, and lights going out.
	me.release_object()
	var doll = _first(ObjDoll)
	doll.on_possessed(me)
	me.possessed = doll
	me.state = Player.State.POSSESSING
	doll.primary(Vector3.RIGHT)
	for i in 30:
		doll.steer(Vector3(0, 0, 1), 1.0 / 60.0)
	_first(ObjCandle).destroy()
	world.dim_left = 5.0
	Tuning.GAME_SPEED = 0.8
	Tuning.WIN_BODY_SECONDS = 120.0
	Net.rules_changed()
	await _wait(4.0)

	world._returning[world._returning.keys()[0]] = 0.0     # the candle has waited long enough

	# A clone out of sight, a trap, and a Wraith that lets itself be seen.
	me.release_object()
	me.global_position = Vector3(3, 0, 3)
	world.spawn_clone(me)
	_first(ObjDresser).haunt(me, 30.0)
	await _wait(1.0)
	me.ghost_role_id = "wraith"
	me.power.use(1)
	check(me.power.manifest > 0.0, "the host's ghost shows itself")
	await _wait(2.0)

	# The client goes home in the middle of the match, still holding the body.
	Tuning.GAME_SPEED = 1.0
	for i in 600:
		if Net.count() == 1:
			break
		await _wait(0.02)
	await _wait(0.2)
	check(Net.count() == 1, "the client left")
	check(world.current_body_player == me, "so the body passed to somebody who is still here")
	world.eject_body()
	check(world.current_body_player == me, "and can never go back to an empty chair")

func _client() -> void:
	await _wait(0.5)
	check(Net.join_lobby("127.0.0.1", "Guest").is_empty(), "dialled the host")
	await _await_peers(2)
	await _wait(0.5)
	check(Net.count() == 2, "the lobby replicated down")
	Net.set_my_roles("athlete", "shade")
	Net.set_my_ready(true)
	await _wait(1.0)
	check(Net.config.mode == "fragments", "the host's game mode replicated down")

	for i in 2000:
		if world != null:
			break
		await get_tree().process_frame
	check(world != null, "the host started the match")
	await _wait(2.0)

	var me = world.local_player()
	check(me == world.current_body_player, "this peer is holding the body")
	me.input.device = PlayerInput.Device.NETWORK      # fake the pad, real send path
	me.input.net_move = Vector3(1, 0, 0)

	var other = null
	for p in world.players:
		if p != me:
			other = p
	check(other.net_hidden, "the ghost's position was NOT sent to the body")
	check(not other._avatar.visible, "so its avatar is not drawn")
	check(other.sanity > 0.0, "but its Sanity is, because standings are public")

	var anonymous := 0
	var named := 0
	for o in world.objects:
		if o.net_anonymous:
			anonymous += 1
		if o.occupant != null:
			named += 1
	check(anonymous == 1, "the haunted object reads as occupied")
	check(named == 0, "but never says by whom")

	check(world.fragments.keys() == [me.index], "only this peer's own fragment set arrived")
	check(world.fragments[me.index].size() == 3, "and it holds the configured 3")

	check(world.map_id() == "nursery" and world.rooms.size() == Maps.room_count("nursery"), "it built the house the host chose")
	var doll = _first(ObjDoll)
	var was = doll.position
	await _wait(4.0)
	check(doll.position.distance_to(was) > 1.0, "a doll walked by the host moved here too (%.1f m)" % doll.position.distance_to(was))
	check(_first(ObjCandle) == null, "a candle that melted there is gone here")
	await _until(func(): return _first(ObjCandle) != null)
	check(_first(ObjCandle) != null and not _first(ObjCandle)._lit and world._wrecked.is_empty(), "and when it is made again there, it is here too")
	check(is_equal_approx(Engine.time_scale, 0.8), "the host's game speed applies here")
	check(world.dim_left > 0.0, "and a snuffed lamp blinds the body here")
	check(Tuning.WIN_BODY_SECONDS == 120.0, "and so do the rest of the host's rules")
	await _until(func(): return _first(ObjDresser).net_armed)
	check(_first(ObjDresser).net_armed and _first(ObjDresser).haunter == null, "a haunted dresser shows, but not whose it is")
	check(world.clones.is_empty() and other.net_hidden, "a shadow clone is not mentioned until it attacks")
	await _until(func(): return other.power.manifest > 0.0)
	await _wait(0.1)
	check(not other.net_hidden and other.power.manifest > 0.0 and other._avatar.visible, "a Wraith that manifests can be seen even by the body")
	var panel := SettingsPanel.new()
	add_child(panel)
	var speed: Dictionary = panel._rows.filter(func(r): return r.knob.key == "game_speed")[0]
	var look: Dictionary = panel._rows.filter(func(r): return r.knob.key == "look")[0]
	check(not speed.control.editable and look.control.editable, "a guest cannot move the game speed, only their own comfort settings")
	panel._apply(speed.knob, 1.5)
	panel._on_reset()
	check(is_equal_approx(Tuning.GAME_SPEED, 0.8), "not even with Reset to defaults")
	panel.queue_free()
	Net.leave()
	check(Tuning.GAME_SPEED == 1.0 and Tuning.WIN_BODY_SECONDS == 90.0, "leaving puts their own numbers back")
	await _wait(0.3)

func _first(script: Script):
	for o in world.objects:
		if is_instance_valid(o) and is_instance_of(o, script):
			return o
	return null
