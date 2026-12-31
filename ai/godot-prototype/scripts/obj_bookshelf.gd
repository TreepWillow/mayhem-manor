class_name ObjBookshelf
extends Possessable

## Bookshelf -- ranged chip damage from a finite magazine, plus a one-shot
## "fall over" that turns it into a breakable blocker.
##
## Tests two things at once: sustained pressure, and a consumable that
## permanently disarms a piece of the manor.

const SHELF_COLOR := Color(0.42, 0.30, 0.20)
const FALLEN_COLOR := Color(0.36, 0.26, 0.18)

## The footprint it occupies once toppled, in multiples of `radius`. Carried
## over from the 2D build, where it was the blocker's rectangle.
const FALLEN_X := 2.6
const FALLEN_Z := 1.4
const FALLEN_HEIGHT := 0.9

var _cd := 0.0
var _windup := 0.0
var _pending_aim := Vector3.RIGHT
var books := Tuning.SHELF_MAGAZINE
var fallen := false
var _break_hits := 0
var _blocker: StaticBody3D = null

var _standing: MeshInstance3D
var _lying: MeshInstance3D
var _solid: StaticBody3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Bookshelf"
	radius = 30.0 * Tuning.S

func label_height() -> float:
	return 2.3

func _build_visual() -> void:
	_standing = Vis.box(Vector3(radius * 1.4, 2.0, radius * 0.7), SHELF_COLOR)
	_standing.position.y = 1.0
	add_child(_standing)

	# Solid while it is still standing: a bookshelf the body could walk through
	# would not narrow the room it is lining, and narrowing rooms is most of why
	# the furniture is placed where it is.
	_solid = _static_box(Vector3(radius * 1.4, 2.0, radius * 0.7), 1.0)
	add_child(_solid)

	_lying = Vis.box(Vector3(radius * FALLEN_X, FALLEN_HEIGHT, radius * FALLEN_Z),
		FALLEN_COLOR)
	_lying.position.y = FALLEN_HEIGHT / 2.0
	_lying.visible = false
	add_child(_lying)

func can_possess() -> bool:
	return occupant == null and not fallen

func can_release() -> bool:
	return _windup <= 0.0

func is_ready() -> bool:
	return not fallen and _cd <= 0.0 and _windup <= 0.0 and books > 0

func nav_footprint() -> Rect2:
	# Once toppled it is a delay to shoulder through, not a wall, so the grid
	# lets the body try it.
	return Rect2() if fallen else _foot(position, Vector2(radius * 1.4, radius * 0.7))

func primary(aim: Vector3) -> void:
	if fallen or _cd > 0.0 or _windup > 0.0 or books <= 0:
		return
	_pending_aim = World.flat(aim).normalized()
	_windup = Tuning.SHELF_WINDUP

func secondary(_aim: Vector3) -> void:
	if fallen:
		return
	_fall_over()

func net_state() -> Array:
	return [fallen, books, _break_hits, _windup]

func apply_net(s: Array) -> void:
	books = s[1]
	_break_hits = s[2]
	_windup = s[3]
	if s[0] and not fallen:
		fallen = true
		_show_fallen()

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		if _cd > 0.0:
			_cd = maxf(0.0, _cd - d)
		if _windup > 0.0:
			_windup -= d
			if _windup <= 0.0:
				_throw()

	if not fallen:
		var col := SHELF_COLOR
		if _windup > 0.0:
			col = col.lerp(Color(1, 0.95, 0.8), 0.5)
		Vis.set_color(_standing, col)

	if fallen:
		update_common("fallen -- %d shoves" % (Tuning.SHELF_BREAK_HITS - _break_hits))
	elif occupant_known():
		update_common("books: %d" % books)
	else:
		update_common()

func _throw() -> void:
	books -= 1
	_cd = Tuning.SHELF_CD
	var book := Book.new()
	book.setup(world, global_position + _pending_aim * (radius + 0.25),
		_pending_aim, occupant)
	world.add_child(book)
	world.register_book(book)

func _fall_over() -> void:
	fallen = true
	# Damage anything caught underneath.
	if body() != null and dist_to_body() <= Tuning.SHELF_FALL_RADIUS:
		hit_body(Tuning.SHELF_FALL_DAMAGE)
	# The ghost is evicted -- a fallen shelf is furniture, not a weapon.
	if occupant != null:
		occupant.release_object()
	_show_fallen()

## The visual and physical half of toppling, with none of the consequences --
## what a client does when a snapshot says this shelf has gone over.
func _show_fallen() -> void:
	if _standing != null:
		_standing.visible = false
	if _solid != null:
		# The toppled blocker below takes over from here.
		_solid.queue_free()
		_solid = null
	if _lying != null:
		_lying.visible = true
	if _label != null:
		_label.position.y = 1.0

	# Becomes a solid obstacle the body has to break through.
	_blocker = StaticBody3D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * FALLEN_X, FALLEN_HEIGHT, radius * FALLEN_Z)
	cs.shape = box
	cs.position.y = FALLEN_HEIGHT / 2.0
	_blocker.add_child(cs)
	_blocker.set_meta("owner_obj", self)
	_blocker.set_script(preload("res://scripts/breakable_proxy.gd"))
	add_child(_blocker)
	world.nav_changed()

## Called by the proxy when the body shoulders into the fallen shelf.
func on_bumped() -> void:
	_break_hits += 1
	if _break_hits >= Tuning.SHELF_BREAK_HITS:
		destroy()
