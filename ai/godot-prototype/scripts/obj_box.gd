class_name ObjBox
extends Possessable

## Box -- lunges toward the cursor. Tests melee burst and telegraph reading.
##
## The wind-up is the whole point: the design's stated goal is "prediction
## rather than unavoidable damage", so the box visibly rears back before it
## commits. In 3D it also tips onto its back edge during the wind-up, which
## reads from directly above where a colour change alone is weak.

enum S { IDLE, WINDUP, LUNGE, RETURN }

const BOX_COLOR := Color(0.58, 0.44, 0.30)

var _state: S = S.IDLE
var _cd := 0.0
var _t := 0.0
var _dir := Vector3.RIGHT
var _home := Vector3.ZERO
var _hit_this_swing := false
var _swing := 0

var _mesh: MeshInstance3D
var _pivot: Node3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Box"
	radius = 26.0 * Tuning.S
	_home = World.flat(pos)

func label_height() -> float:
	return 1.3

func _build_visual() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	_mesh = Vis.box(Vector3(radius * 2.0, radius * 1.7, radius * 2.0), BOX_COLOR)
	_mesh.position.y = radius * 0.85
	_pivot.add_child(_mesh)

func can_release() -> bool:
	return _state == S.IDLE

func is_ready() -> bool:
	return _state == S.IDLE and _cd <= 0.0

func incoming_attack() -> Dictionary:
	if _state != S.WINDUP or body() == null:
		return {}
	var to := World.flat(body().global_position - _home)
	var along := to.dot(_dir)
	if along < 0.0 or along > Tuning.BOX_LUNGE_DIST + Tuning.BOX_HIT_RADIUS \
			or (to - _dir * along).length() > Tuning.BOX_HIT_RADIUS * 1.4:
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _dir,
		"eta": _t + Tuning.BOX_LUNGE_TIME * along / Tuning.BOX_LUNGE_DIST}

func primary(aim: Vector3) -> void:
	if _state != S.IDLE or _cd > 0.0:
		return
	_dir = World.flat(aim).normalized()
	_state = S.WINDUP
	_t = Tuning.BOX_WINDUP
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
	else:
		d = 0.0          # a client advances nothing; it is told where it is

	match _state:
		S.WINDUP:
			_t -= d
			# Pull back slightly, opposite the lunge -- a readable tell.
			var k: float = 1.0 - _t / Tuning.BOX_WINDUP
			position = _home - _dir * (6.0 * Tuning.S * k)
			_tip(-0.35 * k)
		S.LUNGE:
			_t -= d
			var p: float = 1.0 - maxf(_t, 0.0) / Tuning.BOX_LUNGE_TIME
			position = _home + _dir * (Tuning.BOX_LUNGE_DIST * p)
			_tip(0.3)
			_check_impact()
		S.RETURN:
			_t -= d
			var p2: float = clampf(_t / Tuning.BOX_RETURN_TIME, 0.0, 1.0)
			position = _home + _dir * (Tuning.BOX_LUNGE_DIST * p2)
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

	_paint()
	var extra := ""
	if occupant_known():
		extra = "cd %.1fs" % _cd if _cd > 0.0 else "ready"
	update_common(extra)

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
		hit_body(Tuning.BOX_DAMAGE)

func _paint() -> void:
	var col := BOX_COLOR
	if _state == S.WINDUP:
		# Flash toward white as the swing charges: the "Attacking" warning.
		var k: float = 1.0 - _t / Tuning.BOX_WINDUP
		col = col.lerp(Color(1, 0.95, 0.8), 0.35 + 0.4 * k)
	Vis.set_color(_mesh, col)
