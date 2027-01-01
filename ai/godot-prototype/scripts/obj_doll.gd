class_name ObjDoll
extends ObjWalker

## Doll -- the only thing in the house that can chase you. Three seconds of legs
## and a very small knife.

const DRESS := [Color(0.46, 0.10, 0.16), Color(0.18, 0.26, 0.46), Color(0.70, 0.62, 0.48), Color(0.26, 0.38, 0.24)]
const HAIR := [Color(0.62, 0.40, 0.14), Color(0.10, 0.06, 0.05), Color(0.46, 0.14, 0.06)]

var _slash_cd := 0.0
var _slash := 0.0             # > 0 while the arm is up
var _slash_dir := Vector3.BACK
var _slashes := 0
var _seen_slashes := 0
var _swipe := 1.0
var _head: Node3D
var _arm: Node3D
var _other: Node3D
var _legs: Array[Node3D] = []
var _patter := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Doll"
	radius = 16.0 * Tuning.S
	walk_for = Tuning.DOLL_WALK_TIME
	walk_cd = Tuning.DOLL_WALK_CD
	pace = Tuning.DOLL_SPEED

func label_height() -> float:
	return 1.45

func verbs() -> Array:
	return ["Walk", "Slash"]

func about() -> Array:
	return ["Get up and walk for 3s", "Cuts whoever is close"]

func _build_visual() -> void:
	_model = Node3D.new()
	_model.rotation.y = yaw
	add_child(_model)
	var pick := absi(net_index)
	var dress: Color = DRESS[pick % DRESS.size()]
	var hair: Color = HAIR[pick % HAIR.size()]
	var china := Color(0.90, 0.80, 0.74)
	var s := Sculpt.new()
	# A bell of a frock, lace at the hem and a bow behind.
	s.lathe(Sculpt.CLOTH, Vector3(0, 0.20, 0), [Vector2(0.0, 0.02), Vector2(0.27, 0.0), Vector2(0.29, 0.03), Vector2(0.21, 0.18), Vector2(0.11, 0.32), Vector2(0.10, 0.36), Vector2(0.13, 0.46), Vector2(0.10, 0.54), Vector2(0.04, 0.57)], dress, 18)
	for i in 16:
		var a := TAU * i / 16.0
		s.ball(Sculpt.CLOTH, Vector3(sin(a) * 0.28, 0.205, cos(a) * 0.28), Vector3(0.045, 0.028, 0.045), Manor.CREAM, 7)
	s.lathe(Sculpt.CLOTH, Vector3(0, 0.53, 0), [Vector2(0.10, 0), Vector2(0.115, 0.02), Vector2(0.10, 0.045)], Manor.CREAM, 14)
	for k in [-1.0, 1.0]:
		s.ball(Sculpt.CLOTH, Vector3(k * 0.075, 0.55, -0.13), Vector3(0.075, 0.05, 0.03), Manor.CREAM, 10, Basis(Vector3.BACK, k * 0.4))
	_skin.append(s.node(_model))
	for k in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(k * 0.075, 0.26, 0)
		_model.add_child(leg)
		var l := Sculpt.new()
		l.cyl(Sculpt.PAINT, Vector3(0, -0.21, 0), 0.034, 0.04, 0.22, Color(0.86, 0.84, 0.82), 10)
		l.ball(Sculpt.PAINT, Vector3(0, -0.225, 0.03), Vector3(0.045, 0.035, 0.075), Color(0.06, 0.04, 0.05), 10)
		_skin.append(l.node(leg))
		_legs.append(leg)
	_other = _make_arm(-1.0, dress, china, false)
	_arm = _make_arm(1.0, dress, china, true)

	_head = Node3D.new()
	_head.position.y = 0.78
	_model.add_child(_head)
	var h := Sculpt.new()
	h.ball(Sculpt.PAINT, Vector3(0, 0.16, 0), Vector3(0.175, 0.185, 0.165), china, 20)
	h.ball(Sculpt.CLOTH, Vector3(0, 0.22, -0.035), Vector3(0.195, 0.18, 0.175), hair, 16)
	for k in [-1.0, 1.0]:
		for j in 4:           # ringlets
			h.ball(Sculpt.CLOTH, Vector3(k * (0.175 + 0.012 * (j % 2)), 0.16 - j * 0.065, -0.01), Vector3(0.05, 0.045, 0.05), hair * (0.85 + 0.15 * (j % 2)), 8)
		h.ball(Sculpt.PAINT, Vector3(k * 0.068, 0.165, 0.146), Vector3(0.042, 0.047, 0.02), Color(0.96, 0.95, 0.92), 12)
		h.ball(Sculpt.PAINT, Vector3(k * 0.068, 0.162, 0.162), Vector3(0.024, 0.030, 0.010), Color(0.10, 0.22, 0.34), 10)
		h.ball(Sculpt.PAINT, Vector3(k * 0.068, 0.162, 0.170), Vector3(0.012, 0.015, 0.006), Color(0.01, 0.01, 0.02), 8)
		h.ball(Sculpt.PAINT, Vector3(k * 0.105, 0.105, 0.128), Vector3(0.032, 0.024, 0.012), Color(0.86, 0.38, 0.36), 8)
		h.box(Sculpt.PAINT, Vector3(k * 0.068, 0.225, 0.150), Vector3(0.06, 0.010, 0.012), hair * 0.7, 0.003, Basis(Vector3.BACK, -k * 0.35))
		h.ball(Sculpt.CLOTH, Vector3(k * 0.075, 0.40, 0.0), Vector3(0.085, 0.05, 0.035), dress * 1.4, 10, Basis(Vector3.BACK, k * 0.5))
	h.ball(Sculpt.PAINT, Vector3(0, 0.075, 0.150), Vector3(0.028, 0.014, 0.012), Color(0.66, 0.06, 0.10), 8)
	# The crack: every one of them has been dropped at least once.
	var from := Vector3(-0.03, 0.30, 0.118)
	for p in [Vector3(-0.055, 0.262, 0.135), Vector3(-0.035, 0.232, 0.150), Vector3(-0.075, 0.205, 0.147), Vector3(-0.105, 0.14, 0.133)]:
		h.rod(Sculpt.PAINT, from, p, 0.0035, Color(0.12, 0.08, 0.08), 5)
		from = p
	_skin.append(h.node(_head))
	_add_eyes(_head, Vector3(0, 0.165, 0.182), 0.068, 0.040)

