extends Node

## How a guest's screen feels, in numbers. Two processes, with a pretend line:
##
##   NET_ROLE=host   NET_LAG=40,15,2 godot --headless --path . scenes/feeltest.tscn &
##   NET_ROLE=client NET_LAG=40,15,2 godot --headless --path . scenes/feeltest.tscn
##
## Everything here walks in a straight line at a steady speed, so a guest should
## see exactly that: every frame a step of the same size.

var world: World = null
var host := OS.get_environment("NET_ROLE") == "host"
var failures := 0
var checks := 0

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	Tuning.RESPAWN = 0.0                # it clears things out of its way
	Engine.max_fps = 60
	Net.match_started.connect(func():
		world = load("res://scenes/main.tscn").instantiate()
		add_child(world))
	if OS.has_environment("FEEL_STAIRS"):
		await _stairs()
	elif OS.has_environment("FEEL_SOAK"):
		await _soak()
	elif host:
		await _host()
	else:
		await _client()
	if not host:
		print("\n--- feel: %d checks, %d failures ---\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

## FEEL_STAIRS=1: the guest climbs a flight as the body, floats through a ceiling
## as a ghost, and watches somebody else on the stairs.
func _stairs() -> void:
	if host:
		Net.host_lobby("Host")
		while Net.count() < 2:
			await _wait(0.05)
		await _wait(0.6)
		Net.set_config("map", "great")
		Net.set_config("first_body", Net.ordered_ids()[1])
		await _wait(0.3)
		Net.start_match()
		await _wait(0.5)
		var me := world.local_player()
		me.input.device = PlayerInput.Device.NETWORK
		for o in world.objects.duplicate():
			if o is ObjClock or o is ObjDoor:
				o.destroy()
		world.host_body.global_position = world.stairs[0].foot(60.0)
		await _wait(7.0)
		var guest := world.current_body_player
		check(world.host_body.global_position.y == Tuning.STOREY, "the host has the guest upstairs")
		guest.leave_body(Vector3.RIGHT)
		guest._launch_time = 0.0
		guest.global_position = World.spot(Vector3(200, 0, 480))
		world._give_body_to(me)
		world.host_body.global_position = world.stairs[0].foot(60.0)
		await _wait(5.0)
		check(guest.global_position.y == Tuning.STOREY, "and floated up when it asked to")
		await _walk(me, 5.0)
		await _wait(5.0)
		return
	await _wait(0.4)
	Net.join_lobby("127.0.0.1", "Guest")
	while world == null:
		await _wait(0.02)
	var me := world.local_player()
	me.input.device = PlayerInput.Device.NETWORK
	me.input.net_move = Vector3.ZERO
	await _wait(2.0)
	var st := world.stairs[0]
	var body := func() -> Vector3: return world.host_body.smooth_position()
	me.input.net_move = Vector3.RIGHT              # which is up this one
	await _climb("your body on the stairs", body, st)
	await _wait(0.5)
	me.input.net_move = Vector3.ZERO
	while me.state != Player.State.GHOST:
		await get_tree().process_frame
	await _wait(1.5)
	var rises := []
	var was := me.smooth_position().y
	var t := Time.get_ticks_msec()
	me.input.net_buttons = 1 << PlayerInput.A_RISE
	while Time.get_ticks_msec() - t < 1500:
		await get_tree().process_frame
		if Time.get_ticks_msec() - t > 120:
			me.input.net_buttons = 0
		rises.append(me.smooth_position().y - was)
		was = me.smooth_position().y
	check(absf(was - Tuning.STOREY) < 0.05 and rises.max() < 0.45 and rises.min() > -0.03, "floating up a floor: at %.2f m, biggest step %.2f m, furthest back %.2f m" % [was, rises.max(), -rises.min()])
	await _climb("the host's body on them", body, st)

## Wait for somebody to go up `st`, and see that it looks like climbing.
func _climb(what: String, where: Callable, st: Stairs) -> void:
	var off := 0.0
	var back := 0
	var n := 0
	var was: Vector3 = where.call()
	var until := Time.get_ticks_msec() + 12000
	while was.y < st.head().y - 0.01 and Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var at: Vector3 = where.call()
		if st.covers(at):
			n += 1
			off = maxf(off, absf(at.y - st.height(at)))
			back += int(at.y < was.y - 0.02)
		was = at
	check(n > 20 and off < 0.1 and back <= 1 and was.y > st.head().y - 0.05,
		"%s: %d frames, never more than %.0f cm off the treads, %d steps back" % [what, n, off * 100.0, back])

## FEEL_SOAK=40: that many seconds of a full house, the guest pressing anything.
func _soak() -> void:
	var secs := float(OS.get_environment("FEEL_SOAK"))
	if host:
		Net.host_lobby("Host")
		while Net.count() < 2:
			await _wait(0.05)
		await _wait(0.6)
		Net.set_config("bots", 6)
		if OS.has_environment("FEEL_MAP"):
			Net.set_config("map", OS.get_environment("FEEL_MAP"))
		Net.set_config("bot_skill", 2)
		Net.start_match()
		await _wait(0.5)
		Tuning.WIN_BODY_SECONDS = 999.0
		var seen := 0
		for i in int(secs) + 4:
			if Net.count() < 2:
				break
			if i % 14 == 6:                  # let the guest have a go at being the body
				for p in world.players:
					p.damage_dealt = 500.0 if p.peer_id > 1 else 0.0
				world.eject_body()
			for p in world.players:         # and to get into something
				if i % 5 == 3 and p.peer_id > 1 and p.state == Player.State.GHOST:
					p.global_position = world.objects[0].global_position if world.objects[0].can_possess() else world.objects[1].global_position
			seen = maxi(seen, var_to_bytes(world._snapshot_for(Net.ordered_ids()[1])).compress(FileAccess.COMPRESSION_DEFLATE).size())
			await _wait(1.0)
		print("  biggest update sent: %d bytes, %d exchanges" % [seen, world.exchanges])
		return
	await _wait(0.4)
	Net.join_lobby("127.0.0.1", "Guest")
	while world == null:
		await _wait(0.02)
	var me := world.local_player()
	me.input.device = PlayerInput.Device.NETWORK
	await _wait(2.0)
	var from := Time.get_ticks_usec()
	var t := from
	var turn := 0.0
	var times := []
	var snaps := []
	var states := {}
	var was := Vector3.INF
	var was_state := -1
	var roles := Roles.ghost_roles()
	while Time.get_ticks_usec() - from < secs * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var ms := (now - t) / 1000.0
		t = now
		times.append(ms)
		turn -= ms / 1000.0
		if turn <= 0.0:
			turn = randf_range(0.1, 0.8)
			var a := randf() * TAU
			me.input.net_move = Vector3(cos(a), 0, sin(a)) * (0.0 if randf() < 0.15 else 1.0)
			me.input.net_aim = Vector3(sin(a), 0, cos(a))
			me.input.net_span = randf() * 8.0
			me.input.net_buttons = [0, 0, 1, 1, 2, 4, 8, 8][randi() % 8]
		states[me.state] = true
		var at := world.host_body.smooth_position() if me.state == Player.State.BODY else me.smooth_position()
		# Nothing walks this fast. A mirror or Teleport goes further; a stutter does not.
		var gone := World.flat_dist(at, was) if was != Vector3.INF else 0.0
		if me.state == was_state and me.state != Player.State.POSSESSING and gone > 0.12 + 16.0 * ms / 1000.0 and gone < NetView.JUMP:
			snaps.append("%.2f m" % gone)
		was = at
		was_state = me.state
	times.sort()
	check(snaps.size() <= int(secs / 10.0), "no jolts in %d frames %s" % [times.size(), snaps])
	check(times[int(times.size() * 0.99)] < 34.0, "frames: typical %.0f ms, 99 in 100 under %.0f, worst %.0f" % [times[times.size() / 2], times[int(times.size() * 0.99)], times[-1]])
	check(states.size() == 3, "it has been a ghost, furniture and the body")

func _walk(p: Player, secs: float) -> void:
	p.input.device = PlayerInput.Device.NETWORK
	p.input.net_move = Vector3.RIGHT
	await _wait(secs)
	p.input.net_move = Vector3.ZERO

func _host() -> void:
	Net.host_lobby("Host")
	while Net.count() < 2:
		await _wait(0.05)
	await _wait(0.6)
	Net.set_config("first_body", Net.ordered_ids()[1])
	await _wait(0.3)
	Net.start_match()
	await _wait(0.5)
	var me := world.local_player()
	me.input.device = PlayerInput.Device.NETWORK
	# A clear run down the middle of the house.
	for o in world.objects.duplicate():
		if o is ObjClock or o is ObjDoor:
			o.destroy()
	world.host_body.global_position = Manor.du(70, 465)
	await _wait(12.5)
	# Now the guest is the ghost, and watches.
	Net.players.values()[0].ready = false
	world.current_body_player.leave_body(Vector3.RIGHT)
	world.current_body_player._launch_time = 0.0
	world.current_body_player.global_position = Vector3(3, 0, 3)
	world._give_body_to(me)
	world.host_body.global_position = Manor.du(70, 465)
	await _wait(1.0)
	await _walk(me, 5.0)
	await _wait(12.0)

## Follow something for a while: how even its steps are.
func _watch(what: String, where: Callable, secs: float, most_uneven: float) -> void:
	var steps := []
	# Start on a fresh frame, or the first step is always nothing.
	await get_tree().process_frame
	var was: Vector3 = where.call()
	var t := Time.get_ticks_usec()
	var from := t
	while Time.get_ticks_usec() - from < secs * 1e6:
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var at: Vector3 = where.call()
		steps.append((at.x - was.x) / maxf((now - t) / 1e6, 0.001))
		was = at
		t = now
	var mean: float = steps.reduce(func(a, b): return a + b, 0.0) / steps.size()
	var spread := sqrt(steps.reduce(func(a, b): return a + (b - mean) ** 2, 0.0) / steps.size())
	var stalls := steps.filter(func(v): return v < mean * 0.3).size()
	var jumps := steps.filter(func(v): return v > mean * 1.8).size()
	check(mean > 1.0 and spread / mean < most_uneven and stalls + jumps <= steps.size() * 0.02,
		"%s: %.1f m/s, uneven by %d%%, %d stalls and %d jumps in %d frames" % [what, mean, roundi(100.0 * spread / mean), stalls, jumps, steps.size()])

## From pressing a key to seeing it, in milliseconds.
func _lag(what: String, me: Player, where: Callable, most: float) -> void:
	me.input.net_move = Vector3.ZERO
	await _wait(0.7)
	var was: Vector3 = where.call()
	var t := Time.get_ticks_usec()
	me.input.net_move = Vector3.RIGHT
	while (where.call() as Vector3).distance_to(was) < 0.05 and Time.get_ticks_usec() - t < 1e6:
		await get_tree().process_frame
	var ms := (Time.get_ticks_usec() - t) / 1000.0
	check(ms < most, "%s: moves %d ms after the key" % [what, roundi(ms)])

func _client() -> void:
	await _wait(0.4)
	Net.join_lobby("127.0.0.1", "Guest")
	while world == null:
		await _wait(0.02)
	var me := world.local_player()
	me.input.device = PlayerInput.Device.NETWORK
	me.input.net_move = Vector3.ZERO
	await _wait(1.2)
	var body := func() -> Vector3: return world.host_body.smooth_position()
	var ghost := func() -> Vector3: return me.smooth_position()
	print("\n--- being the body ---")
	await _lag("your body", me, body, 70.0)
	await _wait(0.4)
	await _watch("your body", body, 2.5, 0.15)
	# Into the furniture and along the walls, where guessing is hardest.
	me.input.net_move = Vector3(0.5, 0, -0.85)
	var back := 0
	var was: Vector3 = body.call()
	var until := Time.get_ticks_msec() + 2500
	while Time.get_ticks_msec() < until:
		await get_tree().process_frame
		var at: Vector3 = body.call()
		if at.z > was.z + 0.03 or at.x < was.x - 0.03:
			back += 1
		was = at
	check(back <= 2, "pushing against walls does not make it shiver (%d steps back)" % back)
	me.input.net_buttons = 1
	me.input.net_move = Vector3.LEFT
	await _wait(0.12)
	me.input.net_buttons = 0
	var rolling: float = world.host_body.velocity.length()
	check(rolling > Tuning.ROLL_SPEED * Tuning.MOVE_SPEED * 0.9 and world.host_body.invulnerable(), "a dodge rolls at once")
	me.input.net_move = Vector3.ZERO
	await _wait(1.4)
	check(world.host_body.dodge_cooldown() > 1.0 and world.host_body.dodge_cooldown() < 4.6, "its cooldown is shown as the host has it (%.1f)" % world.host_body.dodge_cooldown())
	var said: Array = world.view._queue[-1].b
	var gap := World.flat_dist(body.call(), Vector3(said[0], 0, said[1]))
	check(gap < 0.06, "and we end up where the host says (%.0f cm out)" % (gap * 100.0))
	while world.current_body_player == me:
		await _wait(0.02)
	print("\n--- being a ghost, watching somebody else be the body ---")
	await _wait(1.6)
	await _watch("their body", body, 3.0, 0.15)
	await _wait(1.0)
	await _lag("your ghost", me, ghost, 70.0)
	await _wait(0.4)
	await _watch("your ghost", ghost, 2.5, 0.15)
	# And back the other way, as fast as a ghost goes, but not as far as the mirror.
	me.input.net_move = Vector3.LEFT
	me.input.net_buttons = 1 << PlayerInput.A_RUN
	await _wait(0.4)
	await _watch("your ghost, rushing", func() -> Vector3: return -me.smooth_position(), 1.0, 0.15)
	me.input.net_buttons = 0
