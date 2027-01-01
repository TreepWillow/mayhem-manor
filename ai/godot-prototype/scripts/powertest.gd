extends Node

## What the Ghost Roles can do, against the designer's notes.
##
##   godot --headless --path . scenes/powertest.tscn

const STEP := 1.0 / 60.0
var failures := 0
var checks := 0
var w: World
var g: Player
var hb: HostBody

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _press(action: int) -> void:
	g.input.net_buttons = 0
	g.input.poll()
	g.input.net_buttons = 1 << action
	g.input.poll()
	g._tick_ghost(STEP)
	g.input.net_buttons = 0
	g.input.poll()

func _tick(s: float) -> void:
	for i in roundi(s / STEP):
		g.power.tick(STEP)

func _haunts(s: float) -> void:
	for i in roundi(s / STEP):
		for o in w.objects.duplicate():
			if is_instance_valid(o) and not o.is_queued_for_deletion():
				o.tick_haunt(STEP)
				o._process(STEP)

func _become(role: String) -> void:
	g.release_object()
	g.ghost_role_id = role
	g.power = GhostPower.new(g)
	g.sanity = 100.0
	g.damage_dealt = 0.0

func _body_at(at: Vector3) -> void:
	hb.global_position = World.flat(at)
	hb.velocity = Vector3.ZERO
	w.current_body_player.sanity = 100.0

func _hp() -> float:
	return w.current_body_player.sanity

func _clear() -> void:
	for o in w.objects:
		o.unhaunt()
		if o is ObjClock:
			o._aura_time = 0.0          # or time near it stays slow for good

func _first(script: Script) -> Possessable:
	for o in w.objects:
		if is_instance_valid(o) and not o.is_queued_for_deletion() and is_instance_of(o, script):
			return o
	return null

