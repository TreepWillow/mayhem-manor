class_name ObjBookshelf
extends Possessable

## Bookshelf -- ranged chip damage from a finite magazine, plus a one-shot
## "fall over" that turns it into a breakable blocker.
##
## Tests two things at once: sustained pressure, and a consumable that
## disarms a piece of the manor for a while.

## It topples forwards, off its wall and across the lane it was standing over.
const HEIGHT := 2.1
const FALLEN_HEIGHT := 0.55

var _cd := 0.0
var _windup := 0.0
var _pending_aim := Vector3.RIGHT
var books := Tuning.SHELF_MAGAZINE
var fallen := false
## What a Dresser changes about it.
var ammo_name := "books"
var ammo_kind := Book.BOOK
var _break_hits := 0
var _blocker: StaticBody3D = null

var _model: Node3D                  # hinged along the front edge of its base
var _ammo: Array[MeshInstance3D] = []
var _seen_books := Tuning.SHELF_MAGAZINE
var _seen_hits := 0
var _drop := 0.0
var _solid: StaticBody3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Bookshelf"
	radius = 30.0 * Tuning.S

func label_height() -> float:
	return 2.3

func _build_visual() -> void:
	rotation.y = yaw
	var w := radius * 1.4
	var d := radius * 0.7
	_model = Node3D.new()
	_model.position.z = d / 2.0
	add_child(_model)
	var s := Sculpt.new()
	var wood := Manor.WALNUT * 1.1
	var mid := -d / 2.0
	s.box(Sculpt.WOOD, Vector3(0, HEIGHT / 2, -d + 0.02), Vector3(w, HEIGHT, 0.04), wood * 0.55, 0.004)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.03), HEIGHT / 2, mid), Vector3(0.06, HEIGHT, d), wood, 0.012)
		s.ball(Sculpt.WOOD, Vector3(k * (w / 2 - 0.06), HEIGHT + 0.11, mid + 0.1), Vector3(0.05, 0.075, 0.05), wood * 1.2, 10)
	s.box(Sculpt.WOOD, Vector3(0, 0.07, mid), Vector3(w, 0.14, d), wood, 0.015)
	s.box(Sculpt.WOOD, Vector3(0, HEIGHT - 0.03, mid), Vector3(w + 0.10, 0.09, d + 0.06), wood * 1.2, 0.03)
	var rows := 5
	var pitch := (HEIGHT - 0.24) / rows
	var rng := RandomNumberGenerator.new()
	rng.seed = 40 + net_index
	for r in rows:
		var y := 0.14 + r * pitch
		s.box(Sculpt.WOOD, Vector3(0, y + 0.01, mid), Vector3(w - 0.06, 0.035, d - 0.03), wood, 0.008)
		var x := -w / 2 + 0.075
		var slot := 0
		while x < w / 2 - 0.11:
			var bw := rng.randf_range(0.035, 0.07)
			var bh := rng.randf_range(0.20, pitch - 0.07)
			var bd := rng.randf_range(0.24, 0.32)
			var col := Color.from_hsv([0.0, 0.03, 0.08, 0.36, 0.60, 0.75][rng.randi() % 6], rng.randf_range(0.45, 0.8), rng.randf_range(0.18, 0.46))
			# The eight it can throw stick out of the shelf at eye level, so the
			# magazine can be counted from across the room.
			var throwable: bool = r == 2 and slot >= 1 and _ammo.size() < Tuning.SHELF_MAGAZINE
			if throwable:
				bw = 0.075
				bh = pitch - 0.10
				bd = 0.36
			var at := Vector3(x + bw / 2, y + 0.03 + bh / 2, -0.05 - bd / 2 + (0.06 if throwable else 0.0))
			var into := Sculpt.new() if throwable else s
			var lean := Basis(Vector3.BACK, rng.randf_range(-0.05, 0.05))
			into.box(Sculpt.CLOTH, at, Vector3(bw, bh, bd), col * (1.5 if throwable else 1.0), 0.008, lean)
			for q in [0.32, -0.32]:
				into.box(Sculpt.METAL, at + Vector3(0, bh * q, 0.004), Vector3(bw + 0.004, 0.012, bd), Manor.BRASS, 0.002, lean)
			if throwable:
				var mi := into.node(_model)
				_ammo.append(mi)
				_skin.append(mi)
			x += bw + 0.006
			slot += 1
	_skin.append(s.node(_model))
	_add_eyes(_model, Vector3(0, 0.14 + pitch * 3.55, 0.03), 0.17, 0.10)

	# Solid while it is still standing: a bookshelf the body could walk through
	# would not narrow the room it is lining, and narrowing rooms is most of why
	# the furniture is placed where it is.
	_solid = _static_box(Vector3(w, 2.0, d), 1.0)
	add_child(_solid)

func verbs() -> Array:
	return ["Throw a book", "Topple"]

