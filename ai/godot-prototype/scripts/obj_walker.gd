class_name ObjWalker
extends Possessable

## Furniture that gets up and walks: the Doll, the Candle, the Painting.
##
## While the walk lasts the occupant's movement keys drive the object, which has
## feet and so is stopped by walls -- unlike the ghost inside it. It stays where
## the walk leaves it, so every walk also moves the trap.

var walk_for := 3.0
var walk_cd := 5.0
var pace := 6.0
var girth := 0.3

var _walk := 0.0
var _cd := 0.0
var _face := 0.0
var _swing := 0
var _net_at := Vector3.INF
var _model: Node3D
var _stride := 0.0
var _speed := 0.0
var _was_walking := false

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	_face = yaw

func walking() -> bool:
	return _walk > 0.0

func _busy() -> bool:
	return walking()

func is_ready() -> bool:
	return _cd <= 0.0 and _walk <= 0.0

func primary(_aim: Vector3) -> void:
	if is_ready():
		_walk = walk_for

## Host only: one frame of the occupant's movement keys.
func steer(move: Vector3, delta: float) -> void:
	if _walk <= 0.0 or not _may_move():
		return
	var dir := World.flat(move).limit_length(1.0)
	if dir.length_squared() < 0.01:
		return
	position = world.push_out(position + dir * pace * Tuning.MOVE_SPEED * delta, girth)
	_face = atan2(dir.x, dir.z)

func _may_move() -> bool:
	return true

func _walk_ended() -> void:
	_cd = walk_cd

## The bots' half of walking: straight at where the body is about to be.
func _chase(bot: BotInput, lead := 0.35) -> void:
	if not World.level(body().global_position, global_position):
		bot._move = Vector3.ZERO
		return
	var to := World.flat(body().global_position + bot._body_velocity() * lead - global_position)
	bot._move = to.normalized() if to.length() > 0.5 else Vector3.ZERO

func net_state() -> Array:
	return [position.x, position.z, _walk, _cd, _face] + _net_extra()

func blend_net(a: Array, b: Array, f: float) -> void:
	_net_at = NetView.between(a[0], a[1], b[0], b[1], f, position.y, position.y)

func apply_net(s: Array) -> void:
	_net_at = Vector3(s[0], position.y, s[1])
	_walk = s[2]
	_cd = s[3]
	_face = s[4]
	_apply_extra(s.slice(5))

func _net_extra() -> Array:
	return []

func _apply_extra(_s: Array) -> void:
	pass

## Timers, client smoothing and the walk cycle. Subclasses call this first.
func _tick_walk(delta: float) -> float:
	var d := delta * world.time_scale_at(global_position)
	var was := position
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		if _walk > 0.0:
			_walk -= d
			if _walk <= 0.0 or not crewed():
				_walk = 0.0
				_walk_ended()
	elif _net_at != Vector3.INF:
		position = _net_at
	var step := World.flat(position - _shown_at).length() if _shown_at != Vector3.INF else 0.0
	_shown_at = position
	if delta > 0.0:
		_speed = lerpf(_speed, step / delta, 1.0 - exp(-14.0 * delta))
	_stride += step * 5.5
	return d

var _shown_at := Vector3.INF

func _turn(node: Node3D, delta: float, rate := 14.0) -> void:
	var want := _face
	if not walking() and occupant != null and occupant == world.viewer():
		var aim := occupant.input.aim_dir(global_position, world.camera)
		want = atan2(aim.x, aim.z)
	node.rotation.y = lerp_angle(node.rotation.y, want, 1.0 - exp(-rate * delta))

func _walk_status() -> String:
	if not occupant_known():
		return ""
	if walking():
		return "walking  %.1f" % _walk
	return "ready in %.1f" % _cd if _cd > 0.0 else "READY"
