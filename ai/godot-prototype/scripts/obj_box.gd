class_name ObjBox
extends Possessable

## Box -- a steamer trunk that lunges toward the reticle, lid first.
##
## The wind-up is the whole point: the design's stated goal is "prediction
## rather than unavoidable damage", so the box visibly rears back before it
## commits. In 3D it also tips onto its back edge during the wind-up, which
## reads from directly above where a colour change alone is weak.

enum S { IDLE, WINDUP, LUNGE, RETURN }

const LEATHER := [Color(0.42, 0.22, 0.12), Color(0.22, 0.27, 0.20), Color(0.34, 0.12, 0.12), Color(0.24, 0.20, 0.30)]

## What a Chair changes about it.
var reach := Tuning.BOX_LUNGE_DIST
var windup := Tuning.BOX_WINDUP
var bite := Tuning.BOX_DAMAGE

var _state: S = S.IDLE
var _cd := 0.0
var _t := 0.0
var _dir := Vector3.RIGHT
var _home := Vector3.ZERO
var _hit_this_swing := false
var _swing := 0

var _model: Node3D
var _lid: Node3D
var _pivot: Node3D
var _seen_state: S = S.IDLE
var _gape := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Trunk"
	radius = 26.0 * Tuning.S
	_home = pos

func label_height() -> float:
	return 1.3

func anchor() -> Vector3:
	return _home

func _build_visual() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	_model = Node3D.new()
	_model.rotation.y = yaw
	_pivot.add_child(_model)
	var hide: Color = LEATHER[absi(net_index) % LEATHER.size()]
	var w := 1.24
	var d := 0.86
	var h := 0.60
	var b := Sculpt.new()
	b.box(Sculpt.CLOTH, Vector3(0, h / 2 + 0.03, 0), Vector3(w, h, d), hide, 0.03)
	b.box(Sculpt.PAINT, Vector3(0, h + 0.032, 0), Vector3(w - 0.12, 0.01, d - 0.12), Color(0.10, 0.01, 0.02), 0.002)
	for y in [0.07, h - 0.01]:
		for k in [-1.0, 1.0]:
			b.box(Sculpt.WOOD, Vector3(0, y, k * d / 2), Vector3(w + 0.05, 0.08, 0.05), Manor.WALNUT * 1.2, 0.012)
			b.box(Sculpt.WOOD, Vector3(k * w / 2, y, 0), Vector3(0.05, 0.08, d + 0.04), Manor.WALNUT * 1.2, 0.012)
	for k in [-1.0, 1.0]:
		b.box(Sculpt.WOOD, Vector3(k * 0.36, h / 2 + 0.03, d / 2 + 0.012), Vector3(0.10, h, 0.035), Manor.WALNUT * 1.2, 0.01)
		for j in [-1.0, 1.0]:
			for y in [0.07, h - 0.01]:
				b.box(Sculpt.METAL, Vector3(k * w / 2, y, j * d / 2), Vector3(0.13, 0.13, 0.13), Manor.BRASS, 0.025)
		b.rod(Sculpt.CLOTH, Vector3(k * (w / 2 + 0.04), 0.38, -0.13), Vector3(k * (w / 2 + 0.04), 0.38, 0.13), 0.022, Color(0.16, 0.08, 0.05))
	b.box(Sculpt.METAL, Vector3(0, h - 0.08, d / 2 + 0.03), Vector3(0.16, 0.15, 0.04), Manor.BRASS, 0.015)
	for i in 9:           # lower teeth, only seen once the lid is up
		b.lathe(Sculpt.PAINT, Vector3(-0.48 + i * 0.12, h + 0.03, d / 2 - 0.07), [Vector2(0.042, 0), Vector2(0.03, 0.06), Vector2(0, 0.13)], Manor.CREAM, 7)
	b.ball(Sculpt.CLOTH, Vector3(0.05, h + 0.05, 0.14), Vector3(0.24, 0.05, 0.36), Color(0.72, 0.10, 0.16), 14)
	_skin.append(b.node(_model))

	_lid = Node3D.new()
	_lid.position = Vector3(0, h + 0.04, -d / 2)
	_model.add_child(_lid)
	var l := Sculpt.new()
	# A barrel top: half a flattened cylinder, on its side.
	var arc: Array = []
	for i in 9:
		var a := PI * i / 8.0
		arc.append(Vector3(0, sin(a) * 0.27, d / 2 - cos(a) * d / 2))
	for i in 8:
		var mid: Vector3 = (arc[i] + arc[i + 1]) / 2.0
		var seg: Vector3 = arc[i + 1] - arc[i]
		var r := Basis(Vector3.RIGHT, -atan2(seg.y, seg.z))
		l.box(Sculpt.CLOTH, mid, Vector3(w, 0.05, seg.length() + 0.03), hide * 1.12, 0.012, r)
		for k in [-1.0, 0.0, 1.0]:
			l.box(Sculpt.WOOD, mid + r.y * 0.02 + Vector3(k * (w / 2 - 0.03), 0, 0),
				Vector3(0.09, 0.05, seg.length() + 0.03), Manor.WALNUT * 1.2, 0.01, r)
	for k in [-1.0, 1.0]:
		l.lathe(Sculpt.CLOTH, Vector3(k * (w / 2 - 0.02), 0, d / 2), [Vector2(0, 0.012), Vector2(d / 2, 0.012), Vector2(d / 2, -0.012), Vector2(0, -0.012)], hide, 24, Basis(Vector3.BACK, PI / 2), Vector3(0.62, 1, 1))
	for i in 8:
		l.lathe(Sculpt.PAINT, Vector3(-0.42 + i * 0.12, 0.0, d - 0.07), [Vector2(0, -0.13), Vector2(0.03, -0.06), Vector2(0.042, 0.02)], Manor.CREAM, 7)
	_skin.append(l.node(_lid))
	_add_eyes(_lid, Vector3(0, 0.205, d - 0.10), 0.20, 0.10)

