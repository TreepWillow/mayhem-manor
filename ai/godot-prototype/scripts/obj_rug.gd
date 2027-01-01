class_name ObjRug
extends Possessable

## Rug -- a lunge along the one line it was laid for. Rolled up, it whips out
## and bowls the body over; laid out, it snaps back with whoever is on it.

const HALF := 0.72

var out := false
var _u := 0.0                  # how far unrolled, 0..1
var _windup := 0.0
var _moving := false
var _cd := 0.0
var _hit := false
var _swing := 0
var _strip: MeshInstance3D
var _roll: Node3D
var _hint: MeshInstance3D
var _seen_moving := false

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Rug"
	radius = 24.0 * Tuning.S

func label_height() -> float:
	return 0.9

func verbs() -> Array:
	return ["Roll up" if out else "Unroll", "--"]

func about() -> Array:
	return ["Knocks over anyone in its path", ""]

func anchor() -> Vector3:
	return global_position + _fwd() * Tuning.RUG_LENGTH * (0.25 + 0.25 * _u)

func _fwd() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func _build_visual() -> void:
	rotation.y = yaw
	var len := Tuning.RUG_LENGTH
	var col: Color = [Color(0.10, 0.16, 0.42), Color(0.12, 0.30, 0.18), Color(0.40, 0.18, 0.06)][absi(net_index) % 3]
	_strip = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(HALF * 2, len)
	pm.center_offset = Vector3(0, 0, len / 2)
	_strip.mesh = pm
	_strip.material_override = Manor.shader_mat("rug", {"size": pm.size, "field": col, "trim": Color(0.85, 0.65, 0.30)})
	_strip.position.y = 0.03
	add_child(_strip)
	_roll = Node3D.new()
	add_child(_roll)
	var s := Sculpt.new()
	var side := Basis(Vector3.BACK, PI / 2)
	s.cyl(Sculpt.CLOTH, Vector3(HALF, 0, 0), 0.23, 0.23, HALF * 2, col * 1.3, 18, side)
	for k in [-1.0, 1.0]:
		s.cyl(Sculpt.CLOTH, Vector3(k * (HALF - 0.09) + 0.03, 0, 0), 0.234, 0.234, 0.06, Color(0.85, 0.65, 0.30), 18, side)
		for ring in 3:          # the spiral, seen end on
			s.lathe(Sculpt.CLOTH, Vector3(k * (HALF + 0.004), 0, 0), [Vector2(0.05 + ring * 0.06, 0.0), Vector2(0.075 + ring * 0.06, 0.006), Vector2(0.09 + ring * 0.06, 0.0)], Color(0.85, 0.65, 0.30) * 0.8, 16, side)
	_skin.append(s.node(_roll))
	_add_eyes(_roll, Vector3(0, 0.06, 0.225), 0.13, 0.07)
	# Only its ghost sees where it would land.
	_hint = Vis.box(Vector3(HALF * 2, 0.01, len), Color(1, 1, 1, 0.10), true)
	_hint.position = Vector3(0, 0.02, len / 2)
	_hint.set_meta("no_glow", true)
	add_child(_hint)

func is_ready() -> bool:
	return _cd <= 0.0 and _windup <= 0.0 and not _moving

func can_release() -> bool:
	return _windup <= 0.0 and not _moving

func primary(_aim: Vector3) -> void:
	if not is_ready():
		return
	_windup = Tuning.RUG_WINDUP
	_hit = false
	_swing += 1

func _local(at: Vector3) -> Vector2:      # x across, y along
	if not World.level(at, global_position):
		return Vector2(INF, INF)
	var to := World.flat(at - global_position)
	return Vector2(to.dot(Vector3(cos(yaw), 0, -sin(yaw))), to.dot(_fwd()))

func incoming_attack() -> Dictionary:
	if _windup <= 0.0 and not _moving:
		return {}
	var q := _local(body().global_position)
	if absf(q.x) > HALF + 0.5 or q.y < -0.5 or q.y > Tuning.RUG_LENGTH + 0.6:
		return {}
	var gap := absf(q.y - _u * Tuning.RUG_LENGTH) / Tuning.RUG_LENGTH
	return {"key": "%d/%d" % [net_index, _swing], "dir": _fwd(), "eta": maxf(_windup, 0.0) + gap * Tuning.RUG_TIME}

func usefulness(at: Vector3) -> float:
	var q := _local(at)
	if absf(q.x) < HALF + 0.4 and q.y > -0.4 and q.y < Tuning.RUG_LENGTH + 0.5:
		return 0.95
	return clampf(0.6 - World.flat_dist(at, anchor()) / 9.0, 0.0, 0.5)

func bot_act(bot: BotInput) -> bool:
	var q := _local(body().global_position + bot._body_velocity() * (Tuning.RUG_WINDUP + 0.1) * float(bot.skill.lead))
	if absf(q.x) < HALF + 0.25 and q.y > 0.0 and q.y < Tuning.RUG_LENGTH + 0.3:
		if bot.may_fire(self):
			bot.press(PlayerInput.A_PRIMARY)
			bot._rest()
		return true
	return World.flat_dist(body().global_position, anchor()) < 6.0

func net_state() -> Array:
	return [out, _u, _windup, _moving, _cd]

func apply_net(s: Array) -> void:
	out = s[0]
	_u = s[1]
	_windup = s[2]
	_moving = s[3]
	_cd = s[4]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		if _windup > 0.0:
			_windup -= d
			if _windup <= 0.0:
				_moving = true
		if _moving:
			var goal := 0.0 if out else 1.0
			_u = move_toward(_u, goal, d / Tuning.RUG_TIME)
			var q := _local(body().global_position)
			if not _hit and absf(q.x) < HALF + 0.3 and absf(q.y - _u * Tuning.RUG_LENGTH) < 0.65:
				_hit = true
				hit_body(Tuning.RUG_DAMAGE)
			if _u == goal:
				_moving = false
				out = not out
				_cd = Tuning.RUG_CD
	if _moving and not _seen_moving:
		Sfx.at("rug_whip", global_position, 0.0)
		Fx.burst(world, anchor() + Vector3(0, 0.1, 0), Color(0.75, 0.7, 0.6, 0.35), 24, 2.4, 0.6, 0.8, 0.2, true)
	_seen_moving = _moving
	_strip.visible = _u > 0.01
	_strip.scale.z = maxf(_u, 0.01)
	var fat := lerpf(1.0, 0.32, _u)
	var ripple := 0.0
	if is_haunted() and _u >= 1.0:
		ripple = 0.02 + 0.02 * sin(Time.get_ticks_msec() / 160.0)
	_strip.position.y = 0.03 + ripple
	_roll.scale = Vector3(1, fat, fat)
	_roll.position = Vector3(0, 0.23 * fat, _u * Tuning.RUG_LENGTH) + _tremble(0.03 if _windup > 0.0 else 0.0)
	_roll.rotation.x = _u * Tuning.RUG_LENGTH / 0.2 if _moving else 0.0
	_hint.visible = occupant != null and occupant == world.viewer() and not _moving
	update_common(("ready in %.1f" % _cd if _cd > 0.0 else "READY") if occupant_known() else "",
		1.0 - _windup / Tuning.RUG_WINDUP if _windup > 0.0 else 0.0)
