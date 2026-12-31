extends Node

## Headless self-test for the rules that the design notes actually specify.
##
##   godot --headless --path . scenes/selftest.tscn
##
## This is not a unit-test framework, it is a smoke test: it stands up a real
## World and drives it, so it catches "the loop is wired wrong" rather than
## "this function returns the wrong float".

var failures := 0
var checks := 0

func check(cond: bool, what: String) -> void:
	checks += 1
	if cond:
		print("  ok    %s" % what)
	else:
		failures += 1
		print("  FAIL  %s" % what)

func _ready() -> void:
	await get_tree().process_frame
	# Assert against the numbers tuning.gd compiles in, never against whatever
	# a playtester last left in the Settings menu.
	Settings.ignore_saved = true
	var w := World.new()
	# Four "players" on dummy gamepad ids, so succession has real contention.
	w.forced_devices = [0, 1, 2, 3] as Array[int]
	add_child(w)
	await get_tree().process_frame

	print("\n--- setup ---")
	check(w.players.size() == 4, "4 players spawned")
	check(w.objects.size() > 0, "%d possessables built" % w.objects.size())
	check(w.current_body_player != null, "someone starts with the body")
	check(w.host_body.controller == w.current_body_player, "host body points at that player")
	for p in w.players:
		if p.state == Player.State.BODY:
			# The body has already been draining for a frame or two.
			check(p.sanity <= Tuning.SANITY_START and p.sanity > Tuning.SANITY_START - 1.0,
				"%s starts at %d sanity and is already draining" % [p.label(), int(Tuning.SANITY_START)])
		else:
			check(is_equal_approx(p.sanity, Tuning.SANITY_START),
				"%s starts at %d sanity" % [p.label(), int(Tuning.SANITY_START)])

	# ---------------------------------------------------------------------
	print("\n--- one bar: damage moves the body's sanity and the attacker's tally ---")
	var bodyp: Player = w.current_body_player
	var ghosts: Array[Player] = []
	for p in w.players:
		if p != bodyp:
			ghosts.append(p)
	var a: Player = ghosts[0]
	var b: Player = ghosts[1]

	var before := bodyp.sanity
	w.host_body.take_damage(10.0, a)
	check(is_equal_approx(bodyp.sanity, before - 10.0), "body sanity fell by 10")
	check(is_equal_approx(a.damage_dealt, 10.0), "attacker credited 10 damage")
	check(is_equal_approx(b.damage_dealt, 0.0), "bystander credited nothing")

	# ---------------------------------------------------------------------
	print("\n--- succession: most damage wins the body ---")
	w.host_body.take_damage(25.0, b)          # b now leads 25 to 10
	var expected_successor := b
	var old_body := bodyp
	# Set up a SMALL final blow from a, so the finisher is not the leader.
	# This is the case that distinguishes "most damage" from "last hit".
	bodyp.sanity = 5.0
	w.host_body.take_damage(5.0, a)           # a ends on 15, b still leads on 25
	await get_tree().process_frame

	check(w.current_body_player == expected_successor,
		"%s took the body on damage total, not the final blow" % expected_successor.label())
	check(old_body.state == Player.State.GHOST, "outgoing player is a ghost again")
	check(is_equal_approx(old_body.sanity, Tuning.SANITY_MAX),
		"ejection refunded the outgoing player to %d" % int(Tuning.SANITY_MAX))
	var tallies_clear := true
	for p in w.players:
		if p.damage_dealt != 0.0:
			tallies_clear = false
	check(tallies_clear, "damage tallies reset for the new possession")
	check(w.exchanges == 1, "exchange counter advanced")
	check(expected_successor.exchanges_sat_out == 0, "new body's catch-up counter reset")
	check(old_body.exchanges_sat_out == 1, "everyone else's catch-up counter advanced")

	# ---------------------------------------------------------------------
	print("\n--- you carry your ghost sanity into the body ---")
	# A ghost who spent Sanity winning the race must enter the body on a short
	# fuse -- NOT topped back up to 100.
	var spender: Player = null
	for p in w.players:
		if p.state != Player.State.BODY:
			spender = p
			break
	spender.sanity = 37.0
	spender.damage_dealt = 999.0                     # guarantee they win the race
	var outgoing: Player = w.current_body_player
	w.host_body.take_damage(outgoing.sanity, spender)
	check(w.current_body_player == spender, "the big spender won the body")
	check(is_equal_approx(spender.sanity, 37.0),
		"entered the body on 37 sanity, not topped up to 100 (one bar, not two)")
	check(is_equal_approx(outgoing.sanity, Tuning.SANITY_MAX),
		"meanwhile the ejected player refunded to 100 -- the richest ghost on the map")

	# ---------------------------------------------------------------------
	print("\n--- ghost regen ---")
	var g: Player = null
	for p in w.players:
		if p.state != Player.State.BODY:
			g = p
			break
	g.sanity = 50.0
	g._tick_ghost(1.0)
	check(g.sanity > 50.0, "ghost regenerates while not the body")
	check(is_equal_approx(g.sanity, 50.0 + Tuning.GHOST_REGEN),
		"regen is %.0f/sec flat (catch-up off)" % Tuning.GHOST_REGEN)
	g.sanity = Tuning.SANITY_MAX
	g._tick_ghost(1.0)
	check(is_equal_approx(g.sanity, Tuning.SANITY_MAX), "regen is capped at max")

	# ---------------------------------------------------------------------
	print("\n--- catch-up regen formula ---")
	g.exchanges_sat_out = 3
	var flat := g.regen_rate()
	check(is_equal_approx(flat, Tuning.GHOST_REGEN),
		"catch-up disabled by default, per Prototype Scope Proposal")

	# ---------------------------------------------------------------------
	print("\n--- possession: first come, first served, one object each ---")
	var box: Possessable = null
	for o in w.objects:
		if o is ObjBox:
			box = o
			break
	var g1: Player = null
	var g2: Player = null
	for p in w.players:
		if p.state != Player.State.BODY:
			if g1 == null: g1 = p
			elif g2 == null: g2 = p
	g1.global_position = box.global_position
	g1._try_possess()
	check(g1.state == Player.State.POSSESSING, "ghost in contact range possessed the box")
	check(box.occupant == g1, "box records its occupant")
	check(not box.can_possess(), "box is no longer available")

	g2.global_position = box.global_position
	g2._try_possess()
	check(g2.state == Player.State.GHOST, "second ghost could NOT take the occupied box")

	g1.release_object()
	check(box.occupant == null and g1.state == Player.State.GHOST, "release frees the object")

	# out of range
	# The furthest spot from everything, on a map with something in every room.
	var lonely := Vector3.ZERO
	var gap := 0.0
	for i in 400:
		var at := Vector3(randf_range(1, Tuning.ROOM_W - 1), 0, randf_range(1, Tuning.ROOM_H - 1))
		var near := INF
		for o in w.objects:
			near = minf(near, World.flat_dist(at, o.anchor()) - o.radius)
		if near > gap:
			gap = near
			lonely = at
	check(gap > Tuning.POSSESS_RANGE, "there is somewhere out of reach of everything (%.1f m)" % gap)
	g1.global_position = lonely
	g1._try_possess()
	check(g1.state == Player.State.GHOST, "possession refused beyond contact range")

	# ---------------------------------------------------------------------
	print("\n--- dodge i-frames block damage and credit nothing ---")
	var bp2: Player = w.current_body_player
	bp2.sanity = 80.0
	var attacker: Player = null
	for p in w.players:
		if p != bp2:
			attacker = p
			break
	attacker.damage_dealt = 0.0
	w.host_body._start_dodge(Vector3.ZERO)
	check(w.host_body.invulnerable(), "dodge grants i-frames")
	w.host_body.take_damage(20.0, attacker)
	check(is_equal_approx(bp2.sanity, 80.0), "blocked hit dealt no sanity damage")
	check(is_equal_approx(attacker.damage_dealt, 0.0), "blocked hit credited no damage")
	w.host_body._end_dodge()
	check(is_equal_approx(w.host_body.dodge_cooldown(), Tuning.DODGE_CD_BLOCKED),
		"successful block -> short cooldown (%.1fs)" % Tuning.DODGE_CD_BLOCKED)

	w.host_body._dodge_cd = 0.0
	w.host_body._start_dodge(Vector3.ZERO)
	w.host_body._end_dodge()
	check(is_equal_approx(w.host_body.dodge_cooldown(), Tuning.DODGE_CD_MISSED),
		"missed dodge -> long cooldown (%.1fs)" % Tuning.DODGE_CD_MISSED)

	# ---------------------------------------------------------------------
	print("\n--- clock aura slows everything inside it ---")
	var clock: ObjClock = null
	for o in w.objects:
		if o is ObjClock:
			clock = o
			break
	check(is_equal_approx(w.time_scale_at(clock.global_position), 1.0), "no aura by default")
	clock.primary(Vector3.RIGHT)
	check(clock.aura_active(), "primary raised the aura")
	check(is_equal_approx(w.time_scale_at(clock.global_position), Tuning.CLOCK_SLOW_FACTOR),
		"inside the aura, time scale is %.2f" % Tuning.CLOCK_SLOW_FACTOR)
	var outside := clock.global_position + Vector3(Tuning.CLOCK_AURA_RADIUS + 1.0, 0, 0)
	check(is_equal_approx(w.time_scale_at(outside), 1.0), "outside the aura, time scale is 1.0")

	# ---------------------------------------------------------------------
	print("\n--- door terrain rules ---")
	var door: ObjDoor = null
	for o in w.objects:
		if o is ObjDoor:
			door = o
			break
	check(not door.open, "door starts closed")
	door.on_bumped()
	check(door.open, "closed-but-unlocked door opens when the body shoves it")
	door.open = false
	door.secondary(Vector3.ZERO)
	check(door.locked, "secondary locks the door")
	for i in Tuning.DOOR_BREAK_HITS:
		door.on_bumped()
	check(door.open, "locked door breaks open after %d shoves" % Tuning.DOOR_BREAK_HITS)

	# ---------------------------------------------------------------------
	print("\n--- bookshelf magazine is finite ---")
	var shelf: ObjBookshelf = null
	for o in w.objects:
		if o is ObjBookshelf:
			shelf = o
			break
	check(shelf.books == Tuning.SHELF_MAGAZINE, "shelf starts with a full magazine")
	shelf.books = 0
	shelf._cd = 0.0
	shelf.primary(Vector3.RIGHT)
	check(shelf._windup <= 0.0, "empty shelf cannot throw")

	# ---------------------------------------------------------------------
	print("\n--- roles are locked in and actually do something ---")
	var ids := {}
	var catalog_ok := true
	for r in Roles.body_roles() + Roles.ghost_roles():
		if ids.has(r.id) or not r.has("blurb") or not r.has("mods"):
			catalog_ok = false
		ids[r.id] = true
	check(catalog_ok, "every role has a unique id, a blurb and modifiers")
	check(Roles.body_role("nonsense").id == Roles.body_roles()[0].id,
		"an unknown role id falls back rather than crashing a match")

	var rp: Player = w.players[0]
	var plain_regen := rp.regen_rate()
	rp.ghost_role_id = "banshee"
	check(rp.regen_rate() > plain_regen,
		"the Banshee's ghost role raises regen (%.2f -> %.2f)" % [plain_regen, rp.regen_rate()])
	rp.body_role_id = "cleric"
	check(rp.body_mod("drain") < 1.0, "the Cleric's body role slows the body's drain")
	check(is_equal_approx(rp.body_mod("move"), 1.0),
		"a modifier the role does not mention defaults to 1.0")
	rp.ghost_role_id = ""
	rp.body_role_id = ""
	check(is_equal_approx(rp.regen_rate(), plain_regen),
		"no role selected leaves every number exactly as tuning.gd set it")

	# ---------------------------------------------------------------------
	print("\n--- the manor floor plan (every map: scenes/maptest.tscn) ---")
	var kinds := {"box": 0, "shelf": 0, "clock": 0, "door": 0}
	for o in w.objects:
		if o is ObjBox: kinds.box += 1
		elif o is ObjBookshelf: kinds.shelf += 1
		elif o is ObjClock: kinds.clock += 1
		elif o is ObjDoor: kinds.door += 1
	check(kinds.box > 0 and kinds.shelf > 0 and kinds.clock > 0 and kinds.door > 0,
		"all four object types placed (%d box, %d shelf, %d clock, %d door)"
		% [kinds.box, kinds.shelf, kinds.clock, kinds.door])

	# No safe rooms. The layout exists so that wherever the body runs, something
	# is in reach; a room with nothing in it is a rest stop.
	var bare: Array = []
	for r in w.rooms:
		var rect: Rect2 = r.rect
		var has_one := false
		for o in w.objects:
			if o is ObjDoor:
				continue                  # doors live in walls, not in rooms
			var p := o.global_position / Tuning.S
			if rect.has_point(Vector2(p.x, p.z)):
				has_one = true
				break
		if not has_one:
			bare.append(r.name)
	check(bare.is_empty(), "every room has something possessable in it%s"
		% ("" if bare.is_empty() else " -- bare: %s" % str(bare)))

	# Walk the floor with a body-sized probe and every door shut. Catches the
	# two classic floor-plan faults: a room sealed off by accident, and a
	# doorway or squeeze the body cannot actually fit through.
	var unreachable := _unreachable_rooms(w)
	check(unreachable.is_empty(),
		"every room is reachable with all doors closed%s"
		% ("" if unreachable.is_empty() else " -- sealed: %s" % str(unreachable)))

	# ---------------------------------------------------------------------
	print("\n--- a destroyed object leaves the world cleanly ---")
	# Regression: the shelf used to queue_free() itself when the body broke it
	# while leaving a dangling entry in World.objects, so the next ghost to
	# press possess crashed on a freed instance.
	var doomed: ObjBookshelf = null
	for o in w.objects:
		if o is ObjBookshelf:
			doomed = o
			break
	var count_before := w.objects.size()
	doomed.secondary(Vector3.ZERO)                 # topple it
	for i in Tuning.SHELF_BREAK_HITS:
		doomed.on_bumped()                         # and shove it apart
	check(w.objects.size() == count_before - 1, "broken shelf removed itself from the world")
	check(not w.objects.has(doomed), "no dangling entry left behind")

	var survivor: Player = null
	for p in w.players:
		if p.state != Player.State.BODY:
			survivor = p
			break
	survivor.release_object()
	survivor.global_position = Vector3(1, 0, 1)
	survivor._try_possess()                        # would crash on the freed shelf
	check(true, "a ghost can still try to possess afterwards")

	# A destroyed Clock must also stop being consulted for time scaling.
	var clock2: ObjClock = null
	for o in w.objects:
		if o is ObjClock:
			clock2 = o
			break
	clock2.primary(Vector3.RIGHT)
	var where := clock2.global_position
	check(is_equal_approx(w.time_scale_at(where), Tuning.CLOCK_SLOW_FACTOR), "clock aura is up")
	clock2.destroy()
	check(is_equal_approx(w.time_scale_at(where), 1.0),
		"destroying the clock took its aura with it")

	print("\n--- the speed settings ---")
	var runner: Player = w.current_body_player
	runner.input = PlayerInput.new(PlayerInput.Device.NETWORK)
	runner.input.net_move = Vector3(1, 0, 0)
	w.host_body.global_position = Vector3(12, 0, 11)
	await get_tree().create_timer(1.0).timeout      # let any roll finish
	var tops := []
	for m in [1.0, 0.5]:
		Tuning.MOVE_SPEED = m
		w.host_body.global_position = Vector3(12, 0, 11)
		await get_tree().physics_frame
		await get_tree().physics_frame
		tops.append(w.host_body.velocity.length())
	check(tops[0] > 1.0 and absf(tops[1] / tops[0] - 0.5) < 0.02, "half movement speed is half as fast (%.1f, %.1f m/s)" % tops)
	Tuning.MOVE_SPEED = Settings.default_of("move_speed") if Settings.default_of("move_speed") != null else 0.75
	Tuning.GAME_SPEED = 0.5
	var t0 := w.elapsed
	var wall := Time.get_ticks_msec()
	await get_tree().create_timer(1.0, true, false, true).timeout
	var ratio := (w.elapsed - t0) / ((Time.get_ticks_msec() - wall) / 1000.0)
	check(absf(ratio - 0.5) < 0.08, "half game speed runs the match at half pace (%.2f)" % ratio)
	Tuning.GAME_SPEED = 1.0

	print("\n--- remapping the controls ---")
	var press := func(code: int, down := true):
		var e := InputEventKey.new()
		e.keycode = code
		e.physical_keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		Input.flush_buffered_events()
	check(Binds.assign("p1", "confirm", 0, ["key", KEY_F]) == "" and Binds.prompt("confirm") == ["key", KEY_F], "a key can be changed, and the hints say so")
	var hands := PlayerInput.new(PlayerInput.Device.KEYBOARD_WASD)
	press.call(KEY_F)
	hands.poll()
	check(hands.just_pressed(PlayerInput.A_CONFIRM), "the new key works")
	press.call(KEY_F, false)
	press.call(KEY_SPACE)
	hands.poll()
	hands.poll()
	check(not hands.pressed(PlayerInput.A_CONFIRM), "and the old one does not")
	press.call(KEY_SPACE, false)
	Binds.assign("p1", "up", 0, ["key", KEY_I])
	press.call(KEY_I)
	check(hands.move_vector().length() > 0.5, "moving can be changed too")
	press.call(KEY_I, false)
	check(Binds.assign("p1", "primary", 0, ["mouse", 2]) == "secondary" and Binds.of("p1", "secondary") == [["mouse", 1]], "taking another action's button swaps the two")
	check(Binds.assign("p1", "primary", 1, ["key", KEY_I]) == "!up" and Binds.of("p1", "up") == [["key", KEY_I]], "a spare cannot leave another action with nothing")
	check(not Binds.allowed("p1", ["key", KEY_ESCAPE]) and not Binds.allowed("p1", ["joy", 0]) and Binds.allowed("pad", ["joy", 0]), "Esc stays the way out, and a pad button is for the pad page")
	Binds.reset()
	check(Binds.move_name("p1") == "WASD" and Binds.prompt("primary") == ["mouse", 1], "reset puts it all back")
	var page := ControlsPanel.new()
	add_child(page)
	var row: Dictionary = page._caps.filter(func(e): return e.section == "p1" and e.action == "run" and e.slot == 0)[0]
	row.button.pressed.emit()
	press.call(KEY_ESCAPE)
	check(is_instance_valid(page) and page._waiting.is_empty() and Binds.prompt("run") == ["key", KEY_SHIFT], "Esc only stops waiting for a key")
	row.button.pressed.emit()
	press.call(KEY_G)
	check(Binds.prompt("run") == ["key", KEY_G], "press a row, press a key, and it is changed")
	press.call(KEY_G, false)
	page.queue_free()
	Binds.reset()

	print("\n=====================================")
	print("  %d checks, %d failures" % [checks, failures])
	print("=====================================\n")
	get_tree().quit(1 if failures > 0 else 0)


