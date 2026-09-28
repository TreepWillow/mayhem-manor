class_name ObjBookshelf
extends Possessable

## Bookshelf -- ranged chip damage from a finite magazine, plus a one-shot
## "fall over" that turns it into a breakable blocker.
##
## Tests two things at once: sustained pressure, and a consumable that
## permanently disarms a piece of the manor.

var _cd := 0.0
var _windup := 0.0
var _pending_aim := Vector2.RIGHT
var books := Tuning.SHELF_MAGAZINE
var fallen := false
var _break_hits := 0
var _blocker: StaticBody2D = null

func setup(p_world: World, pos: Vector2) -> void:
	super.setup(p_world, pos)
	display_name = "Bookshelf"
	radius = 30.0

func can_possess() -> bool:
	return occupant == null and not fallen

func can_release() -> bool:
	return _windup <= 0.0

func primary(aim: Vector2) -> void:
	if fallen or _cd > 0.0 or _windup > 0.0 or books <= 0:
		return
	_pending_aim = aim.normalized()
	_windup = Tuning.SHELF_WINDUP

func secondary(_aim: Vector2) -> void:
	if fallen:
		return
	_fall_over()

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if _cd > 0.0:
		_cd = maxf(0.0, _cd - d)
	if _windup > 0.0:
		_windup -= d
		if _windup <= 0.0:
			_throw()
	queue_redraw()

func _throw() -> void:
	books -= 1
	_cd = Tuning.SHELF_CD
	var book := Book.new()
	book.setup(world, global_position + _pending_aim * (radius + 10.0), _pending_aim, occupant)
	world.add_child(book)

func _fall_over() -> void:
	fallen = true
	# Damage anything caught underneath.
	var b := body()
	if b != null and global_position.distance_to(b.global_position) <= Tuning.SHELF_FALL_RADIUS:
		hit_body(Tuning.SHELF_FALL_DAMAGE)
	# The ghost is evicted -- a fallen shelf is furniture, not a weapon.
	if occupant != null:
		occupant.release_object()
	# Becomes a solid obstacle the body has to break through.
	_blocker = StaticBody2D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	var cs := CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(radius * 2.6, radius * 1.4)
	cs.shape = rect
	_blocker.add_child(cs)
	_blocker.set_meta("owner_obj", self)
	_blocker.set_script(preload("res://scripts/breakable_proxy.gd"))
	add_child(_blocker)
	queue_redraw()

## Called by the proxy when the body shoulders into the fallen shelf.
func on_bumped() -> void:
	_break_hits += 1
	if _break_hits >= Tuning.SHELF_BREAK_HITS:
		queue_free()

func _draw() -> void:
	if fallen:
		draw_rect(Rect2(-radius * 1.3, -radius * 0.7, radius * 2.6, radius * 1.4),
			Color(0.36, 0.26, 0.18))
		draw_rect(Rect2(-radius * 1.3, -radius * 0.7, radius * 2.6, radius * 1.4),
			Color(0.15, 0.1, 0.06), false, 2.0)
		var left := Tuning.SHELF_BREAK_HITS - _break_hits
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(-radius, radius * 1.1), "fallen -- %d shoves" % left,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.45))
		return

	var col := Color(0.42, 0.30, 0.20)
	if _windup > 0.0:
		col = col.lerp(Color(1, 0.95, 0.8), 0.5)
	draw_rect(Rect2(-radius * 0.7, -radius, radius * 1.4, radius * 2.0), col)
	draw_rect(Rect2(-radius * 0.7, -radius, radius * 1.4, radius * 2.0),
		Color(0.16, 0.11, 0.07), false, 2.0)
	# Shelf rows double as the ammo readout.
	for i in 4:
		var y := -radius + 10.0 + i * 13.0
		draw_line(Vector2(-radius * 0.6, y), Vector2(radius * 0.6, y), Color(0.2, 0.14, 0.1), 1.5)
	draw_occupied_halo()
	draw_label()
	if occupant != null:
		var font2 := ThemeDB.fallback_font
		draw_string(font2, Vector2(-radius, radius + 13.0), "books: %d" % books,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.5))
