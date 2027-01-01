class_name ObjDoor
extends Possessable

## Door -- terrain control. Tests route denial without damage.
##
## Closed-but-unlocked opens when the body walks into it. Locked has to be
## broken. Nothing here can seal a route permanently, by design.

const DOOR_HEIGHT := 2.26

var open := false
var locked := false
var _lock_time := 0.0
var _toggle_cd := 0.0
var _lock_cd := 0.0
var _break_hits := 0
var _broken := false
var _blocker: StaticBody3D = null
## Footprint on the floor, in metres: long across the doorway, thin through it.
var _size := Vector2(28.0, 118.0) * Tuning.S

var _vertical := false
var _hinge: Node3D
var _seal: Node3D
var _swing := 0.0
var _seen := [false, false, false, 0]     # open, locked, broken, hits

## `span` is the width of the doorway this door fills, in design units, so the
## leaf matches the hole the floor plan cut for it.
func setup_door(p_world: World, pos: Vector3, vertical: bool, span := 118.0) -> void:
	super.setup(p_world, pos)
	display_name = "Door"
	radius = 30.0 * Tuning.S
	_vertical = vertical
	_size = (Vector2(28.0, span) if vertical else Vector2(span, 28.0)) * Tuning.S

	_blocker = StaticBody3D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(_size.x, Tuning.WALL_HEIGHT, _size.y)
	cs.shape = box
	cs.position.y = Tuning.WALL_HEIGHT / 2.0
	_blocker.add_child(cs)
	_blocker.set_meta("owner_obj", self)
	_blocker.set_script(preload("res://scripts/breakable_proxy.gd"))
	add_child(_blocker)

func label_height() -> float:
	return DOOR_HEIGHT + 0.45

func _build_visual() -> void:
	var span := maxf(_size.x, _size.y) - 0.04
	var turn := Node3D.new()
	turn.rotation.y = PI / 2.0 if _vertical else 0.0
	add_child(turn)
	_hinge = Node3D.new()
	_hinge.position.x = -span / 2.0
	turn.add_child(_hinge)
	var s := Sculpt.new()
	var c := Vector3(span / 2.0, DOOR_HEIGHT / 2.0, 0)
	var wood := Manor.OAK * 0.85
	s.box(Sculpt.WOOD, c, Vector3(span, DOOR_HEIGHT, 0.09), wood, 0.012)
	for f in [-1.0, 1.0]:
		for i in 2:
			for q in [[0.42, 0.55], [1.17, 0.72], [1.87, 0.46]]:
				s.box(Sculpt.WOOD, Vector3(span * (0.28 + 0.44 * i), q[0], f * 0.05), Vector3(span * 0.34, q[1], 0.03), wood * 1.3, 0.022)
		s.ball(Sculpt.METAL, Vector3(span - 0.16, 1.02, f * 0.12), Vector3.ONE * 0.05, Manor.BRASS, 12)
		s.box(Sculpt.METAL, Vector3(span - 0.16, 1.02, f * 0.052), Vector3(0.09, 0.24, 0.014), Manor.BRASS, 0.006)
		for y in [0.35, 1.9]:
			s.box(Sculpt.METAL, Vector3(0.16, y, f * 0.05), Vector3(0.32, 0.06, 0.014), Manor.IRON, 0.005)
	_skin.append(s.node(_hinge))
	for f in [-1.0, 1.0]:
		_add_eyes(_hinge, Vector3(span / 2, 1.62, f * 0.075), 0.16, 0.085, 0.0 if f > 0 else PI)

	# Locked: a spectral X across the frame that nobody could mistake.
	_seal = Node3D.new()
	turn.add_child(_seal)
	var x := Sculpt.new()
	for k in [-1.0, 1.0]:
		for f in [-0.13, 0.13]:
			x.rod(Sculpt.GLOW, Vector3(-k * span / 2, 0.35, f), Vector3(k * span / 2, 1.95, f), 0.025, Color(0.95, 0.12, 0.10))
	for f in [-0.14, 0.14]:
		x.ball(Sculpt.GLOW, Vector3(0, 1.15, f), Vector3(0.13, 0.13, 0.05), Color(0.95, 0.12, 0.10), 14)
	x.node(_seal, Vector3.ZERO, false)
	_seal.visible = false