func _ready() -> void:
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	w = World.new()
	w.forced_devices = [-3, -3, -3] as Array[int]
	add_child(w)
	await get_tree().process_frame
	hb = w.host_body
	g = w.players.filter(func(p): return p != w.current_body_player)[0]
	# Everything below is stepped by hand; stop it all running by itself.
	w.process_mode = Node.PROCESS_MODE_DISABLED
	hb.process_mode = Node.PROCESS_MODE_ALWAYS
	hb.set_physics_process(false)
	hb.set_process(false)
	var middle := w.nav.nearest_open(Manor.du(800, 460))
	var far := w.nav.nearest_open(Manor.du(120, 120))

	print("\n--- Shade ---")
	_become("shade")
	_body_at(far)
	g.global_position = middle
	g.input.net_aim = Vector3.RIGHT
	g.input.net_span = 6.0
	_press(PlayerInput.A_PRIMARY)
	check(absf(g.global_position.x - middle.x - 6.0) < 0.05, "teleports to where it points")
	check(is_equal_approx(g.power.cd[0], 3.0) and g.sanity == 100.0, "for 3 seconds and no Sanity")
	var was := g.global_position
	_press(PlayerInput.A_PRIMARY)
	check(g.global_position.distance_to(was) < 0.05, "not again straight away")
	_tick(3.05)
	g.input.net_span = 500.0
	for i in 6:
		_press(PlayerInput.A_PRIMARY)
		_tick(3.05)
	check(g.global_position.x < Tuning.ROOM_W - Tuning.WALL and g.global_position.x > Tuning.ROOM_W - 2.0, "and never out of the house")
	check(Roles.mod(Roles.ghost_role("shade"), "walk") < 1.0, "it walks slowly")

	g.global_position = middle
	g.input.net_move = Vector3.RIGHT
	g.input.net_buttons = 1 << PlayerInput.A_RUN
	g.input.poll()
	w.pending_dust.clear()
	for i in 20: g._tick_ghost(STEP)
	check(w.pending_dust.is_empty(), "rushing leaves no dust for the body to notice")
	_body_at(g.global_position + Vector3(2, 0, 0))
	g.sanity = 50.0
	for i in 30: g._tick_ghost(STEP)          # any longer and it has rushed right past
	check(not w.pending_dust.is_empty(), "unless the body is close")
	check(absf(g.sanity - 49.0) < 0.1, "and being that close costs it Sanity (%.1f)" % g.sanity)
	g.input.net_move = Vector3.ZERO
	g.input.net_buttons = 0
	g.input.poll()

	_body_at(far)
	g.global_position = middle
	g.sanity = 100.0
	_press(PlayerInput.A_SECONDARY)
	check(w.clones.size() == 1 and is_equal_approx(g.sanity, 100.0 - Tuning.CLONE_COST), "a shadow clone costs Sanity")
	check(is_equal_approx(g.power.cd[1], 5.0), "and 5 seconds")
	var c: ShadowClone = w.clones.values()[0]
	was = c.position
	w.pending_dust.clear()
	var ran := false
	var far_off := 0.0
	c._life = 1000.0
	for i in 6000:                    # whether it runs or walks is luck, each time it sets off
		if World.flat_dist(c.position, hb.global_position) < 7.0:
			_body_at(middle if World.flat_dist(c.position, middle) > World.flat_dist(c.position, far) else far)
		c.step(STEP)
		far_off = maxf(far_off, c.position.distance_to(was))
		ran = ran or not w.pending_dust.is_empty()
		if ran and i > 120:
			break
	check(far_off > 0.5 and ran, "it wanders, and leaves dust when it runs")
	_body_at(middle)
	g.damage_dealt = 0.0
	c.rising = 0.0
	c.position = hb.global_position + Vector3(0.8, 0, 0)
	hb.net_safe = false
	c.step(STEP)
	check(c.rising > 0.0 and w.incoming_attacks().any(func(a): return (a.key as String).begins_with("c")), "next to the body it rises up first, as a warning")
	var hp := _hp()
	var alive := true
	for i in 60:
		alive = alive and c.step(STEP)
		if not alive: break
	check(not alive and is_equal_approx(hp - _hp(), Tuning.CLONE_DAMAGE) and g.damage_dealt == Tuning.CLONE_DAMAGE, "strikes once, for its maker, and is gone")
	c.vanish()
	w.clones.clear()
	g.sanity = Tuning.CLONE_COST
	_tick(6.0)
	_press(PlayerInput.A_SECONDARY)
	check(w.clones.is_empty(), "with too little Sanity left, no clone")

	print("\n--- Poltergeist ---")
	_become("poltergeist")
	_body_at(far)
	var box: ObjBox = w.objects.filter(func(o): return o is ObjBox and not o is ObjChair)[0]
	g.global_position = box.global_position
	_press(PlayerInput.A_PRIMARY)
	check(box.haunter == g and is_equal_approx(box.haunt_left, 30.0) and g.power.charges == 2, "haunts the nearest thing for 30 s, for one charge of three")
	_tick(10.05)
	check(g.power.charges == 3, "and gets a charge back every 10 s")
	_haunts(5.0)
	check(is_equal_approx(box.haunt_left, 30.0), "a haunt does not run down while a Poltergeist is near")
	check(not box.sprung and box.can_possess(), "it is an ordinary object until the body comes")
	g.global_position = far
	_haunts(2.0)
	check(absf(box.haunt_left - 28.0) < 0.1, "away from one, it does")
	_body_at(w.nav.nearest_open(box.global_position + box.faces() * 1.8))
	w.rooms.size()
	hp = _hp()
	g.damage_dealt = 0.0
	_haunts(3.0)
	check(hp - _hp() >= Tuning.BOX_DAMAGE * Tuning.HAUNT_BITE - 0.1 and g.damage_dealt > 0.0, "when the body comes near it goes off by itself, for whoever haunted it (%.0f)" % (hp - _hp()))
	check(not box.armed() and not box.sprung, "and then it is not haunted any more")
	hp = _hp()
	_haunts(4.0)
	check(_hp() == hp, "once means once")
	_body_at(far)
	g.global_position = box.global_position
	g.power.cd[1] = 0.0
	g.sanity = 100.0
	_press(PlayerInput.A_SECONDARY)
	var set_ := w.objects.filter(func(o): return o.armed())
	check(set_.size() >= 2 and set_.all(func(o): return is_equal_approx(o.haunt_left, 5.0)), "or everything near at once, for 5 s (%d things)" % set_.size())
	check(is_equal_approx(g.sanity, 100.0 - Tuning.MASS_HAUNT_COST) and is_equal_approx(g.power.cd[1], 10.0), "for Sanity and 10 seconds")
	g.global_position = far
	_haunts(5.1)
	check(w.objects.all(func(o): return not o.armed()), "which wears off")

	# Every kind of furniture has to know what to do with nobody inside it.
	var dull := []
	var stuck := []
	for kind in [ObjBox, ObjChair, ObjBarrel, ObjRug, ObjBookshelf, ObjDresser, ObjDishes, ObjWindow, ObjDoll, ObjCandle, ObjPainting, ObjClock, ObjLamp, ObjPiano, ObjDoor]:
		var o := _first(kind)
		if o == null:
			continue
		var out := o.faces()
		_body_at(w.nav.nearest_open(o.global_position + out * (1.6 if not o is ObjDoor else 0.9)))
		o.haunt(g, 30.0)
		var acted := false
		for i in 60 * 12:
			if not is_instance_valid(o) or o.is_queued_for_deletion():
				acted = true
				break
			o.tick_haunt(STEP)
			o._process(STEP)
			_body_at(hb.global_position)
			if o.sprung:
				acted = true
			elif acted:
				break
		if not acted:
			dull.append(kind.get_global_name())
		elif is_instance_valid(o) and not o.is_queued_for_deletion() and o.armed():
			stuck.append(kind.get_global_name())
		await get_tree().process_frame
	check(dull.is_empty(), "every kind of furniture can be haunted %s" % [dull])
	check(stuck.is_empty(), "and every one of them finishes %s" % [stuck])
	_clear()

	var glass: ObjMirror = _first(ObjMirror)
	glass.haunt(g, 30.0)
	w.warp_cd = 0.0
	_body_at(glass.global_position + glass.out_dir() * 0.45)
	hb.velocity = -glass.out_dir() * 3.0
	glass._process(STEP)
	var at: ObjMirror = w.objects.filter(func(o): return o is ObjMirror and World.flat_dist(o.global_position, hb.global_position) < 2.0)[0]
	check(at.extra != glass.extra and not glass.armed(), "a haunted mirror sends the body somewhere else, once")

	print("\n--- Wraith ---")
	_become("wraith")
	_body_at(far)
	g.global_position = middle
	g.input.net_move = Vector3.RIGHT
	g.input.poll()
	g._tick_ghost(STEP)
	var slow := g.global_position.x - middle.x
	_press(PlayerInput.A_PRIMARY)
	g.global_position = middle
	g._tick_ghost(STEP)
	check(is_equal_approx((g.global_position.x - middle.x) / slow, Tuning.CHASE_SPEED), "Chase makes it faster")
	_tick(Tuning.CHASE_TIME + 0.05)
	check(g.power.chase == 0.0 and g.power.cd[0] > 0.0, "for a while")
	_body_at(middle)
	g.global_position = hb.global_position + Vector3(1.0, 0, 0)
	g.input.net_move = Vector3.ZERO
	_press(PlayerInput.A_SECONDARY)
	check(g.power.manifest > 0.0 and is_equal_approx(g.sanity, 100.0 - Tuning.MANIFEST_COST) and is_equal_approx(g.power.cd[1], 15.0), "Manifest costs Sanity and 15 s")
	check(g.power.pace() < 1.0 and not g._avatar_hidden(), "it is slower, and anybody can see it")
	_press(PlayerInput.A_CONFIRM)
	check(g.state == Player.State.GHOST, "and cannot possess anything")
	hp = _hp()
	_tick(Tuning.MANIFEST_TIME + 0.05)
	check(is_equal_approx(hp - _hp(), Tuning.MANIFEST_DAMAGE), "then it goes off (%.0f)" % (hp - _hp()))
	hp = _hp()
	hb._iframes = 1.0
	hb.take_damage(10.0, g)
	hb._iframes = 0.0
	check(_hp() == hp and g.power.stung, "the body rolling through its attack stings it")
	hb.take_damage(10.0, g)
	check(is_equal_approx(hp - _hp(), 10.0 * Tuning.WRAITH_GRUDGE) and not g.power.stung, "so the next hit is harder, once")
	g.power.cd[1] = 0.0
	g.sanity = 100.0
	g.power.use(1)
	g.power.stop()
	hp = _hp()
	_tick(4.0)
	check(_hp() == hp, "taking the body calls the blast off")

	print("\n--- a body played from another house ---")
	_body_at(middle)
	w.current_body_player.net_behind = 0.15
	hp = _hp()
	hb.take_damage(10.0, g)
	check(_hp() == hp, "a hit waits for as long as their screen is behind")
	for i in 6: hb._late_hits(STEP)
	hb._start_dodge(Vector3.ZERO)
	for i in 6: hb._late_hits(STEP)
	check(_hp() == hp and hb._late.is_empty(), "so a dodge that was in time on their screen counts")
	hb._end_dodge()
	hb._dodge_cd = 0.0
	hb.take_damage(10.0, g)
	for i in 12: hb._late_hits(STEP)
	check(is_equal_approx(hp - _hp(), 10.0) or is_equal_approx(hp - _hp(), 15.0), "and with no dodge it lands")
	w.current_body_player.net_behind = 0.0

	print("\n--- recovering a memory ---")
	var holder := w.current_body_player
	w.fragment_target = 2
	w.fragments[holder.index] = [middle, far]
	_body_at(middle)
	for i in 60: w._tick_fragments(STEP)
	check(holder.fragments_held == 0 and w.recalling > 0.9, "takes a moment")
	_body_at(middle + Vector3(4, 0, 0))
	for i in 30: w._tick_fragments(STEP)
	check(w.recalling > 0.3 and w.recalling < 0.7, "slips away when you leave, but not all at once")
	_body_at(middle)
	for i in 100: w._tick_fragments(STEP)
	check(holder.fragments_held == 1 and w.fragments[holder.index] == [far], "and then it is yours")

	print("\n--- Banshee ---")
	_become("banshee")
	_press(PlayerInput.A_PRIMARY)
	_press(PlayerInput.A_SECONDARY)
	check(not g.power.has(0) and not g.power.has(1) and g.sanity >= 100.0, "has nothing to do yet, and says so")

	print("\n%d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
