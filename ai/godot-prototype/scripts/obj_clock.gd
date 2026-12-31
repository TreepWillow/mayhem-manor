class_name ObjClock
extends Possessable

## Clock -- area control, and the prototype's one deliberate technical risk.
##
## The aura slows EVERYTHING inside it: the body, other objects, projectiles,
## and other ghosts' attacks. Finding out how that interacts with projectile
## movement in week one is the reason this object is in the prototype at all.
##
## Standing cylinder, face up: from directly above it is the one object you
## read by its shape alone, which is handy since its aura is the field effect
## players most need to locate.

const CLOCK_HEIGHT := 1.2

var _aura_time := 0.0
var _aura_cd := 0.0
var _tick_cd := 0.0

var _aura_disc: MeshInstance3D
var _aura_edge: MeshInstance3D
var _hand_big: Node3D
var _hand_small: Node3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Clock"
	radius = 24.0 * Tuning.S

func label_height() -> float:
	return CLOCK_HEIGHT + 0.5

func _build_visual() -> void:
	var case := Vis.cylinder(radius, CLOCK_HEIGHT, Color(0.75, 0.70, 0.55))
	case.position.y = CLOCK_HEIGHT / 2.0
	add_child(case)
	# Solid: a long-case clock standing in the Gallery is meant to narrow it.
	add_child(_static_cylinder(radius, CLOCK_HEIGHT))

	_hand_big = _make_hand(radius * 0.72)
	_hand_small = _make_hand(radius * 0.5)
	add_child(_hand_big)
	add_child(_hand_small)

	# The aura, flat on the floor. Lit shading would make a 4 m disc look like
	# a solid object, so both pieces are unshaded and shadowless.
	_aura_disc = Vis.disc(Tuning.CLOCK_AURA_RADIUS, Color(0.55, 0.65, 1.0, 0.12))
	_aura_disc.position.y = 0.015
	_aura_disc.visible = false
	add_child(_aura_disc)

	_aura_edge = Vis.ring(Tuning.CLOCK_AURA_RADIUS - 0.12, Tuning.CLOCK_AURA_RADIUS,
		Color(0.7, 0.8, 1.0, 0.45))
	_aura_edge.position.y = 0.05
	_aura_edge.visible = false
	add_child(_aura_edge)

## A hand pinned at the clock's centre, so rotating the pivot sweeps it.
func _make_hand(length: float) -> Node3D:
	var pivot := Node3D.new()
	pivot.position.y = CLOCK_HEIGHT + 0.03
	var hand := Vis.box(Vector3(0.045, 0.03, length), Color(0.2, 0.15, 0.1))
	hand.position.z = length / 2.0
	pivot.add_child(hand)
	return pivot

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
	return [_aura_time, _aura_cd]

func apply_net(s: Array) -> void:
	_aura_time = s[0]
	_aura_cd = s[1]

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
	if _aura_disc != null:
		_aura_disc.visible = active
		_aura_edge.visible = active
		if active:
			var a: float = 0.10 + 0.05 * sin(Time.get_ticks_msec() / 220.0)
			Vis.set_color(_aura_disc, Color(0.55, 0.65, 1.0, a))

	# Hands sweep faster while the field is up.
	var t := Time.get_ticks_msec() / 1000.0
	var spin := 3.0 if active else 1.0
	if _hand_big != null:
		_hand_big.rotation.y = -t * spin
		_hand_small.rotation.y = -t * spin * 0.35

	var extra := ""
	if occupant_known():
		if active:
			extra = "aura %.1fs" % _aura_time
		elif _aura_cd > 0.0:
			extra = "cd %.1fs" % _aura_cd
		else:
			extra = "ready"
	update_common(extra)
