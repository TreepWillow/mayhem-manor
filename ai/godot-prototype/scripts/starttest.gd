extends Node

## Headless checks for how a match starts: the look round beforehand, and the
## tutorial played from beginning to end.
##
##   godot --headless --path . --fixed-fps 60 scenes/starttest.tscn
##
## With NET_ROLE=host in one process and NET_ROLE=client in another, it checks that
## everybody online has to be ready instead.

var failures := 0
var checks := 0
var w: World

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _secs(s: float) -> void:
	for i in int(s * 60.0):
		await get_tree().process_frame

func _stand_up() -> void:
	w = World.new()
	add_child(w)
	await _secs(0.1)

func _take_down() -> void:
	w.queue_free()
	await _secs(0.1)

func _press(p: Player, action: int) -> void:
	p.input.net_buttons = 1 << action
	await _secs(0.05)
	p.input.net_buttons = 0
	await _secs(0.05)

func _enter() -> InputEventKey:
	var e := InputEventKey.new()
	e.keycode = KEY_ENTER
	e.pressed = true
	return e

func _ready() -> void:
	Settings.ignore_saved = true
	if OS.has_environment("NET_ROLE"):
		await _online(OS.get_environment("NET_ROLE") == "host")
		print("\n--- %s start: %d checks, %d failures ---\n" % [OS.get_environment("NET_ROLE"), checks, failures])
		get_tree().quit(1 if failures > 0 else 0)
		return
	await _look_round()
	await _with_bots()
	await _words()
	await _tutorial()
	print("\n%d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

func _online(host: bool) -> void:
	Net.match_started.connect(func():
		w = load("res://scenes/main.tscn").instantiate()
		add_child(w))
	if host:
		Tuning.INTERMISSION = 25.0
		Net.host_lobby("Host")
		while Net.count() < 2:
			await _wait(0.05)
		await _wait(0.5)
		Net.set_config("bots", 2)
		Net.start_match()
	else:
		await _wait(0.4)
		Net.join_lobby("127.0.0.1", "Guest")
	while w == null:
		await _wait(0.02)
	await _wait(1.0)
	check(w.prep > 20.0 and w.prep < 25.0 and w.prep_ready == [0, 2], "the same look round for both, %.1f s left, %s ready" % [w.prep, w.prep_ready])
	# The two are never quite in step, so each leaves the other time to look.
	if not host:
		await _wait(0.5)
		w._unhandled_input(_enter())
	await _wait(1.0)
	check(w.prep > 15.0 and w.prep_ready == [1, 2], "one of two being ready does not start it")
	await _wait(1.0)
	if host:
		w._unhandled_input(_enter())
	await _wait(1.0)
	check(w.prep > 0.5 and w.prep <= World.COUNTDOWN, "both being ready does")
	await _wait(3.0)
	check(w.prep == 0.0, "and the match is on")
	await _wait(1.5 if host else 0.3)

func _look_round() -> void:
	print("\n--- the look round ---")
	Tuning.INTERMISSION = 20.0
	Match.style = "solo"
	Match.tutorial = true             # for its obedient bot...
	Match.bots = 1
	Match.ghost_role = "shade"
	w = World.new()
	add_child(w)
	w.tutorial.free()                 # ...but not its lessons
	w.tutorial = null
	Match.tutorial = false
	w.prep = Tuning.INTERMISSION
	w.prep_ready = [0, 1]
	await _secs(0.1)
	var me := w.players[0]
	var them := w.players[1]
	me.input.device = PlayerInput.Device.NETWORK
	var box: ObjBox = null
	for o in w.objects:
		if o is ObjBox and not o is ObjChair:
			box = o
	var was := me.global_position
	me.input.net_move = Vector3(0.7, 0, 0.7)
	them.input.net_move = Vector3.LEFT
	var body_was := w.host_body.global_position
	await _secs(1.0)
	me.input.net_move = Vector3.ZERO
	them.input.net_move = Vector3.ZERO
	check(me.global_position.distance_to(was) > 1.0 and w.host_body.global_position.distance_to(body_was) > 0.5, "ghost and body can both move")
	me.input.net_span = 4.0
	await _press(me, PlayerInput.A_PRIMARY)
	check(me.power.cd[0] > 0.0, "a Shade can teleport about")
	await _press(me, PlayerInput.A_SECONDARY)
	check(w.clones.is_empty() and me.power.hint(1) == "When the match begins", "but not attack, and is told why")
	me.global_position = box.global_position
	await _press(me, PlayerInput.A_CONFIRM)
	check(me.possessed == box, "furniture can be climbed into")
	w.host_body.global_position = w.nav.nearest_open(box.global_position + Vector3(1.5, 0, 0))
	await _press(me, PlayerInput.A_PRIMARY)
	await _secs(1.0)
	check(box.is_ready(), "and does nothing yet")
	w.host_body.take_damage(30.0, me)
	check(them.sanity == Tuning.SANITY_START and them.body_time == 0.0 and w.elapsed == 0.0, "nothing hurts, drains or scores")
	check(w.prep > 10.0, "it is still going, %.1f s left" % w.prep)
	w._unhandled_input(_enter())
	await _secs(0.1)
	check(w.prep <= World.COUNTDOWN and w.prep > 2.0, "Enter cuts it to a three second countdown")
	await _secs(3.2)
	check(w.prep == 0.0 and me.possessed == box, "then it begins, with everybody where they were")
	check(me.power.cd[0] == 0.0, "and abilities fresh")
	var from := them.sanity
	await _press(me, PlayerInput.A_PRIMARY)
	check(not box.is_ready(), "now the trunk works")
	await _secs(0.5)
	check(them.sanity < from and them.body_time > 0.0, "and the body drains and scores")
	await _take_down()

func _with_bots() -> void:
	Tuning.INTERMISSION = 6.0
	Match.bots = 5
	Match.map = "great"
	await _stand_up()
	var from := w.players.map(func(p): return p.global_position)
	w.players[0].input.device = PlayerInput.Device.NETWORK
	await _secs(4.0)
	var moved := 0
	for i in w.players.size():
		moved += int(w.players[i].global_position.distance_to(from[i]) > 1.0)
	check(moved >= 4, "bots look round as well (%d of 5 have moved)" % moved)
	await _secs(2.5)
	check(w.prep == 0.0, "it ends by itself")
	await _secs(5.0)
	check(w.elapsed > 4.0, "and the match runs")
	await _take_down()
	Match.style = "watch"
	w = World.new()
	w.attract = true
	add_child(w)
	check(w.prep == 0.0, "the menu's own match does not wait")
	await _take_down()

## Every description has to fit on its button.
func _words() -> void:
	print("\n--- what the buttons say ---")
	Tuning.INTERMISSION = 0.0
	Match.style = "solo"
	await _stand_up()
	var bad := []
	var seen := {}
	var fits := func(action: String, name_: String, about: String) -> void:
		seen[name_ + about] = true
		var room := HudLayer.words_room(Binds.prompt(action))
		var high := Ui.body_font().get_multiline_string_size(about, HORIZONTAL_ALIGNMENT_LEFT, room, 12).y
		if high > Ui.body_font().get_height(12) * 2.0 + 1.0 or Ui.head_font().get_string_size(name_, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x > room:
			bad.append("%s: %s" % [name_, about])
	for o in w.objects:
		var v := o.verbs()
		var a := o.about()
		fits.call("primary", v[0], a[0])
		fits.call("secondary", v[1], a[1])
		fits.call("secondary", v[1], o.second_waits())
		fits.call("confirm", "Possess", "Climb into the %s" % o.display_name.to_lower())
		if v[0] != "--" and a[0].is_empty() and not o is ObjDoor or v[1] != "--" and a[1].is_empty():
			bad.append("%s says nothing" % o.display_name)
	var pw := w.players[0].power
	for role in Roles.ghost_roles():
		w.players[0].ghost_role_id = role.id
		for slot in 2:
			fits.call(["primary", "secondary"][slot], pw.names()[slot], pw.hint(slot))
	for q in ["Roll through a hit. Miss, and you wait", "The mirror. Or drift into the glass to travel", "Get close to some furniture", "Not in the middle of an attack"]:
		fits.call("confirm", "Dodge", q)
	check(bad.is_empty() and seen.size() > 40, "all %d descriptions fit %s" % [seen.size(), bad])
	await _take_down()

## Point and press as a person would, and see each step notice.
func _tutorial() -> void:
	print("\n--- the tutorial ---")
	Match.body_role = "athlete"
	Match.start_tutorial()
	await _stand_up()
	var t := w.tutorial
	var me := w.players[0]
	me.input.device = PlayerInput.Device.NETWORK
	check(w.prep == 0.0 and me.state == Player.State.GHOST and t._trunk != null, "it starts at once, as a ghost")
	check(t._stand.distance_to(t._trunk.global_position) < 2.6 and w.host_body.global_position.distance_to(t._stand) < 0.5, "with the body standing by a trunk")
	await _secs(2.0)
	check(t.step == 0, "and waits for you")
	me.input.net_move = Vector3.RIGHT
	await _step(1, "moving", 6.0)
	await _step(2, "going through a wall", 12.0)
	await _secs(1.0)
	check(t.step == 2, "rushing is not done by walking")
	me.input.net_buttons = 1 << PlayerInput.A_RUN
	me.input.net_move = Vector3.LEFT
	await _step(3, "rushing", 6.0)
	me.input.net_buttons = 0
	me.input.net_move = Vector3.ZERO
	me.input.net_span = 3.0
	await _press(me, PlayerInput.A_PRIMARY)
	await _step(4, "teleporting", 3.0)
	check(t.target() != null, "the trunk is pointed out")
	me.global_position = t._trunk.global_position + Vector3(0.5, 0, 0)
	await _press(me, PlayerInput.A_CONFIRM)
	await _step(5, "climbing into it", 3.0)
	for n in 2:
		for i in 8:
			if t.step > 5 + n or t._praise > 0.0:
				break
			me.input.net_aim = World.flat(w.host_body.global_position - t._trunk.global_position).normalized()
			await _press(me, PlayerInput.A_PRIMARY)
			await _secs(1.0)
		await _step(6 + n, ["hitting the body", "taking it"][n], 3.0)
	check(me.state == Player.State.BODY, "you have the body")
	await _secs(2.0)
	check(t.step == 7, "reading is not hurried")
	t._unhandled_input(_enter())
	check(t.step == 8 and not w.viewer() == null, "Enter goes on")
	await _secs(1.0)
	var blocked := false
	for i in 1800:
		await get_tree().process_frame
		var a := t._trunk.incoming_attack()
		if not a.is_empty() and a.eta < 0.2:
			me.input.net_buttons = 1
		else:
			me.input.net_buttons = 0
		if World.plan_dist(w.host_body.global_position, t._trunk.global_position) > 2.6:
			me.input.net_move = World.flat(t._trunk.global_position - w.host_body.global_position).normalized()
		else:
			me.input.net_move = Vector3.ZERO
		if t.step > 8:
			blocked = true
			break
	check(blocked, "the trunk attacks, and dodging it counts")
	check(me.state == Player.State.BODY and me.sanity >= 20.0, "without being thrown out")
	CameraRig.set_view((CameraRig.view_now() + 1) % 3)
	await _step(10, "changing the view", 3.0)
	CameraRig.set_view(0)
	check(t.scores(), "the scores appear when they are explained")
	t._unhandled_input(_enter())
	check(t._done != null and w.mouse_wanted, "and it ends with somewhere to go")
	check(w.winner == null, "nobody won")
	await _take_down()
	# Skipping every step has to work too, whoever you are at the time.
	await _stand_up()
	w.players[0].input.device = PlayerInput.Device.NETWORK
	for i in 11:
		w.tutorial._unhandled_input(_enter())
		await _secs(0.2)
	check(w.tutorial._done != null and w.players[0].state == Player.State.BODY, "every step can be skipped")
	await _take_down()
	Match.end_tutorial()
	check(Match.body_role == "athlete" and Match.map == "great" and not Match.tutorial, "and your own match settings are left alone")

func _step(n: int, what: String, most: float) -> void:
	var t := 0.0
	while w.tutorial.step < n and t < most:
		await get_tree().process_frame
		t += 1.0 / 60.0
	check(w.tutorial.step == n, "step %d is done by %s" % [n, what])
