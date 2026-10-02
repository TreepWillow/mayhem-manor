class_name ObjDoor
extends Possessable

## Door -- terrain control. Tests route denial without damage.
##
## Closed-but-unlocked opens when the body walks into it. Locked has to be
## broken. Nothing here can seal a route permanently, by design.

const DOOR_COLOR := Color(0.46, 0.33, 0.22)
const LOCKED_COLOR := Color(0.62, 0.30, 0.26)
const DOOR_HEIGHT := 1.4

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

var _leaf: MeshInstance3D
var _frame: MeshInstance3D

## `span` is the width of the doorway this door fills, in design units, so the
## leaf matches the hole the floor plan cut for it.
func setup_door(p_world: World, pos: Vector3, vertical: bool, span := 118.0) -> void:
	super.setup(p_world, pos)
	display_name = "Door"
	radius = 30.0 * Tuning.S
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
	_leaf = Vis.box(Vector3(_size.x, DOOR_HEIGHT, _size.y), DOOR_COLOR)
	_leaf.position.y = DOOR_HEIGHT / 2.0
	add_child(_leaf)

	# Left on the floor when the door is open, so the gap stays readable from
	# above instead of just becoming empty floor.
	_frame = Vis.box(Vector3(_size.x, 0.05, _size.y), Color(0.5, 0.4, 0.3, 0.3))
	_frame.position.y = 0.03
	_frame.visible = false
	add_child(_frame)

func can_possess() -> bool:
	return occupant == null and not _broken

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

	if _leaf != null:
		_leaf.visible = not passable
		Vis.set_color(_leaf, LOCKED_COLOR if locked else DOOR_COLOR)
	if _frame != null:
		_frame.visible = passable

	if _broken:
		update_common("broken")
	elif locked:
		update_common("LOCKED x%d" % (Tuning.DOOR_BREAK_HITS - _break_hits))
	elif open:
		update_common("open")
	else:
		update_common()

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
