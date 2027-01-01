class_name ObjPiano
extends Possessable

## Piano -- a chord wound up and let go as a ring that runs out across the
## floor. No aim and no hiding behind the sofa; only walls, distance, or a roll
## timed for the moment the ring arrives.

var _charge := 0.0
var _cd := 0.0
var _wave := -1.0              # radius of the ring, or -1
var _hit := false
var _swing := 0
var _seen_charge := false
var _seen_wave := false
var _model: Node3D
var _lid: Node3D
var _warn: MeshInstance3D
var _keys: Array[Node3D] = []

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Piano"
	radius = 32.0 * Tuning.S

func label_height() -> float:
	return 2.0

func verbs() -> Array:
	return ["Strike a chord", "--"]

func about() -> Array:
	return ["After a moment, a shockwave all round", ""]

func _build_visual() -> void:
	_model = Node3D.new()
	_model.rotation.y = yaw
	add_child(_model)
	var s := Sculpt.new()
	var black := Color(0.19, 0.075, 0.06)       # really a very dark red
	# The case: a broad keyboard end tapering to a tail.
	s.box(Sculpt.WOOD, Vector3(0, 0.80, 0.42), Vector3(1.60, 0.28, 0.56), black, 0.03)
	s.box(Sculpt.WOOD, Vector3(-0.14, 0.80, -0.10), Vector3(1.30, 0.28, 0.66), black, 0.05)
	s.box(Sculpt.WOOD, Vector3(-0.32, 0.80, -0.50), Vector3(0.90, 0.28, 0.40), black, 0.09)
	s.box(Sculpt.METAL, Vector3(-0.14, 0.935, -0.05), Vector3(1.14, 0.02, 0.9), Manor.BRASS * 0.8, 0.005)
	for i in 12:
		s.rod(Sculpt.METAL, Vector3(-0.62 + i * 0.085, 0.955, 0.34), Vector3(-0.60 + i * 0.05, 0.955, -0.55 + i * 0.05), 0.004, Color(0.8, 0.8, 0.85), 4)
	s.box(Sculpt.WOOD, Vector3(0, 0.76, 0.76), Vector3(1.60, 0.08, 0.22), black * 1.4, 0.02)
	for p in [Vector3(-0.66, 0, 0.52), Vector3(0.66, 0, 0.52), Vector3(-0.32, 0, -0.52)]:
		s.turned(Sculpt.WOOD, p, 0.68, 0.075, black * 1.6)
		s.ball(Sculpt.METAL, p + Vector3(0, 0.03, 0), Vector3.ONE * 0.04, Manor.BRASS, 8)
	s.box(Sculpt.WOOD, Vector3(0, 1.06, 0.40), Vector3(0.72, 0.26, 0.02), black * 1.5, 0.01, Basis(Vector3.RIGHT, -0.3))
	s.box(Sculpt.PAINT, Vector3(0, 1.07, 0.418), Vector3(0.44, 0.22, 0.006), Manor.CREAM, 0.002, Basis(Vector3.RIGHT, -0.3))
	for k in [0.68, 0.92]:       # gilt lines round the keyboard end, so it reads in a dark room
		s.box(Sculpt.METAL, Vector3(0, k, 0.705), Vector3(1.56, 0.018, 0.012), Manor.BRASS, 0.003)
		for e in [-1.0, 1.0]:
			s.box(Sculpt.METAL, Vector3(e * 0.803, k, 0.42), Vector3(0.012, 0.018, 0.54), Manor.BRASS, 0.003)
	_skin.append(s.node(_model))
	for oct in 5:
		var k := Sculpt.new()
		for i in 7:
			k.box(Sculpt.PAINT, Vector3((i - 3) * 0.040, 0, 0), Vector3(0.037, 0.03, 0.17), Manor.CREAM, 0.003)
		for i in [0, 1, 3, 4, 5]:
			k.box(Sculpt.PAINT, Vector3((i - 2.5) * 0.040, 0.02, -0.03), Vector3(0.02, 0.025, 0.10), Color(0.02, 0.02, 0.03), 0.003)
		var n := Node3D.new()
		n.position = Vector3((oct - 2) * 0.284, 0.815, 0.77)
		_model.add_child(n)
		k.node(n, Vector3.ZERO, false)
		_keys.append(n)
	_lid = Node3D.new()
	_lid.position = Vector3(-0.78, 0.95, 0)
	_model.add_child(_lid)
	var l := Sculpt.new()
	l.box(Sculpt.WOOD, Vector3(0.64, 0, -0.10), Vector3(1.28, 0.035, 0.68), black * 1.2, 0.015)
	l.box(Sculpt.WOOD, Vector3(0.46, 0, -0.50), Vector3(0.90, 0.035, 0.38), black * 1.2, 0.015)
	_skin.append(l.node(_lid))
	_add_eyes(_model, Vector3(0, 0.90, 0.72), 0.34, 0.09)
	_warn = Vis.ring(Tuning.PIANO_RADIUS - 0.08, Tuning.PIANO_RADIUS, Color(1.0, 0.72, 0.35, 0.5))
	_warn.position.y = 0.04
	_warn.visible = false
	_warn.set_meta("no_glow", true)
	add_child(_warn)
	add_child(_static_box(Vector3(1.6, 1.0, 1.4), 0.5))

