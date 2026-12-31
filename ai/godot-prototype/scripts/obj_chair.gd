class_name ObjChair
extends ObjBox

## Chair -- the Trunk's nimbler cousin: the same lunge, quicker and shorter,
## and it hurts less. It gallops instead of biting.

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Chair"
	radius = 17.0 * Tuning.S
	reach = Tuning.CHAIR_LUNGE_DIST
	windup = Tuning.CHAIR_WINDUP
	bite = Tuning.CHAIR_DAMAGE

func label_height() -> float:
	return 1.6

func _build_visual() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	_model = Node3D.new()
	_model.rotation.y = yaw
	_model.scale = Vector3.ONE * 1.22
	_pivot.add_child(_model)
	var s := Sculpt.new()
	var seat: Color = [Color(0.45, 0.08, 0.12), Color(0.12, 0.28, 0.24), Color(0.20, 0.16, 0.40)][absi(net_index) % 3]
	world.manor._chair(s, Vector3.ZERO, 0.0, Manor.MAHOGANY, seat)
	for k in [-1.0, 1.0]:       # arms, so it can look as if it means it
		s.rod(Sculpt.WOOD, Vector3(k * 0.23, 0.66, -0.2), Vector3(k * 0.23, 0.62, 0.17), 0.026, Manor.MAHOGANY)
		s.rod(Sculpt.WOOD, Vector3(k * 0.21, 0.42, 0.14), Vector3(k * 0.23, 0.62, 0.14), 0.02, Manor.MAHOGANY)
		s.ball(Sculpt.WOOD, Vector3(k * 0.23, 0.62, 0.19), Vector3(0.04, 0.035, 0.05), Manor.MAHOGANY * 1.3, 8)
	_skin.append(s.node(_model))
	_add_eyes(_model, Vector3(0, 0.88, -0.175), 0.085, 0.058)

func _animate(delta: float) -> void:
	if _state != _seen_state:
		match _state:
			S.WINDUP: Sfx.at("chair_scrape", global_position, -4.0)
			S.LUNGE: Fx.burst(world, _home + Vector3(0, 0.12, 0), Color(0.7, 0.62, 0.5, 0.35), 10, 2.0, 0.45, 0.6, 0.3, true)
			S.RETURN:
				Sfx.at("wood_hit", global_position, -4.0)
				world.shake(0.12, global_position)
		_seen_state = _state
	var hop := 0.0
	if _state == S.LUNGE:
		hop = sin(PI * (1.0 - maxf(_t, 0.0) / Tuning.BOX_LUNGE_TIME)) * 0.45
	elif _state == S.RETURN:
		hop = absf(sin(_t * 26.0)) * 0.10
	elif is_haunted():
		hop = maxf(0.0, sin(Time.get_ticks_msec() / 210.0 + net_index)) * 0.018
	_turn_to_aim(delta)
	_model.position = _tremble(0.02 if _state == S.WINDUP else 0.0) + Vector3(0, hop, 0)
