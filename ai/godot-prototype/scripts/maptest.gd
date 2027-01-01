extends Node

## Headless checks for every floor plan and every possessable in the catalogue.
##
##   godot --headless --path . scenes/maptest.tscn
##
## MAP=nursery checks one plan only. Exits non-zero on any failure.

var failures := 0
var checks := 0
var w: World
var ghost: Player

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	var only := OS.get_environment("MAP")
	for id in Maps.ORDER:
		if only.is_empty() or only == id:
			await _open(id)
			print("\n--- %s ---" % Maps.get_map(id).name)
			_plan_checks()
			await _close()
	if only.is_empty():
		await _objects()
		for id in Maps.ORDER:
			await _returns(id)
	print("\n=====================================\n%d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)

func _open(id: String) -> void:
	Match.map = id
	w = World.new()
	w.forced_devices = [0, 1, 2] as Array[int]
	add_child(w)
	for i in 3:
		await get_tree().physics_frame
	for p in w.players:
		if p.state != Player.State.BODY:
			ghost = p

func _close() -> void:
	w.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

# ---------------------------------------------------------------------------
# Floor plans
# ---------------------------------------------------------------------------

func _plan_checks() -> void:
	var where := func(o) -> String:
		return "%s %d(%d,%d)" % [o.display_name, World.storey_of(o.global_position.y), o.global_position.x / Tuning.S, o.global_position.z / Tuning.S]
	var spot := func(o) -> Vector2:
		return Vector2(o.global_position.x, o.global_position.z) / Tuning.S

	var bare := []
	var one_way := []
	var no_theme := []
	for r in w.rooms:
		if not w.objects.any(func(o): return not o is ObjDoor and World.storey_of(o.position.y) == r.storey and (r.rect as Rect2).grow(2).has_point(spot.call(o))):
			bare.append(r.name)
		var ways := w.floors[r.storey].doorways.filter(func(d): return (d.rect as Rect2).grow(3).intersects(r.rect))
		if ways.size() < 2:
			one_way.append(r.name)
		if not Manor.THEME.has(r.name):
			no_theme.append(r.name)
	check(bare.is_empty(), "every room has something to possess %s" % [bare])
	check(one_way.is_empty(), "every room has two ways out %s" % [one_way])
	check(no_theme.is_empty(), "every room has its own look %s" % [no_theme])

	# Walk it with every door shut, from where the body starts.
	var stand := func(at: Vector3) -> bool:
		return not w.nav.path(w.host_body.global_position, at).is_empty()
	var sealed := w.rooms.filter(func(r):
		var c: Vector2 = r.rect.get_center()
		return not stand.call(World.spot(Vector3(c.x, r.storey, c.y)))).map(func(r): return r.name)
	check(sealed.is_empty(), "the body can walk to every room %s" % [sealed])
	check(w.host_body.global_position.distance_to(w.front_door) > 1.0 and stand.call(w.front_door), "it can reach the front door")
	check(w.nav.is_open(w.host_body.global_position), "it starts somewhere it can stand")

	var in_wall := []
	var in_door := []
	var jammed := []
	for o in w.objects:
		if o is ObjDoor:
			continue
		var p: Vector2 = spot.call(o)
		var fl := w.floors[World.storey_of(o.position.y)]
		for s in fl.solids:
			if (s as Rect2).grow(-1.0).has_point(p):
				in_wall.append(where.call(o))
		for d in fl.doorways:
			if (d.rect as Rect2).grow(6).has_point(p):
				in_door.append(where.call(o))
		for q in w.objects:
			if q != o and not q is ObjDoor and World.level(q.position, o.position) and p.distance_to(spot.call(q)) < 30.0 and q.net_index > o.net_index:
				jammed.append("%s / %s" % [where.call(o), where.call(q)])
	check(in_wall.is_empty(), "nothing is stuck inside a wall or a table %s" % [in_wall])
	check(in_door.is_empty(), "nothing is parked in a doorway %s" % [in_door])
	check(jammed.is_empty(), "nothing is standing in anything else %s" % [jammed])

	# Hung things: wall behind, floor in front.
	var loose := []
	for o in w.objects:
		if o is ObjMirror or o is ObjPainting or o is ObjWindow:
			var out := Vector2(sin(o.yaw), cos(o.yaw))
			var back: Vector2 = spot.call(o) - out * 6.0
			var walled := w.floors[World.storey_of(o.position.y)].walls.any(func(r): return (r as Rect2).has_point(back))
			var front: Vector2 = spot.call(o) + out * 36.0
			if not walled or not w.nav.is_open(World.spot(Vector3(front.x, World.storey_of(o.position.y), front.y))):
				loose.append(where.call(o))
	check(loose.is_empty(), "mirrors, paintings and windows hang on walls with room in front %s" % [loose])

	var pairs := {}
	for o in w.objects:
		if o is ObjMirror:
			pairs[o.extra] = pairs.get(o.extra, 0) + 1
	check(pairs.size() >= 2 and pairs.values().all(func(n): return n == 2), "mirrors come in pairs %s" % [pairs])
	check(w.objects.filter(func(o): return o is ObjPainting).size() >= 2, "a painting always has another to lead to")
	check(w.map.spawns.all(func(v): return not w.room_at(World.spot(v)).is_empty()), "ghosts start in rooms")
	var kinds := {}
	for o in w.objects:
		kinds[o.display_name] = kinds.get(o.display_name, 0) + 1
	print("        %d things: %s" % [w.objects.size(), kinds])

# ---------------------------------------------------------------------------
# What each thing does
# ---------------------------------------------------------------------------

const STEP := 1.0 / 60.0

## Use up or break one of everything that can be, and wait.
func _returns(id: String) -> void:
	await _open(id)
	print("\n--- %s: used up, and back ---" % Maps.get_map(id).name)
	_body_to(Vector3(-50, 0, -50))                # out of everybody's way
	var gone := {}                                # net_index -> [script, where, turned]
	var later := func(s: float) -> void:
		for i in roundi(s * 10.0):
			w._tick_returns(0.1)
		await get_tree().process_frame
		await get_tree().process_frame
	for script in [ObjCandle, ObjDishes, ObjBookshelf, ObjDresser, ObjPainting, ObjWindow, ObjDoor]:
		var o := _first(script)
		if o == null:
			continue
		gone[o.net_index] = [script, o.position, o.yaw]
		match script:
			ObjWindow: o.spent = true
			ObjDoor: o._broken = true
			ObjBookshelf, ObjDresser: o._fall_over()
			_: o.destroy()
	var count := w._by_net_index.size()
	await later.call(Tuning.RESPAWN - 3.0)
	check(gone.keys().all(func(i): return not is_instance_valid(w._by_net_index[i]) or not w._by_net_index[i].can_possess()), "%d used-up things are no use for a while" % gone.size())
	await later.call(6.0)
	var bad := []
	for i in gone:
		var o = w._by_net_index[i]
		if not is_instance_valid(o) or o.net_index != i or not o.can_possess() or not w.objects.has(o) or not is_instance_of(o, gone[i][0]) \
				or o.position != gone[i][1] or o.yaw != gone[i][2] or o.used_up():
			bad.append(i)
	check(bad.is_empty() and w.objects.size() == count and w._wrecked.is_empty(), "then every one is back where it was, as good as new %s" % [bad])
	var shelf: ObjBookshelf = _first(ObjBookshelf)
	if shelf != null:
		shelf.books = 0
		await later.call(Tuning.RESPAWN + 0.2)
		check(shelf == _first(ObjBookshelf) and shelf.books == Tuning.SHELF_MAGAZINE, "an empty shelf fills up again")
		var at := shelf.position
		var i := shelf.net_index
		shelf.destroy()
		_body_to(at + Vector3(0.5, 0, 0.5))
		await later.call(Tuning.RESPAWN + 5.0)
		check(w._wrecked == [i], "nothing comes back on top of the body")
		_body_to(Vector3(-50, 0, -50))
		await later.call(0.2)
		check(w._wrecked.is_empty(), "it waits until the body has moved off")
	Tuning.RESPAWN = 0.0
	_first(ObjCandle if _first(ObjCandle) != null else ObjPainting).destroy()
	await later.call(200.0)
	check(w._wrecked.size() == 1, "and set to 0, gone is gone")
	Tuning.RESPAWN = 30.0
	await _close()

func _first(script: Script) -> Possessable:
	for o in w.objects:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and is_instance_of(o, script):
			return o
	return null

func _haunt(o: Possessable) -> void:
	if ghost.possessed != null:
		ghost.release_object()
	o.on_possessed(ghost)
	ghost.possessed = o
	ghost.state = Player.State.POSSESSING

func _body_to(at: Vector3) -> void:
	w.host_body.global_position = World.flat(at)
	w.host_body.velocity = Vector3.ZERO

## Drive one object by hand for `s` seconds, so nothing else moves meanwhile.
func _run(o: Possessable, s: float, each := Callable()) -> void:
	for i in ceili(s / STEP):
		if not is_instance_valid(o) or o.is_queued_for_deletion():
			return
		if each.is_valid():
			each.call()
		o._process(STEP)

func _hp() -> float:
	return w.current_body_player.sanity

func _objects() -> void:
	for id in ["nursery", "cellars"]:
		await _open(id)
		w.process_mode = Node.PROCESS_MODE_DISABLED       # only what _run drives
		w.current_body_player.sanity = 100.0
		print("\n--- what each object does (%s) ---" % id)
		if id == "nursery":
			await _nursery_objects()
		else:
			await _cellar_objects()
		await _close()

func _ahead(o: Possessable, m: float) -> Vector3:
	return o.global_position + Vector3(sin(o.yaw), 0, cos(o.yaw)) * m

func _nursery_objects() -> void:
	# Doll
	var doll: ObjDoll = _first(ObjDoll)
	doll.position = Vector3(372, 0, 232) * Tuning.S
	_haunt(doll)
	var from := doll.position
	doll.steer(Vector3.RIGHT, STEP)
	check(doll.position == from, "a doll cannot move until it is told to walk")
	doll.primary(Vector3.RIGHT)
	_run(doll, 1.0, func(): doll.steer(Vector3.LEFT, STEP))
	check(absf(doll.position.distance_to(from) - Tuning.DOLL_SPEED * Tuning.MOVE_SPEED) < 0.4, "the doll walks (%.1f m in a second)" % doll.position.distance_to(from))
	_run(doll, 2.2, func(): doll.steer(Vector3.LEFT, STEP))
	check(doll.position.x >= Tuning.WALL + 0.25, "and is stopped by walls")
	check(not doll.walking() and not doll.is_ready(), "after 3 s it has to rest")
	_run(doll, Tuning.DOLL_WALK_CD + 0.1)
	check(doll.is_ready(), "for 5 s")
	_body_to(doll.position + Vector3(1.0, 0, 0))
	var hp := _hp()
	doll.secondary(Vector3.RIGHT)
	check(not doll.incoming_attack().is_empty(), "a raised knife can be seen coming")
	_run(doll, 0.4)
	check(is_equal_approx(hp - _hp(), Tuning.DOLL_DAMAGE), "the knife cuts someone close (%.0f)" % (hp - _hp()))
	doll.secondary(Vector3.RIGHT)
	check(doll._slash <= 0.0, "and then needs 2 s")
	_run(doll, 2.1)
	hp = _hp()
	doll.secondary(Vector3.LEFT)
	_run(doll, 0.4)
	check(is_equal_approx(hp, _hp()), "it misses someone behind it")

	# Chair
	var chair: ObjChair = _first(ObjChair)
	_haunt(chair)
	_body_to(_ahead(chair, 2.4))
	hp = _hp()
	chair.primary(World.flat(w.host_body.global_position - chair.global_position))
	_run(chair, 1.0)
	check(is_equal_approx(hp - _hp(), Tuning.CHAIR_DAMAGE), "a chair lunges and hits (%.0f)" % (hp - _hp()))

	# Rug
	var rug: ObjRug = _first(ObjRug)
	_haunt(rug)
	_body_to(_ahead(rug, 2.0))
	hp = _hp()
	rug.primary(Vector3.ZERO)
	_run(rug, 1.0)
	check(rug.out and is_equal_approx(hp - _hp(), Tuning.RUG_DAMAGE), "a rug unrolls and hits once (%.0f)" % (hp - _hp()))
	_run(rug, 3.1)
	rug.primary(Vector3.ZERO)
	_run(rug, 1.0)
	check(not rug.out and is_equal_approx(hp - _hp(), Tuning.RUG_DAMAGE * 2), "and hits again rolling up")

	# Window
	var win: ObjWindow = _first(ObjWindow)
	_haunt(win)
	_body_to(_ahead(win, 2.5))
	hp = _hp()
	win.primary(Vector3.ZERO)
	_run(win, 1.0)
	check(is_equal_approx(hp - _hp(), Tuning.WINDOW_DAMAGE), "a window cuts whoever is in front (%.0f)" % (hp - _hp()))
	check(win.spent and not win.can_possess() and ghost.possessed == null, "once: it is empty and will not take another ghost")

	# Piano
	var piano: ObjPiano = _first(ObjPiano)
	_haunt(piano)
	w.current_body_player.sanity = 100.0
	_body_to(piano.global_position + Vector3(0, 0, 2.5))
	hp = _hp()
	piano.primary(Vector3.ZERO)
	_run(piano, 0.8)
	check(is_equal_approx(hp, _hp()), "a piano winds up first")
	_run(piano, 1.0)
	check(is_equal_approx(hp - _hp(), Tuning.PIANO_DAMAGE), "then its ring hits everyone near (%.0f)" % (hp - _hp()))
	var blind := 0
	for i in 24:
		var at := piano.global_position + Vector3(cos(i * TAU / 24.0), 0, sin(i * TAU / 24.0)) * 2.0
		if w.nav.is_open(at) and w.room_at(at) == w.room_at(piano.global_position) and not w.open_between(piano.global_position, at):
			blind += 1
	check(blind == 0, "from any side of it")
	_run(piano, 5.0)
	_body_to(piano.global_position + Vector3(0, 0, Tuning.PIANO_RADIUS + 1.0))
	hp = _hp()
	piano.primary(Vector3.ZERO)
	_run(piano, 2.0)
	check(is_equal_approx(hp, _hp()), "and nobody further off")

	# Lamp
	var lamp: ObjLamp = _first(ObjLamp)
	_haunt(lamp)
	_body_to(lamp.global_position + Vector3(0, 0, 30))
	lamp.primary(Vector3.ZERO)
	check(w.dim_left == 0.0, "a lamp does nothing to a body far away")
	_run(lamp, Tuning.LAMP_CD + 0.1)
	_body_to(lamp.global_position + Vector3(0, 0, 3))
	lamp.primary(Vector3.ZERO)
	check(is_equal_approx(w.dim_left, Tuning.LAMP_DARK_TIME) and not lamp.is_ready(), "near, it blinds the body for 3 s, then needs 10")

	# Mirrors
	var mirror: ObjMirror = _first(ObjMirror)
	var into := func(m: ObjMirror):
		w.warp_cd = 0.0
		_body_to(_ahead(m, 0.45))
		w.host_body.velocity = -m.out_dir() * 3.0
		m._process(STEP)
	var nearest := func() -> ObjMirror:
		var best: ObjMirror = null
		for o in w.objects:
			if o is ObjMirror and (best == null or o.dist_to_body() < best.dist_to_body()):
				best = o
		return best
	into.call(mirror)
	var got: ObjMirror = nearest.call()
	check(got != mirror and got.extra == mirror.extra, "a mirror leads to its partner of the same colour")
	w.host_body.velocity = got.out_dir() * -3.0
	_body_to(_ahead(got, 0.45))
	w.host_body.velocity = got.out_dir() * -3.0
	got._process(STEP)
	check(nearest.call() == got, "and does not throw you straight back")
	_haunt(mirror)
	var wrong := true
	for i in 8:
		into.call(mirror)
		wrong = wrong and nearest.call().extra != mirror.extra
	check(wrong, "with a ghost inside it leads somewhere else")

	# ...and for ghosts
	ghost.release_object()
	ghost.input = PlayerInput.new(PlayerInput.Device.NETWORK)
	_body_to(_ahead(mirror, 3.0))
	var body_was := w.host_body.global_position
	var drift := func(m: ObjMirror, going: float):
		ghost.global_position = _ahead(m, 0.45)
		ghost.input.net_move = m.out_dir() * going
		m._process(STEP)
	var ghost_at := func() -> ObjMirror:
		for o in w.objects:
			if o is ObjMirror and World.flat_dist(o.global_position, ghost.global_position) < 1.4:
				return o
		return null
	ghost.warp_cd = 0.0
	drift.call(mirror, 0.0)
	check(ghost_at.call() == mirror, "a ghost can hang about in front of a mirror")
	drift.call(mirror, -1.0)
	check(ghost_at.call() != mirror and ghost_at.call().extra == mirror.extra, "drifting into the glass takes it to the partner")
	check(w.host_body.global_position == body_was, "and leaves the body where it was")
	drift.call(ghost_at.call(), -1.0)
	check(ghost_at.call().extra == mirror.extra and ghost.warp_cd > 0.0, "it is not thrown straight back either")
	ghost.global_position = _ahead(mirror, -0.3)
	ghost.warp_cd = 0.0
	ghost.input.net_move = mirror.out_dir()
	mirror._process(STEP)
	check(ghost.global_position.distance_to(_ahead(mirror, -0.3)) < 0.01, "coming through the wall behind one is not using it")
	ghost.global_position = mirror.global_position
	check(ghost.nearest_possessable() == mirror, "and it can still be possessed (%s, %s)" % [ghost.nearest_possessable(), mirror.occupant])

	# Painting
	var pic: ObjPainting = _first(ObjPainting)
	_haunt(pic)
	_body_to(_ahead(pic, 0.5))
	w.warp_cd = 0.0
	pic._process(STEP)
	check(pic.dist_to_body() < 1.0, "a painting on the wall is only a painting")
	pic.secondary(Vector3.ZERO)
	pic._process(STEP)
	var other := pic.others().any(func(o): return o.dist_to_body() < 2.2)
	check(pic.dist_to_body() > 2.0 and other, "opened, it throws the body out of another one")
	_run(pic, 3.1)
	check(pic._portal <= 0.0 and pic._portal_cd > 6.0, "for 3 s, then 10 s of nothing")
	pic.primary(Vector3.ZERO)
	_run(pic, 1.0, func(): pic.steer(pic.out_dir(), STEP))
	_run(pic, 2.5)
	await get_tree().physics_frame
	await get_tree().physics_frame
	pic._process(STEP)
	check(not pic.hung and not pic._shape.disabled, "walked off the wall, it blocks the way")
	for i in Tuning.PAINTING_BREAK_HITS:
		pic.on_bumped()
	check(pic.is_queued_for_deletion() and ghost.possessed == null, "until it is broken, which throws its ghost out")

	# Dresser
	var dr: ObjDresser = _first(ObjDresser)
	_haunt(dr)
	var shirts := dr.books
	dr.primary(Vector3(0, 0, 1))
	_run(dr, 0.6)
	check(dr.books == shirts - 1 and w._books.size() == 1 and w._books[0].kind == Book.SHIRT, "a dresser throws shirts, and has one fewer")

func _cellar_objects() -> void:
	# Barrel, down the length of the north tunnel
	var barrel: ObjBarrel = _first(ObjBarrel)
	_haunt(barrel)
	barrel.position = Vector3(410, 0, 256) * Tuning.S
	_body_to(Vector3(780, 0, 256) * Tuning.S)
	var hp := _hp()
	barrel.primary(Vector3.RIGHT)
	check(not barrel.can_release(), "nobody climbs out of a barrel in motion")
	_run(barrel, 2.5)
	check(is_equal_approx(hp - _hp(), Tuning.BARREL_DAMAGE), "a barrel rolls nine metres down a tunnel and hits (%.0f)" % (hp - _hp()))
	check(barrel.dist_to_body() < 1.2, "and stops there")
	_run(barrel, 3.1)
	_body_to(Vector3(1400, 0, 800) * Tuning.S)
	barrel.primary(Vector3.LEFT)
	_run(barrel, 5.0)
	check(absf(barrel.position.x / Tuning.S - 376.0) < 24.0, "with nobody in the way it goes until it finds a wall")

	# Dishes
	var dish: ObjDishes = _first(ObjDishes)
	_haunt(dish)
	dish.primary(Vector3.RIGHT)
	_run(dish, 1.9)
	check(w._books.is_empty(), "dishes hang in the air for 2 s")
	_run(dish, 0.2)
	check(w._books.size() == ObjDishes.PER_VOLLEY, "then all go at once (%d)" % w._books.size())
	_run(dish, 1.2)
	dish.primary(Vector3.RIGHT)
	_run(dish, 2.2)
	check(dish.is_queued_for_deletion() and ghost.possessed == null, "after the second volley there is nothing left")

	# Candles
	var candle: ObjCandle = _first(ObjCandle)
	_haunt(candle)
	candle.secondary(Vector3.RIGHT)
	check(candle._flame <= 0.0, "a candle cannot breathe fire until it is alight")
	candle.primary(Vector3.RIGHT)
	_run(candle, 4.8)
	check(not candle.is_queued_for_deletion() and not candle.can_release(), "lit, it lasts five seconds and holds its ghost")
	_run(candle, 0.4)
	check(candle.is_queued_for_deletion() and ghost.possessed == null, "then it has melted")
	await get_tree().process_frame
	candle = _first(ObjCandle)
	_haunt(candle)
	candle.position = Vector3(700, 0, 256) * Tuning.S
	_body_to(Vector3(780, 0, 256) * Tuning.S)
	hp = _hp()
	candle.primary(Vector3.RIGHT)
	candle.secondary(Vector3.RIGHT)
	_run(candle, 0.5)
	check(is_equal_approx(hp - _hp(), Tuning.CANDLE_DAMAGE) and candle.is_queued_for_deletion(), "its flame hits (%.0f) and uses it up" % (hp - _hp()))