## Flood-fill the manor floor with a probe the size of the body, with every door
## shut, and report the rooms it cannot get into.
func _unreachable_rooms(w: World) -> Array:
	var space := w.get_world_3d().direct_space_state
	var probe := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = Tuning.BODY_RADIUS * 0.95
	probe.shape = sphere
	probe.collision_mask = 2 | 4            # walls and furniture | doors
	var step := 24.0

	var open := {}
	var x := 24.0
	while x <= 1576.0:
		var z := 24.0
		while z <= 876.0:
			probe.transform = Transform3D(Basis(),
				Vector3(x * Tuning.S, Tuning.BODY_HEIGHT / 2.0, z * Tuning.S))
			if space.intersect_shape(probe, 1).is_empty():
				open[Vector2(x, z)] = true
			z += step
		x += step

	# Start from the body's own spawn, snapped to the nearest open cell.
	var spawn := w.host_body.global_position / Tuning.S
	var start := Vector2.INF
	var best := INF
	for cell in open:
		var d: float = (cell as Vector2).distance_to(Vector2(spawn.x, spawn.z))
		if d < best:
			best = d
			start = cell
	if start == Vector2.INF:
		return ["<the body has nowhere to stand>"]

	var seen := {start: true}
	var queue: Array = [start]
	while not queue.is_empty():
		var cur: Vector2 = queue.pop_back()
		for d in [Vector2(step, 0), Vector2(-step, 0), Vector2(0, step), Vector2(0, -step)]:
			var nxt: Vector2 = cur + d
			if open.has(nxt) and not seen.has(nxt):
				seen[nxt] = true
				queue.append(nxt)

	var missing: Array = []
	for r in w.rooms:
		var rect: Rect2 = r.rect
		var got := false
		for cell in seen:
			if rect.has_point(cell):
				got = true
				break
		if not got:
			missing.append(r.name)
	return missing
