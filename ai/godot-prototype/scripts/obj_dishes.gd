class_name ObjDishes
extends Possessable

## Dishes -- two seconds of crockery hanging in the air, then all of it at once.
## The longest telegraph in the house, and the biggest single punishment for
## ignoring it. Two volleys and the trolley is spent.

const PER_VOLLEY := 7

var uses := Tuning.DISHES_USES
var _float := 0.0
var _cd := 0.0
var _aim := Vector3.RIGHT
var _swing := 0
var _things: Array[Node3D] = []
var _rest_at: Array[Vector3] = []
var _seen_float := false
var _lift := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Dishes"
	radius = 22.0 * Tuning.S

func label_height() -> float:
	return 1.5

func verbs() -> Array:
	return ["Throw the lot", "--"]

func about() -> Array:
	return ["They rise, then fly where you point", ""]

func _build_visual() -> void:
	var s := Sculpt.new()
	for y in [0.32, 0.80]:
		s.box(Sculpt.WOOD, Vector3(0, y, 0), Vector3(0.96, 0.04, 0.58), Manor.WALNUT * 1.3, 0.015)
		for k in [-1.0, 1.0]:
			s.rod(Sculpt.METAL, Vector3(-0.47, y + 0.07, k * 0.28), Vector3(0.47, y + 0.07, k * 0.28), 0.010, Manor.BRASS)
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			s.rod(Sculpt.METAL, Vector3(x * 0.46, 0.10, z * 0.27), Vector3(x * 0.46, 0.92, z * 0.27), 0.016, Manor.BRASS)
			s.cyl(Sculpt.METAL, Vector3(x * 0.46 - 0.015, 0.07, z * 0.27), 0.07, 0.07, 0.03, Manor.IRON, 14, Basis(Vector3.BACK, -PI / 2))
	s.rod(Sculpt.METAL, Vector3(0.52, 0.98, -0.27), Vector3(0.52, 0.98, 0.27), 0.018, Manor.BRASS)
	s.lathe(Sculpt.PAINT, Vector3(-0.2, 0.34, 0), [Vector2(0.10, 0), Vector2(0.17, 0.08), Vector2(0.14, 0.18), Vector2(0.05, 0.22), Vector2(0.02, 0.26), Vector2(0, 0.27)], Color(0.72, 0.76, 0.86), 14)
	_skin.append(s.node(self))
	for i in PER_VOLLEY * uses:
		var n := Book.make_model(Vector3.BACK, Book.PLATE if i % 7 < 4 else Book.KNIFE, false)
		var col := i % 7
		var at := Vector3(-0.32 + (col % 4) * 0.21, 0.835 + 0.022 * (i / 7), -0.13 if col < 4 else 0.15)
		n.position = at
		add_child(n)
		_things.append(n)
		_rest_at.append(at)
	_add_eyes(self, Vector3(0, 0.56, 0.30), 0.15, 0.08)

func is_ready() -> bool:
	return uses > 0 and _float <= 0.0 and _cd <= 0.0

func can_release() -> bool:
	return _float <= 0.0

func primary(aim: Vector3) -> void:
	if not is_ready():
		return
	_float = Tuning.DISHES_FLOAT
	_aim = World.flat(aim).normalized()
	_swing += 1

func incoming_attack() -> Dictionary:
	# Only worth flinching at in the last moment; the volley itself is tracked
	# as projectiles once it is in the air.
	return {}

func usefulness(at: Vector3) -> float:
	var d := World.flat_dist(global_position, at)
	return clampf(1.1 - d / 11.0, 0.0, 0.85) * (1.0 if world.open_between(global_position, at) else 0.2)

func bot_act(bot: BotInput) -> bool:
	var d := dist_to_body()
	var near := d < 8.0 and world.open_between(global_position, body().global_position)
	if _float > 0.0:             # keep tracking until it goes
		bot.aim_at(self, _float + d / Tuning.BOOK_SPEED)
		return true
	if near and bot.may_fire(self):
		bot._shoot(self, 0.5)
	return near

func net_state() -> Array:
	return [uses, _float, _cd]

func apply_net(s: Array) -> void:
	uses = s[0]
	_float = s[1]
	_cd = s[2]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		if _float > 0.0:
			# It follows the reticle right up to the throw.
			if occupant != null:
				_aim = World.flat(occupant.input.aim_dir(global_position, world.camera)).normalized()
			_float -= d
			if _float <= 0.0:
				_throw()
				if uses <= 0:
					destroy()
					return
	var up := _float > 0.0
	if up and not _seen_float:
		Sfx.at("dish_float", global_position, 0.0, 0.0)
	_seen_float = up
	_lift = move_toward(_lift, 1.0 if up else 0.0, delta * (1.6 if up else 20.0))
	var t := Time.get_ticks_msec() / 1000.0
	var shown := PER_VOLLEY * uses
	for i in _things.size():
		var n := _things[i]
		n.visible = i < shown
		var flying := i >= shown - PER_VOLLEY
		var a := t * 2.4 + TAU * (i % PER_VOLLEY) / PER_VOLLEY
		var high := Vector3(sin(a) * 0.62, 1.45 + 0.16 * sin(t * 5.0 + i), cos(a) * 0.62)
		n.position = _rest_at[i].lerp(high, smoothstep(0.0, 1.0, _lift)) if flying else _rest_at[i] + _tremble(0.006 if is_haunted() else 0.0)
		n.rotation = Vector3(sin(t * 6.0 + i), a, cos(t * 5.0 + i)) * _lift if flying else Vector3.ZERO
	update_common(("%d %s left" % [uses, "volley" if uses == 1 else "volleys"]) if occupant_known() else "",
		1.0 - _float / Tuning.DISHES_FLOAT if up else 0.0)

func _throw() -> void:
	uses -= 1
	_cd = 1.0
	for i in PER_VOLLEY:
		var spread := deg_to_rad(Tuning.DISHES_SPREAD) * (i / float(PER_VOLLEY - 1) - 0.5)
		var dir := _aim.rotated(Vector3.UP, spread)
		var p := Book.new()
		p.setup(world, global_position + dir * (radius + 0.25), dir, credit(), Book.PLATE if i % 2 == 0 else Book.KNIFE)
		world.add_child(p)
		world.register_book(p)

func destroy() -> void:
	Sfx.at("wood_break", global_position, -2.0)
	Fx.burst(world, global_position + Vector3(0, 0.6, 0), Color(0.8, 0.8, 0.85, 0.7), 30, 4.0, 0.14, 0.8, -8.0, true)
	super()
