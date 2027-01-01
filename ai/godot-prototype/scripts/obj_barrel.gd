class_name ObjBarrel
extends Possessable

## Barrel -- the long-range lunge. It rolls until something stops it, so it
## threatens a whole corridor rather than one tile, and it stays where it ends
## up: every shot leaves the ghost somewhere new.

enum S { IDLE, WINDUP, ROLL }

const HEIGHT := 1.02
const GIRTH := 0.40

var _state: S = S.IDLE
var _t := 0.0
var _cd := 0.0
var _dir := Vector3.RIGHT
var _swing := 0
var _seen: S = S.IDLE
var _net_at := Vector3.INF
var _pivot: Node3D
var _spin := 0.0
var _lie := 0.0
var _rumble := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Barrel"
	radius = 18.0 * Tuning.S

func label_height() -> float:
	return 1.35

func verbs() -> Array:
	return ["Roll", "--"]

func about() -> Array:
	return ["Flattens whoever is in the way", ""]

func _build_visual() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)
	var body := Node3D.new()
	body.position.y = -HEIGHT / 2.0
	_pivot.add_child(body)
	var s := Sculpt.new()
	s.lathe(Sculpt.WOOD, Vector3.ZERO, [Vector2(0, 0.04), Vector2(0.29, 0.04), Vector2(0.31, 0), Vector2(0.37, 0.25), Vector2(GIRTH, 0.51),
		Vector2(0.37, 0.77), Vector2(0.31, HEIGHT), Vector2(0.29, HEIGHT - 0.04), Vector2(0, HEIGHT - 0.04)], Manor.OAK * 0.9, 18)
	for y in [0.12, 0.32, 0.70, 0.90]:
		var r: float = GIRTH - 0.33 * pow(absf(y - 0.51), 2.0) + 0.008
		s.lathe(Sculpt.METAL, Vector3(0, y - 0.03, 0), [Vector2(r - 0.02, 0), Vector2(r, 0.005), Vector2(r, 0.055), Vector2(r - 0.02, 0.06)], Manor.IRON, 18)
	s.cyl(Sculpt.WOOD, Vector3(0, 0.51, GIRTH - 0.01), 0.045, 0.035, 0.05, Manor.WALNUT, 10, Basis(Vector3.RIGHT, PI / 2))
	_skin.append(s.node(body))
	_add_eyes(body, Vector3(0, 0.66, GIRTH - 0.02), 0.12, 0.075)

func is_ready() -> bool:
	return _state == S.IDLE and _cd <= 0.0

func can_release() -> bool:
	return _state == S.IDLE

func primary(aim: Vector3) -> void:
	if not is_ready():
		return
	_dir = World.flat(aim).normalized()
	_state = S.WINDUP
	_t = Tuning.BARREL_WINDUP
	_swing += 1

func incoming_attack() -> Dictionary:
	if _state == S.IDLE:
		return {}
	var to := World.flat(body().global_position - global_position)
	var along := to.dot(_dir)
	if not World.level(body().global_position, global_position) or along < 0.0 or along > 9.0 or (to - _dir * along).length() > Tuning.BARREL_HIT_RADIUS * 1.3:
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _dir,
		"eta": (_t if _state == S.WINDUP else 0.0) + along / Tuning.BARREL_SPEED}

func usefulness(at: Vector3) -> float:
	var d := World.flat_dist(global_position, at)
	return clampf(1.2 - d / 14.0, 0.0, 0.95) * (1.0 if world.open_between(global_position, at) else 0.2)

func bot_act(bot: BotInput) -> bool:
	var d := dist_to_body()
	if d > 11.0 or not world.open_between(global_position, body().global_position):
		return false
	if bot.may_fire(self):
		bot._shoot(self, Tuning.BARREL_WINDUP + d / Tuning.BARREL_SPEED)
	return true

func net_state() -> Array:
	return [position.x, position.z, int(_state), _t, atan2(_dir.x, _dir.z), _cd]

func blend_net(a: Array, b: Array, f: float) -> void:
	_net_at = NetView.between(a[0], a[1], b[0], b[1], f, position.y, position.y)

func apply_net(s: Array) -> void:
	_net_at = Vector3(s[0], position.y, s[1])
	_state = s[2] as S
	_t = s[3]
	_dir = Vector3(sin(s[4]), 0, cos(s[4]))
	_cd = s[5]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	var was := position
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		_t -= d
		if _state == S.WINDUP and _t <= 0.0:
			_state = S.ROLL
			_t = 4.0
		elif _state == S.ROLL:
			_roll(Tuning.BARREL_SPEED * d)
	elif _net_at != Vector3.INF:
		position = _net_at
	_animate(delta, World.flat(position - was))
	update_common(("ready in %.1f" % _cd if _cd > 0.0 else "READY") if occupant_known() else "",
		1.0 - _t / Tuning.BARREL_WINDUP if _state == S.WINDUP else 0.0)

## In short steps, so a slow frame cannot carry it through a wall or a person.
func _roll(dist: float) -> void:
	while dist > 0.0 and _state == S.ROLL:
		var step := minf(dist, 0.15)
		dist -= step
		var want := position + _dir * step
		position = world.push_out(want, GIRTH)
		if dist_to_body() <= Tuning.BARREL_HIT_RADIUS:
			hit_body(Tuning.BARREL_DAMAGE)
			_stop()
		elif position.distance_to(want) > 0.01 or _t <= 0.0:
			_stop()

func _stop() -> void:
	_state = S.IDLE
	_cd = Tuning.BARREL_CD

func _animate(delta: float, moved: Vector3) -> void:
	if _state != _seen:
		if _state == S.WINDUP:
			Sfx.at("creak", global_position, -2.0)
		elif _state == S.IDLE:
			Sfx.at("wood_hit", global_position, 0.0)
			world.shake(0.3, global_position)
			Fx.burst(world, global_position + Vector3(0, 0.3, 0), Color(0.7, 0.62, 0.5, 0.4), 16, 3.0, 0.4, 0.6, 0.2, true)
		_seen = _state
	if _state == S.ROLL:
		_rumble -= delta
		if _rumble <= 0.0:
			_rumble = 0.22
			Sfx.at("barrel_roll", global_position, -3.0)
	# On its side to roll, and back up on its end once it has stopped.
	_lie = move_toward(_lie, 0.0 if _state == S.IDLE else 1.0, delta * (4.0 if _state == S.WINDUP else 2.2))
	_spin += moved.length() / GIRTH
	var axis := Vector3.UP.cross(_dir).normalized()
	var over := Quaternion.IDENTITY.slerp(Quaternion(Vector3.UP, axis), _lie)
	var face := Quaternion(Vector3.UP, yaw)
	_pivot.quaternion = Quaternion(axis, _spin * (1.0 if _lie > 0.5 else 0.0)) * over * face
	_pivot.position = Vector3(0, lerpf(HEIGHT / 2.0, GIRTH, _lie), 0) + _tremble(0.03 if _state == S.WINDUP else (0.004 if is_haunted() else 0.0))