func nav_footprint() -> Rect2:
	return _foot(position, Vector2(1.6, 1.6))

func is_ready() -> bool:
	return _cd <= 0.0 and _charge <= 0.0 and _wave < 0.0

func can_release() -> bool:
	return _charge <= 0.0

func primary(_aim: Vector3) -> void:
	if not is_ready():
		return
	_charge = Tuning.PIANO_CHARGE
	_swing += 1
	_hit = false

func incoming_attack() -> Dictionary:
	var d := dist_to_body()
	if (_charge <= 0.0 and _wave < 0.0) or d > Tuning.PIANO_RADIUS + 0.3:
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": World.flat(body().global_position - global_position).normalized(),
		"eta": maxf(_charge, 0.0) + maxf(d - maxf(_wave, 0.0), 0.0) / Tuning.PIANO_WAVE_SPEED}

func usefulness(at: Vector3) -> float:
	var d := World.flat_dist(global_position, at)
	return clampf(1.3 - d / Tuning.PIANO_RADIUS * 0.75, 0.0, 0.95)

func bot_act(bot: BotInput) -> bool:
	var ahead := body().global_position + bot._body_velocity() * Tuning.PIANO_CHARGE * float(bot.skill.lead)
	if World.flat_dist(ahead, global_position) < Tuning.PIANO_RADIUS * 0.9 and bot.may_fire(self) \
			and world.open_between(global_position, body().global_position):
		bot.press(PlayerInput.A_PRIMARY)
		bot._rest()
	return dist_to_body() < Tuning.PIANO_RADIUS * 1.3

func net_state() -> Array:
	return [_charge, _cd, _wave]

func apply_net(s: Array) -> void:
	_charge = s[0]
	_cd = s[1]
	_wave = s[2]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		if _charge > 0.0:
			_charge -= d
			if _charge <= 0.0:
				_wave = 0.0
				_cd = Tuning.PIANO_CD
		elif _wave >= 0.0:
			var was := _wave
			_wave += Tuning.PIANO_WAVE_SPEED * d
			var b := dist_to_body()
			if not _hit and b >= was - 0.4 and b <= minf(_wave, Tuning.PIANO_RADIUS):
				_hit = true
				if world.open_between(global_position, body().global_position):
					hit_body(Tuning.PIANO_DAMAGE)
			if _wave > Tuning.PIANO_RADIUS:
				_wave = -1.0
	var charging := _charge > 0.0
	if charging and not _seen_charge:
		Sfx.at("piano_charge", global_position, 0.0, 0.0)
	if _wave >= 0.0 and not _seen_wave:
		Sfx.at("piano_slam", global_position, 3.0, 0.0)
		world.shake(0.55, global_position)
		Fx.ring(world, global_position, Color(1.0, 0.75, 0.4), Tuning.PIANO_RADIUS, Tuning.PIANO_RADIUS / Tuning.PIANO_WAVE_SPEED)
		Fx.flash(world, global_position + Vector3(0, 1.2, 0), Color(1.0, 0.7, 0.35), 6.0, 0.4)
	_seen_charge = charging
	_seen_wave = _wave >= 0.0
	var k := 1.0 - _charge / Tuning.PIANO_CHARGE if charging else 0.0
	_warn.visible = charging
	Vis.set_color(_warn, Color(1.0, 0.72, 0.35, 0.2 + 0.6 * k))
	_lid.rotation.z = lerpf(_lid.rotation.z, 0.62 + (0.45 * k) - (0.6 if _wave >= 0.0 else 0.0) + (0.03 * sin(Time.get_ticks_msec() / 130.0) if is_haunted() else 0.0), 1.0 - exp(-20.0 * delta))
	var t := Time.get_ticks_msec() / 1000.0
	for i in _keys.size():
		var press := 0.0
		if is_haunted():
			press = maxf(0.0, sin(t * (18.0 if charging else 5.0) + i * 2.1)) * (0.018 if charging else 0.007)
		_keys[i].position.y = 0.815 - press
	_model.position = _tremble(0.018 * k + (0.003 if is_haunted() else 0.0))
	update_common(("ready in %.1f" % _cd if _cd > 0.0 else "READY") if occupant_known() else "", k)