func verbs() -> Array:
	return ["Lunge", "--"]

func about() -> Array:
	return ["Leaps at where you point", ""]

func can_release() -> bool:
	return _state == S.IDLE

func is_ready() -> bool:
	return _state == S.IDLE and _cd <= 0.0

func incoming_attack() -> Dictionary:
	if _state != S.WINDUP or body() == null:
		return {}
	var to := World.flat(body().global_position - _home)
	var along := to.dot(_dir)
	if not World.level(body().global_position, _home) or along < 0.0 or along > reach + Tuning.BOX_HIT_RADIUS \
			or (to - _dir * along).length() > Tuning.BOX_HIT_RADIUS * 1.4:
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _dir,
		"eta": _t + Tuning.BOX_LUNGE_TIME * along / reach}

func primary(aim: Vector3) -> void:
	if _state != S.IDLE or _cd > 0.0:
		return
	_dir = World.flat(aim).normalized()
	_state = S.WINDUP
	_t = windup
	_swing += 1
	_hit_this_swing = false

func net_state() -> Array:
	return [int(_state), _t, atan2(_dir.x, _dir.z), _cd]

func apply_net(s: Array) -> void:
	_state = s[0] as S
	_t = s[1]
	_dir = Vector3(sin(s[2]), 0.0, cos(s[2]))
	_cd = s[3]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		if _cd > 0.0:
			_cd = maxf(0.0, _cd - d)
	# A client runs the same clock between snapshots, purely so a 0.16 s lunge is
	# not drawn in three steps. hit_body() ignores it, and the next one corrects it.

	match _state:
		S.WINDUP:
			_t -= d
			# Pull back slightly, opposite the lunge -- a readable tell.
			var k: float = 1.0 - _t / windup
			position = _home - _dir * (6.0 * Tuning.S * k)
			_tip(-0.35 * k)
		S.LUNGE:
			_t -= d
			var p: float = 1.0 - maxf(_t, 0.0) / Tuning.BOX_LUNGE_TIME
			position = _home + _dir * (reach * p)
			_tip(0.3)
			_check_impact()
		S.RETURN:
			_t -= d
			var p2: float = clampf(_t / Tuning.BOX_RETURN_TIME, 0.0, 1.0)
			position = _home + _dir * (reach * p2)
			_tip(0.3 * p2)
		S.IDLE:
			_tip(0.0)

	# State advance is kept out of the match above so a single frame cannot
	# both finish a phase and run the next one's movement on a stale timer.
	if _t <= 0.0:
		match _state:
			S.WINDUP:
				_state = S.LUNGE
				_t = Tuning.BOX_LUNGE_TIME
			S.LUNGE:
				_state = S.RETURN
				_t = Tuning.BOX_RETURN_TIME
			S.RETURN:
				position = _home
				_state = S.IDLE
				_cd = Tuning.BOX_CD

	_animate(delta)
	var note := ""
	if occupant_known():
		note = "ready in %.1f" % _cd if _cd > 0.0 else "READY"
	update_common(note, 1.0 - _t / windup if _state == S.WINDUP else 0.0)

