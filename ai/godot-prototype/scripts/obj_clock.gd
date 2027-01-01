class_name ObjClock
extends Possessable

## Clock -- area control, and the prototype's one deliberate technical risk.
##
## The aura slows EVERYTHING inside it: the body, other objects, projectiles,
## and other ghosts' attacks. Finding out how that interacts with projectile
## movement in week one is the reason this object is in the prototype at all.
##
## A long-case clock. Its dial glows when the field is up, and the field itself
## is drawn on the floor as a turning clock face, so the edge is never a guess.

const CLOCK_HEIGHT := 2.3
const DIAL_Y := 1.86

var _aura_time := 0.0
var _aura_cd := 0.0
var _tick_cd := 0.0

var _aura: MeshInstance3D
var _pendulum: Node3D
var _light: OmniLight3D
var _seen_active := false
var _seen_tick := 0.0
var _fade := 0.0
var _spin := randf() * 20.0
var _hand_big: Node3D
var _hand_small: Node3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Clock"
	radius = 24.0 * Tuning.S

func label_height() -> float:
	return CLOCK_HEIGHT + 0.5

func _build_visual() -> void:
	rotation.y = yaw
	var s := Sculpt.new()
	var wood := Manor.MAHOGANY
	s.box(Sculpt.WOOD, Vector3(0, 0.06, 0), Vector3(0.78, 0.12, 0.56), wood * 0.8, 0.02)
	s.box(Sculpt.WOOD, Vector3(0, 0.33, 0), Vector3(0.68, 0.46, 0.48), wood, 0.02)
	s.box(Sculpt.WOOD, Vector3(0, 0.33, 0.245), Vector3(0.44, 0.28, 0.03), wood * 1.25, 0.015)
	s.box(Sculpt.WOOD, Vector3(0, 0.59, 0), Vector3(0.74, 0.06, 0.52), wood * 1.2, 0.02)
	# The trunk is hollow, so the pendulum can be seen to swing.
	s.box(Sculpt.WOOD, Vector3(0, 1.05, -0.17), Vector3(0.52, 0.88, 0.05), wood * 0.35, 0.004)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * 0.24, 1.05, 0), Vector3(0.07, 0.88, 0.38), wood, 0.012)
		s.turned(Sculpt.WOOD, Vector3(k * 0.31, 1.56, 0.21), 0.58, 0.032, wood * 1.2)
	s.box(Sculpt.WOOD, Vector3(0, 1.52, 0), Vector3(0.76, 0.07, 0.52), wood * 1.2, 0.02)
	s.box(Sculpt.WOOD, Vector3(0, DIAL_Y, -0.02), Vector3(0.66, 0.62, 0.42), wood, 0.015)
	s.box(Sculpt.WOOD, Vector3(0, 2.18, 0), Vector3(0.78, 0.07, 0.54), wood * 1.2, 0.02)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * 0.17, 2.28, 0.18), Vector3(0.36, 0.10, 0.07), wood * 1.1, 0.03, Basis(Vector3.BACK, k * 0.42))
		s.ball(Sculpt.METAL, Vector3(k * 0.33, 2.27, 0.18), Vector3(0.035, 0.06, 0.035), Manor.BRASS, 10)
	s.lathe(Sculpt.METAL, Vector3(0, 2.32, 0.18), [Vector2(0.04, 0), Vector2(0.03, 0.04), Vector2(0.05, 0.08), Vector2(0.01, 0.15), Vector2(0, 0.19)], Manor.BRASS, 10)
	var up := Basis(Vector3.RIGHT, PI / 2)
	s.lathe(Sculpt.PAINT, Vector3(0, DIAL_Y, 0.19), [Vector2(0.25, 0), Vector2(0.25, 0.012), Vector2(0.25, 0.012), Vector2(0, 0.014)], Manor.CREAM, 32, up)
	s.lathe(Sculpt.METAL, Vector3(0, DIAL_Y, 0.19), [Vector2(0.245, 0), Vector2(0.25, 0.03), Vector2(0.275, 0.035), Vector2(0.29, 0)], Manor.BRASS, 32, up)
	for i in 12:
		var a := TAU * i / 12.0
		s.box(Sculpt.PAINT, Vector3(sin(a) * 0.205, DIAL_Y + cos(a) * 0.205, 0.206), Vector3(0.022 if i % 3 == 0 else 0.012, 0.05, 0.004), Color(0.05, 0.04, 0.05), 0.001, Basis(Vector3.BACK, -a))
	_skin.append(s.node(self))
	# Solid: a long-case clock standing in the Gallery is meant to narrow it.
	add_child(_static_cylinder(radius, CLOCK_HEIGHT))

	_hand_big = _make_hand(0.19, 0.018, 0.212)
	_hand_small = _make_hand(0.125, 0.026, 0.208)
	_pendulum = Node3D.new()
	_pendulum.position = Vector3(0, 1.46, 0.02)
	add_child(_pendulum)
	var p := Sculpt.new()
	p.rod(Sculpt.METAL, Vector3.ZERO, Vector3(0, -0.62, 0), 0.010, Manor.BRASS)
	p.lathe(Sculpt.METAL, Vector3(0, -0.66, 0), [Vector2(0, -0.02), Vector2(0.10, -0.012), Vector2(0.115, 0), Vector2(0.10, 0.012), Vector2(0, 0.02)], Manor.BRASS, 20, up)
	_skin.append(p.node(_pendulum))
	_add_eyes(self, Vector3(0, DIAL_Y + 0.05, 0.215), 0.095, 0.062)

	_aura = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2.ONE * Tuning.CLOCK_AURA_RADIUS * 2.0
	_aura.mesh = pm
	_aura.material_override = Manor.shader_mat("aura")
	_aura.position.y = 0.05
	_aura.visible = false
	_aura.set_meta("no_glow", true)
	add_child(_aura)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.45, 0.6, 1.0)
	_light.omni_range = 6.0
	_light.position = Vector3(0, 1.7, 0.7)
	_light.light_energy = 0.0
	add_child(_light)
	Sfx.loop_on("tick", self, -8.0)