func _make_arm(k: float, dress: Color, china: Color, knife: bool) -> Node3D:
	var arm := Node3D.new()
	arm.position = Vector3(k * 0.12, 0.70, 0)
	_model.add_child(arm)
	var s := Sculpt.new()
	s.ball(Sculpt.CLOTH, Vector3(k * 0.02, -0.02, 0), Vector3(0.062, 0.06, 0.062), dress * 1.15, 10)
	s.rod(Sculpt.PAINT, Vector3(k * 0.03, -0.05, 0), Vector3(k * 0.05, -0.22, 0.02), 0.024, china)
	s.ball(Sculpt.PAINT, Vector3(k * 0.05, -0.245, 0.02), Vector3(0.032, 0.036, 0.032), china, 10)
	if knife:
		s.rod(Sculpt.WOOD, Vector3(k * 0.05, -0.25, -0.01), Vector3(k * 0.05, -0.25, 0.09), 0.016, Manor.EBONY)
		s.box(Sculpt.METAL, Vector3(k * 0.05, -0.245, 0.20), Vector3(0.008, 0.045, 0.22), Color(0.86, 0.88, 0.92), 0.002)
	_skin.append(s.node(arm))
	return arm

func can_release() -> bool:
	return _slash <= 0.0

func secondary(aim: Vector3) -> void:
	if _slash_cd > 0.0 or _slash > 0.0:
		return
	# Mid-chase it cuts at whatever it is running towards; standing, at the reticle.
	_slash_dir = Vector3(sin(_face), 0, cos(_face)) if walking() and _speed > 1.0 else World.flat(aim).normalized()
	_slash = Tuning.DOLL_SLASH_WINDUP
	_swing += 1