func verbs() -> Array:
	return ["Close" if open else "Open", "Lock"]

func about() -> Array:
	return ["", "The body has to break it down"]

func second_waits() -> String:
	return "Close it first" if open else ("Already locked" if locked else "")

## Where the shut leaf stands, in design units.
func leaf_rect() -> Rect2:
	return _foot(position, _size)

func can_possess() -> bool:
	return occupant == null and not _broken

func used_up() -> bool:
	return _broken

## Back on its hinges, and open: it must not shut anybody in.
func mend() -> void:
	_broken = false
	_break_hits = 0
	open = true

func primary(_aim: Vector3) -> void:
	if _broken or _toggle_cd > 0.0 or locked:
		return
	open = not open
	_toggle_cd = Tuning.DOOR_TOGGLE_CD

func secondary(_aim: Vector3) -> void:
	if _broken or _lock_cd > 0.0 or open or locked:
		return
	locked = true
	_lock_time = Tuning.DOOR_LOCK_TIME
	_lock_cd = Tuning.DOOR_LOCK_CD

func net_state() -> Array:
	return [open, locked, _broken, _break_hits]

func apply_net(s: Array) -> void:
	open = s[0]
	locked = s[1]
	_broken = s[2]
	_break_hits = s[3]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		if _toggle_cd > 0.0:
			_toggle_cd = maxf(0.0, _toggle_cd - d)
		if _lock_cd > 0.0:
			_lock_cd = maxf(0.0, _lock_cd - d)
		if locked:
			_lock_time -= d
			if _lock_time <= 0.0:
				locked = false

	var passable := open or _broken
	if _blocker != null:
		_blocker.process_mode = Node.PROCESS_MODE_DISABLED if passable \
			else Node.PROCESS_MODE_INHERIT
		var cs := _blocker.get_child(0) as CollisionShape3D
		if cs != null:
			cs.set_deferred("disabled", passable)

	_animate(delta)
	if _broken:
		update_common("broken")
	elif locked:
		update_common("LOCKED  %d shoves to break" % (Tuning.DOOR_BREAK_HITS - _break_hits))
	elif open:
		update_common("open")
	else:
		update_common()

## Sounds and movement, all from state a client is also sent.
func _animate(delta: float) -> void:
	if open != _seen[0] and not _broken:
		Sfx.at("door_open" if open else "door_close", global_position, 0.0)
	if locked and not _seen[1]:
		Sfx.at("door_lock", global_position, 2.0)
	if _broken and not _seen[2]:
		Sfx.at("wood_break", global_position, 4.0)
		world.shake(0.4, global_position)
		Fx.burst(world, global_position + Vector3(0, 1.1, 0), Color(0.55, 0.38, 0.22, 0.7), 40, 5.0, 0.2, 0.9, -8.0, true)
	elif _seen[2] and not _broken:
		world.welcome_back(self)
	elif _break_hits > _seen[3]:
		Sfx.at("wood_hit", global_position, 2.0)
		world.shake(0.2, global_position)
	_seen = [open, locked, _broken, _break_hits]
	_hinge.visible = not _broken
	_seal.visible = locked
	_swing = lerpf(_swing, 1.0 if open else 0.0, 1.0 - exp(-9.0 * delta))
	_hinge.rotation.y = -_swing * 1.75 + (sin(Time.get_ticks_msec() / 55.0) * 0.012 if is_haunted() else 0.0)

## The body shoulders the door.
func on_bumped() -> void:
	if _broken:
		return
	if locked:
		_break_hits += 1
		if _break_hits >= Tuning.DOOR_BREAK_HITS:
			_broken = true
			locked = false
			open = true
			if occupant != null:
				occupant.release_object()
	else:
		# A closed but unlocked door just swings open.
		open = true
