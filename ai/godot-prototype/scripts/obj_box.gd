class_name ObjBox
extends Possessable

## Box -- lunges toward the cursor. Tests melee burst and telegraph reading.
##
## The wind-up is the whole point: the design's stated goal is "prediction
## rather than unavoidable damage", so the box shakes visibly before it commits.

enum S { IDLE, WINDUP, LUNGE, RETURN }

var _state: S = S.IDLE
var _cd := 0.0
var _t := 0.0
var _dir := Vector2.RIGHT
var _home := Vector2.ZERO
var _hit_this_swing := false

func setup(p_world: World, pos: Vector2) -> void:
	super.setup(p_world, pos)
	display_name = "Box"
	radius = 26.0
	_home = pos

func can_release() -> bool:
	return _state == S.IDLE

func primary(aim: Vector2) -> void:
	if _state != S.IDLE or _cd > 0.0:
		return
	_dir = aim.normalized()
	_state = S.WINDUP
	_t = Tuning.BOX_WINDUP
	_hit_this_swing = false

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if _cd > 0.0:
		_cd = maxf(0.0, _cd - d)

	match _state:
		S.WINDUP:
			_t -= d
			# Pull back slightly, opposite the lunge -- a readable tell.
			position = _home - _dir * (6.0 * (1.0 - _t / Tuning.BOX_WINDUP))
			if _t <= 0.0:
				_state = S.LUNGE
				_t = Tuning.BOX_LUNGE_TIME
		S.LUNGE:
			_t -= d
			var p: float = 1.0 - maxf(_t, 0.0) / Tuning.BOX_LUNGE_TIME
			position = _home + _dir * (Tuning.BOX_LUNGE_DIST * p)
			_check_impact()
			if _t <= 0.0:
				_state = S.RETURN
				_t = Tuning.BOX_RETURN_TIME
		S.RETURN:
			_t -= d
			var p2: float = clampf(_t / Tuning.BOX_RETURN_TIME, 0.0, 1.0)
			position = _home + _dir * (Tuning.BOX_LUNGE_DIST * p2)
			if _t <= 0.0:
				position = _home
				_state = S.IDLE
				_cd = Tuning.BOX_CD
	queue_redraw()

func _check_impact() -> void:
	if _hit_this_swing:
		return
	var b := body()
	if b == null:
		return
	if global_position.distance_to(b.global_position) <= Tuning.BOX_HIT_RADIUS:
		_hit_this_swing = true
		hit_body(Tuning.BOX_DAMAGE)

func _draw() -> void:
	var col := Color(0.58, 0.44, 0.30)
	if _state == S.WINDUP:
		# Flash toward white as the swing charges: the "Attacking" warning.
		var k: float = 1.0 - _t / Tuning.BOX_WINDUP
		col = col.lerp(Color(1, 0.95, 0.8), 0.35 + 0.4 * k)
	var r := radius
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), col)
	draw_rect(Rect2(-r, -r, r * 2.0, r * 2.0), Color(0.2, 0.15, 0.1), false, 2.0)
	draw_occupied_halo()
	draw_label()
	if _cd > 0.0 and occupant != null:
		draw_arc(Vector2.ZERO, r + 4.0, -PI / 2.0,
			-PI / 2.0 + TAU * (1.0 - _cd / Tuning.BOX_CD), 20, Color(1, 1, 1, 0.3), 2.0)