func _make_hand(length: float, wide: float, z: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position = Vector3(0, DIAL_Y, z)
	var s := Sculpt.new()
	s.box(Sculpt.PAINT, Vector3(0, length / 2 - 0.02, 0), Vector3(wide, length, 0.005), Color(0.05, 0.03, 0.04), 0.001)
	s.node(pivot, Vector3.ZERO, false)
	add_child(pivot)
	return pivot

func verbs() -> Array:
	return ["Slow time", "Toll"]

func about() -> Array:
	return ["Everyone near you slows down", "Hurts the body if it is in the slow field"]

func second_waits() -> String:
	return "Slow time first" if not aura_active() else ("Ready in %.1f" % _tick_cd if _tick_cd > 0.0 else "")

func is_ready() -> bool:
	return _aura_cd <= 0.0 and _aura_time <= 0.0

func nav_footprint() -> Rect2:
	return _foot(position, Vector2(radius, radius) * 2.0)

func aura_active() -> bool:
	return _aura_time > 0.0

func aura_radius() -> float:
	return Tuning.CLOCK_AURA_RADIUS

func primary(_aim: Vector3) -> void:
	if _aura_cd > 0.0 or _aura_time > 0.0:
		return
	_aura_time = Tuning.CLOCK_AURA_TIME
	_aura_cd = Tuning.CLOCK_AURA_CD

func secondary(_aim: Vector3) -> void:
	if _tick_cd > 0.0 or not aura_active():
		return
	if body() == null:
		return
	if dist_to_body() <= Tuning.CLOCK_AURA_RADIUS:
		hit_body(Tuning.CLOCK_TICK_DAMAGE)
		_tick_cd = Tuning.CLOCK_TICK_CD

func net_state() -> Array:
	return [_aura_time, _aura_cd, _tick_cd]

func apply_net(s: Array) -> void:
	_aura_time = s[0]
	_aura_cd = s[1]
	_tick_cd = s[2]

func _process(delta: float) -> void:
	# The clock itself is deliberately NOT slowed by its own aura -- otherwise
	# it can never turn the field off again.
	if world.is_server:
		if _aura_time > 0.0:
			_aura_time = maxf(0.0, _aura_time - delta)
		if _aura_cd > 0.0:
			_aura_cd = maxf(0.0, _aura_cd - delta)
		if _tick_cd > 0.0:
			_tick_cd = maxf(0.0, _tick_cd - delta)

	var active := aura_active()
	if active and not _seen_active:
		Sfx.at("chime", global_position, 4.0, 0.0)
		Fx.ring(world, global_position, Color(0.5, 0.65, 1.0), Tuning.CLOCK_AURA_RADIUS, 0.6)
	_seen_active = active
	if _tick_cd > _seen_tick:
		Sfx.at("toll", global_position, 2.0, 0.0)
	_seen_tick = _tick_cd
	_fade = move_toward(_fade, 1.0 if active else 0.0, delta * 4.0)
	_aura.visible = _fade > 0.0
	_aura.set_instance_shader_parameter("strength", _fade)
	_light.light_energy = _fade * 2.2

	# Hands and pendulum race while the field is up. Time has to go somewhere.
	_spin += delta * (9.0 if active else 1.0)
	_hand_big.rotation.z = -_spin * 0.5
	_hand_small.rotation.z = -_spin * 0.5 / 12.0 - 1.1
	_pendulum.rotation.z = sin(_spin * PI) * 0.13

	var note := ""
	if occupant_known():
		if active:
			note = "slowing time  %.1f" % _aura_time
		elif _aura_cd > 0.0:
			note = "ready in %.1f" % _aura_cd
		else:
			note = "READY"
	update_common(note)