## Rotate about the axis across the lunge, so the box leans back then forward.
##
## The pivot is on the floor, so leaning would bury the low corner. Lifting the
## pivot by exactly the depth the corner would have sunk keeps it on the boards.
func _tip(amount: float) -> void:
	if _pivot == null:
		return
	var axis := Vector3(-_dir.z, 0.0, _dir.x)
	if axis.length_squared() < 0.0001 or is_zero_approx(amount):
		_pivot.transform = Transform3D()
		return
	_pivot.transform.basis = Basis(axis.normalized(), amount)
	_pivot.position.y = absf(sin(amount)) * radius

func _check_impact() -> void:
	if _hit_this_swing:
		return
	if body() == null:
		return
	if dist_to_body() <= Tuning.BOX_HIT_RADIUS:
		_hit_this_swing = true
		hit_body(bite)

## The lid is the telegraph: it lifts through the wind-up, showing teeth, and
## bites shut at the end of the lunge.
func _animate(delta: float) -> void:
	if _state != _seen_state:
		match _state:
			S.WINDUP:
				Sfx.at("trunk_open", global_position, -5.0)
			S.LUNGE:
				Sfx.at("trunk_lunge", global_position, -5.0)
				Fx.burst(world, _home + Vector3(0, 0.15, 0), Color(0.7, 0.62, 0.5, 0.35), 14, 2.2, 0.6, 0.7, 0.3, true)
			S.RETURN:
				Sfx.at("trunk_bite", global_position, -1.0)
				world.shake(0.18, global_position)
				Fx.burst(world, global_position + Vector3(0, 0.15, 0), Color(0.7, 0.62, 0.5, 0.35), 10, 2.0, 0.5, 0.6, 0.3, true)
		_seen_state = _state
	var gape := 0.0
	match _state:
		S.WINDUP: gape = 0.95 * (1.0 - _t / windup)
		S.LUNGE: gape = 1.05
		S.IDLE:
			if is_haunted():
				gape = 0.07 + 0.05 * absf(sin(Time.get_ticks_msec() / 260.0 + net_index))
	_gape = move_toward(_gape, gape, delta * (16.0 if _state != S.IDLE else 1.5))
	_lid.rotation.x = -_gape

	_turn_to_aim(delta)
	_model.position = _tremble(0.02 if _state == S.WINDUP else (0.004 if is_haunted() else 0.0))

func _turn_to_aim(delta: float) -> void:
	var face := yaw
	if _state != S.IDLE:
		face = atan2(_dir.x, _dir.z)
	elif occupant != null and occupant == world.viewer():
		# Swivel to look where you are aiming: the cheapest possible sight.
		var aim := occupant.input.aim_dir(_home, world.camera)
		face = atan2(aim.x, aim.z)
	_model.rotation.y = lerp_angle(_model.rotation.y, face, 1.0 - exp(-(30.0 if _state != S.IDLE else 9.0) * delta))
