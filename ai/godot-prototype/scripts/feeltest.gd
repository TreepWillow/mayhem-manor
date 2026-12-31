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
	Engine.max_fps = 60
	Net.match_started.connect(func():
		world = load("res://scenes/main.tscn").instantiate()
		add_child(world))
	if host:
		await _host()
	else:
		await _client()
	if not host:
		print("\n--- feel: %d checks, %d failures ---\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _wait(s: float) -> void:
	await get_tree().create_timer(s, true, false, true).timeout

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