func about() -> Array:
	return ["%d %s left. Aim with the mouse" % [books, ammo_name], "Falls on anyone close. Gone for a while"]

func second_waits() -> String:
	return "Already fallen" if fallen else ""

func can_possess() -> bool:
	return occupant == null and not fallen

func used_up() -> bool:
	return fallen or books <= 0

## Standing, it is only restocked. Fallen, it falls to bits, and a new one is
## built against the wall.
func mend() -> void:
	if fallen:
		destroy()
	else:
		books = Tuning.SHELF_MAGAZINE

func can_release() -> bool:
	return _windup <= 0.0

func is_ready() -> bool:
	return not fallen and _cd <= 0.0 and _windup <= 0.0 and books > 0

func nav_footprint() -> Rect2:
	# Once toppled it is a delay to shoulder through, not a wall, so the grid
	# lets the body try it.
	return Rect2() if fallen else _foot(position,
		Vector2(radius * 0.7, radius * 1.4) if absf(sin(yaw)) > 0.5 else Vector2(radius * 1.4, radius * 0.7))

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

	_animate(delta)
	var charge := clampf(1.0 - _windup / Tuning.SHELF_WINDUP, 0.0, 1.0) if _windup > 0.0 else 0.0
	if fallen:
		update_common("fallen -- %d shoves" % (Tuning.SHELF_BREAK_HITS - _break_hits))
	elif occupant_known():
		update_common("%d %s%s" % [books, ammo_name, "" if _cd <= 0.0 else "  ..."], charge)
	else:
		update_common("", charge)

func _animate(delta: float) -> void:
	if books < _seen_books:
		Sfx.at("book_throw", global_position, 0.0)
		Fx.burst(world, global_position + Vector3(0, 1.2, 0), Color(0.9, 0.85, 0.7, 0.4), 8, 1.6, 0.3, 0.5, 0.0, true)
	_seen_books = books
	for i in _ammo.size():
		_ammo[i].visible = i < books and not fallen
	if _break_hits > _seen_hits:
		Sfx.at("wood_hit", global_position, 1.0)
		Fx.burst(world, global_position + global_transform.basis.z + Vector3(0, 0.5, 0), Color(0.6, 0.4, 0.25, 0.5), 14, 3.0, 0.18, 0.6, -6.0, true)
	_seen_hits = _break_hits
	if fallen:
		# Gathers speed on the way over, then settles with one bounce.
		var before := _drop
		_drop += delta * 2.6
		var u := minf(_drop, 1.0)
		var tip := u * u * (PI / 2.0 - 0.04)
		if _drop > 1.0:
			tip -= maxf(0.0, sin((_drop - 1.0) * PI / 0.45)) * 0.10 * (1.0 if _drop < 1.45 else 0.0)
		_model.rotation.x = tip
		_model.position = Vector3(0, 0, radius * 0.35)
		if before < 1.0 and _drop >= 1.0:
			Sfx.at("shelf_crash", global_position, 5.0)
			world.shake(0.6, global_position)
			Fx.burst(world, global_position + global_transform.basis.z * 1.2 + Vector3(0, 0.2, 0), Color(0.7, 0.62, 0.5, 0.4), 34, 3.4, 0.9, 1.1, 0.2, true)
	else:
		_model.rotation.x = 0.05 * (1.0 if _windup > 0.0 else 0.0) + sin(Time.get_ticks_msec() / 170.0) * (0.006 if is_haunted() else 0.0)
		_model.position = Vector3(0, 0, radius * 0.35) + _tremble(0.012 if _windup > 0.0 else 0.0)

func _throw() -> void:
	books -= 1
	_cd = Tuning.SHELF_CD
	var book := Book.new()
	book.setup(world, global_position + _pending_aim * (radius + 0.25),
		_pending_aim, credit(), ammo_kind)
	world.add_child(book)
	world.register_book(book)

func _fall_over() -> void:
	fallen = true
	used_for = 0.0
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
	Sfx.at("shelf_creak", global_position, 2.0)
	if _solid != null:
		# The toppled blocker below takes over from here.
		_solid.queue_free()
		_solid = null
	if _label != null:
		_label.position.y = 1.0

	# Becomes a solid obstacle the body has to break through.
	_blocker = StaticBody3D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(radius * 1.4, FALLEN_HEIGHT + 0.35, HEIGHT)
	cs.shape = box
	cs.position = Vector3(0, (FALLEN_HEIGHT + 0.35) / 2.0, radius * 0.35 + HEIGHT / 2.0)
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

func destroy() -> void:
	Sfx.at("wood_break", global_position, 3.0)
	Fx.burst(world, global_position + global_transform.basis.z + Vector3(0, 0.5, 0), Color(0.5, 0.33, 0.2, 0.6), 40, 5.0, 0.2, 0.9, -8.0, true)
	super()
