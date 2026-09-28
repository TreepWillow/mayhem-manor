class_name ObjDoor
extends Possessable

## Door -- terrain control. Tests route denial without damage.
##
## Closed-but-unlocked opens when the body walks into it. Locked has to be
## broken. Nothing here can seal a route permanently, by design.

var open := false
var locked := false
var _lock_time := 0.0
var _toggle_cd := 0.0
var _lock_cd := 0.0
var _break_hits := 0
var _broken := false
var _blocker: StaticBody2D = null
var _size := Vector2(28, 118)

func setup_door(p_world: World, pos: Vector2, vertical: bool) -> void:
	super.setup(p_world, pos)
	display_name = "Door"
	radius = 30.0
	_size = Vector2(28, 118) if vertical else Vector2(118, 28)

	_blocker = StaticBody2D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = _size
	cs.shape = rect
	_blocker.add_child(cs)
	_blocker.set_meta("owner_obj", self)
	_blocker.set_script(preload("res://scripts/breakable_proxy.gd"))
	add_child(_blocker)

func can_possess() -> bool:
	return occupant == null and not _broken

func primary(_aim: Vector2) -> void:
	if _broken or _toggle_cd > 0.0 or locked:
		return
	open = not open
	_toggle_cd = Tuning.DOOR_TOGGLE_CD

func secondary(_aim: Vector2) -> void:
	if _broken or _lock_cd > 0.0 or open or locked:
		return
	locked = true
	_lock_time = Tuning.DOOR_LOCK_TIME
	_lock_cd = Tuning.DOOR_LOCK_CD

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if _toggle_cd > 0.0:
		_toggle_cd = maxf(0.0, _toggle_cd - d)
	if _lock_cd > 0.0:
		_lock_cd = maxf(0.0, _lock_cd - d)
	if locked:
		_lock_time -= d
		if _lock_time <= 0.0:
			locked = false

	if _blocker != null:
		_blocker.process_mode = Node.PROCESS_MODE_DISABLED if (open or _broken) \
			else Node.PROCESS_MODE_INHERIT
		var cs := _blocker.get_child(0) as CollisionShape2D
		if cs != null:
			cs.set_deferred("disabled", open or _broken)
	queue_redraw()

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

func _draw() -> void:
	var font := ThemeDB.fallback_font
	if _broken:
		draw_rect(Rect2(-_size.x / 2.0, -_size.y / 2.0, _size.x, _size.y),
			Color(0.3, 0.22, 0.16, 0.25))
		draw_string(font, Vector2(-20, 0), "broken", HORIZONTAL_ALIGNMENT_LEFT, -1, 10,
			Color(1, 1, 1, 0.35))
		return

	if open:
		# Show the frame only, so the gap is readable.
		draw_rect(Rect2(-_size.x / 2.0, -_size.y / 2.0, _size.x, _size.y),
			Color(0.35, 0.26, 0.18, 0.22))
		draw_rect(Rect2(-_size.x / 2.0, -_size.y / 2.0, _size.x, _size.y),
			Color(0.5, 0.4, 0.3, 0.5), false, 2.0)
	else:
		var col := Color(0.46, 0.33, 0.22)
		if locked:
			col = Color(0.62, 0.30, 0.26)
		draw_rect(Rect2(-_size.x / 2.0, -_size.y / 2.0, _size.x, _size.y), col)
		draw_rect(Rect2(-_size.x / 2.0, -_size.y / 2.0, _size.x, _size.y),
			Color(0.16, 0.11, 0.07), false, 2.0)
		if locked:
			var left := Tuning.DOOR_BREAK_HITS - _break_hits
			draw_string(font, Vector2(-24, -_size.y / 2.0 - 6.0), "LOCKED x%d" % left,
				HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 0.6, 0.55, 0.9))

	draw_occupied_halo()
	draw_label()
