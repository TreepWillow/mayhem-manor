extends Node

## Headless checks for a house with more than one floor: the stairs, ghosts going
## through ceilings, and nothing reaching from one storey to another.
##
##   godot --headless --path . --fixed-fps 60 scenes/floortest.tscn

var failures := 0
var checks := 0
var w: World
var g: Player
var b: Player

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _ticks(n: int) -> void:
	for i in n:
		await get_tree().physics_frame

func _put(at: Vector3) -> void:
	w.host_body.global_position = at
	w.host_body.velocity = Vector3.ZERO
	b.sanity = 100.0
	b.body_time = 0.0

## Walk the body along a path with its own keys. Seconds taken, or -1 if stuck.
func _walk(path: Array, limit := 12.0) -> float:
	var t := 0.0
	for p in path:
		while World.plan_dist(w.host_body.global_position, p) > 0.3:
			b.input.net_move = World.flat(p - w.host_body.global_position).normalized()
			b.sanity = 100.0
			b.body_time = 0.0
			await get_tree().physics_frame
			t += 1.0 / 60.0
			if t > limit:
				b.input.net_move = Vector3.ZERO
				return -1.0
	b.input.net_move = Vector3.ZERO
	return t

func _press(p: Player, action: int, secs: float) -> void:
	p.input.net_buttons = 1 << action
	await get_tree().process_frame
	await get_tree().process_frame
	p.input.net_buttons = 0
	await _ticks(int(secs * 60.0))

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	Match.map = "great"
	w = World.new()
	w.forced_devices = [-3, -3, -3] as Array[int]
	add_child(w)
	await _ticks(3)
	b = w.current_body_player
	for p in w.players:
		if p != b:
			g = p
	for o in w.objects:                      # furniture is tested elsewhere
		if o is ObjDoor:
			o._broken = true
			o.open = true
	var H := Tuning.STOREY
	check(w.floors.size() == 4 and w.rooms.size() == 40, "%d floors, %d rooms" % [w.floors.size(), w.rooms.size()])

	print("\n--- stairs ---")
	for st in w.stairs:
		var name_: String = "%s to %s" % [w.room_at(st.foot()), w.room_at(st.head())]
		_put(st.foot())
		var up := await _walk(st.steps())
		var top := w.host_body.global_position.y
		var steps: Array = st.steps()
		steps.reverse()
		var down := await _walk(steps)
		check(up > 0.0 and down > 0.0 and is_equal_approx(top, (st.from + 1) * H) and is_equal_approx(w.host_body.global_position.y, st.from * H),
			"%s: up in %.1f s, down in %.1f s" % [name_, up, down])
	var leaks := []
	for st in w.stairs:
		var side := Vector3(st.up.orthogonal().x, 0, st.up.orthogonal().y)
		for lvl in [0, 1]:
			for end in [-1.0, 0.0, 1.0]:
				for k in [-1.0, 1.0]:
					# Shove at it from each side, and from the wrong end.
					var mid: Vector3 = st.foot(-st.length * (0.5 + end * 0.3))
					mid.y = (st.from + lvl) * H
					var out: float = st.width() * Tuning.S / 2.0 + 0.5
					var from: Vector3 = mid + side * k * out
					if not w.nav.is_open(from + side * k * 0.2):
						continue
					_put(from)
					b.input.net_move = -side * k
					await _ticks(40)
					if absf(w.host_body.global_position.y - mid.y) > 0.01 or st.covers(w.host_body.global_position):
						leaks.append([w.room_at(from), lvl, end, k])
			var wrong: Vector3 = st.head() if lvl == 0 else st.foot()
			wrong.y = (st.from + lvl) * H
			if w.nav.is_open(wrong):
				_put(wrong)
				b.input.net_move = Vector3(st.up.x, 0, st.up.y) * (-1.0 if lvl == 0 else 1.0)
				await _ticks(40)
				if absf(w.host_body.global_position.y - wrong.y) > 0.01 or st.covers(w.host_body.global_position):
					leaks.append([w.room_at(wrong), lvl, "end"])
	b.input.net_move = Vector3.ZERO
	check(leaks.is_empty(), "there is no other way on or off them %s" % [leaks])

	print("\n--- finding the way ---")
	var from := World.spot(Vector3(700, 0, 220))
	var to := World.spot(Vector3(420, 3, 800))
	_put(from)
	var path := w.nav.path(from, to)
	var secs := await _walk(Array(path), 60.0)
	check(secs > 0.0 and w.room_at(w.host_body.global_position) == "Sewing Loft", "cellar to attic on foot, %.0f s" % secs)
	var lost := []
	for st in w.stairs:
		for q in [0.2, 0.5, 0.8]:
			var on: Vector3 = st.foot(0.0).lerp(st.head(0.0), q)
			for goal in [from, to]:
				_put(on)
				if await _walk(Array(w.nav.path(on, goal)), 60.0) < 0.0 or not w.host_body.global_position.distance_to(goal) < 1.0:
					lost.append([w.room_at(st.foot()), q, goal.y])
	check(lost.is_empty(), "or starting from half-way up any stairs %s" % [lost])

	print("\n--- ghosts and ceilings ---")
	_put(World.spot(Vector3(800, 1, 740)))
	g.global_position = World.spot(Vector3(200, 0, 480))
	await _press(g, PlayerInput.A_SINK, 0.7)
	check(is_zero_approx(g.position.y), "there is nothing under the cellars")
	for n in 3:
		await _press(g, PlayerInput.A_RISE, 0.7)
		check(is_equal_approx(g.position.y, (n + 1) * H), "up to the %s" % w.room_at(g.position))
	await _press(g, PlayerInput.A_RISE, 0.7)
	check(is_equal_approx(g.position.y, 3 * H), "and not out through the roof")
	await _press(g, PlayerInput.A_SINK, 0.7)
	check(is_equal_approx(g.position.y, 2 * H), "and down again")
	var flight := w.stairs[2]
	g.global_position = flight.foot()
	g.input.net_move = Vector3(flight.up.x, 0, flight.up.y)
	await _ticks(100)
	g.input.net_move = Vector3.ZERO
	check(is_equal_approx(g.position.y, 2 * H), "a ghost can take the stairs as well")
	b.input.net_buttons = 0
	_put(World.spot(Vector3(800, 1, 740)))
	await _press(b, PlayerInput.A_RISE, 0.5)
	check(is_equal_approx(w.host_body.position.y, H), "the body cannot do that")

	print("\n--- one floor cannot reach another ---")
	var hurt := []
	var tried := 0
	for o in w.objects.duplicate():
		if not is_instance_valid(o) or o is ObjDoor or o is ObjMirror:
			continue
		var s := World.storey_of(o.position.y)
		for by in [-1, 1]:
			if not is_instance_valid(o) or s + by < 0 or s + by > 3:
				continue
			var at: Vector3 = o.anchor() + o.faces() * 1.2 + Vector3(0, by * H, 0)
			at.y = (s + by) * H
			if w.stairs.any(func(st): return st.covers(at)) or not w.nav.is_open(at):
				continue
			_put(at)
			o.unhaunt()
			g.release_object()
			o.occupant = null
			g.possessed = o
			g.state = Player.State.POSSESSING
			o.on_possessed(g)
			tried += 1
			var kind: String = o.display_name
			o.primary(o.faces())
			await _ticks(3)
			if is_instance_valid(o) and (o is ObjPainting or o is ObjBookshelf):
				o.secondary(o.faces())
			b.sanity = 100.0
			var low := 100.0
			for i in 60:
				await get_tree().physics_frame
				low = minf(low, b.sanity)
				b.sanity = minf(100.0, b.sanity + Tuning.BODY_PASSIVE_DRAIN / 60.0)
			if low < 99.0 or absf(w.host_body.position.y - at.y) > 0.1:
				hurt.append([kind, s, by, low])
			g.release_object()
			g.state = Player.State.GHOST
	check(hurt.is_empty(), "%d attacks from the floor above or below, none land %s" % [tried, hurt.slice(0, 6)])

	print("\n%d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