func incoming_attack() -> Dictionary:
	if _slash <= 0.0 or dist_to_body() > Tuning.DOLL_SLASH_RANGE + 0.4:
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _slash_dir, "eta": _slash}

func usefulness(at: Vector3) -> float:
	return clampf(1.15 - World.flat_dist(global_position, at) / 13.0, 0.0, 0.95) * (0.5 if _cd > 2.5 else 1.0)

func bot_act(bot: BotInput) -> bool:
	var d := dist_to_body()
	if d < Tuning.DOLL_SLASH_RANGE * 0.9 and _slash_cd <= 0.0 and _slash <= 0.0 and bot._hold_fire <= 0.0:
		bot.aim_at(self, Tuning.DOLL_SLASH_WINDUP)
		bot.press(PlayerInput.A_SECONDARY)
		bot._rest()
	if walking():
		_chase(bot)
		return true
	if d < 13.0 and d > 1.0 and bot.may_fire(self):
		bot.press(PlayerInput.A_PRIMARY)
		return true
	return d < 9.0

func _net_extra() -> Array:
	return [_slash_cd, _slash, _slashes]

func _apply_extra(s: Array) -> void:
	_slash_cd = s[0]
	_slash = s[1]
	_slashes = s[2]

func _process(delta: float) -> void:
	var d := _tick_walk(delta)
	if world.is_server:
		_slash_cd = maxf(0.0, _slash_cd - d)
		if _slash > 0.0:
			_slash -= d
			if _slash <= 0.0:
				_slash = 0.0
				_slash_cd = Tuning.DOLL_SLASH_CD
				_slashes += 1
				if in_cone(body().global_position, _slash_dir, Tuning.DOLL_SLASH_RANGE, 75.0):
					hit_body(Tuning.DOLL_DAMAGE)
	_animate(delta)
	update_common(_walk_status(), 1.0 - _slash / Tuning.DOLL_SLASH_WINDUP if _slash > 0.0 else 0.0)

func _animate(delta: float) -> void:
	if walking() and not _was_walking:
		Sfx.at("doll_giggle", global_position, 0.0, 0.12)
	_was_walking = walking()
	if _slashes != _seen_slashes:
		_seen_slashes = _slashes
		_swipe = 0.0
		Sfx.at("doll_slash", global_position, 0.0)
	var run := clampf(_speed / 4.0, 0.0, 1.0)
	if run > 0.3:
		_patter -= delta
		if _patter <= 0.0:
			_patter = 0.13
			Sfx.at("doll_step", global_position, -9.0, 0.15)
	_turn(_model, delta)
	_swipe = minf(_swipe + delta * 5.0, 1.0)
	var t := Time.get_ticks_msec() / 1000.0
	for i in 2:
		_legs[i].rotation.x = sin(_stride * 1.7 + PI * i) * 0.95 * run
	# Not a runner's gait: stiff, tilting, head lolling the wrong way.
	_model.rotation.z = sin(_stride * 1.7) * 0.13 * run
	_model.rotation.x = 0.16 * run
	_model.position = Vector3(0, absf(cos(_stride * 1.7)) * 0.05 * run, 0) + _tremble(0.003 if is_haunted() else 0.0)
	_other.rotation.x = -1.3 * run + sin(_stride * 1.7) * 0.4 * run
	var up := -2.7 if _slash > 0.0 else lerpf(-2.7, 0.35, _swipe) if _swipe < 1.0 else -0.9 * run - 0.15
	_arm.rotation.x = lerpf(_arm.rotation.x, up, 1.0 - exp(-30.0 * delta))
	# It turns its head to keep you in view. It does this even when it is empty.
	var look := 0.0
	if body() != null and dist_to_body() < 6.0:
		var to := body().smooth_position() - global_position
		look = clampf(wrapf(atan2(to.x, to.z) - _model.rotation.y, -PI, PI), -1.35, 1.35)
	_head.rotation.y = lerp_angle(_head.rotation.y, look, 1.0 - exp((-7.0 if is_haunted() else -0.6) * delta))
	_head.rotation.z = (sin(t * 0.7 + net_index) * 0.05 + 0.10) + (0.25 * sin(_stride * 0.85) * run)
