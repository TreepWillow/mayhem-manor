class_name ObjCandle
extends ObjWalker

## Candle -- a one-shot commitment. Light it up and it has five seconds of legs
## and one gout of flame; it melts either way.

var _lit := false
var _flame := 0.0
var _flame_dir := Vector3.BACK
var _fired := false
var _seen_lit := false
var _seen_flame := false
var _wax: Node3D
var _light: OmniLight3D
var _drip := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Candle"
	radius = 16.0 * Tuning.S
	walk_for = Tuning.CANDLE_WALK_TIME
	walk_cd = 99.0
	pace = Tuning.CANDLE_SPEED

func label_height() -> float:
	return 1.7

func verbs() -> Array:
	return ["Come alive", "Breathe fire"]

func about() -> Array:
	return ["Walk for 5s, then melt away", "At where you point. Only once"]

func second_waits() -> String:
	return "Come alive first" if not _lit else ""

func _build_visual() -> void:
	_model = Node3D.new()
	_model.rotation.y = yaw
	add_child(_model)
	var s := Sculpt.new()
	s.lathe(Sculpt.METAL, Vector3.ZERO, [Vector2(0, 0.05), Vector2(0.24, 0.02), Vector2(0.27, 0), Vector2(0.28, 0.03), Vector2(0.12, 0.09), Vector2(0.05, 0.16), Vector2(0.045, 0.34), Vector2(0.09, 0.40), Vector2(0.05, 0.46), Vector2(0.15, 0.54), Vector2(0.24, 0.56), Vector2(0.25, 0.60), Vector2(0.0, 0.58)], Manor.BRASS, 18)
	_skin.append(s.node(_model))
	_wax = Node3D.new()
	_wax.position.y = 0.58
	_model.add_child(_wax)
	var w := Sculpt.new()
	w.lathe(Sculpt.PAINT, Vector3.ZERO, [Vector2(0, 0), Vector2(0.155, 0), Vector2(0.15, 0.08), Vector2(0.135, 0.5), Vector2(0.14, 0.68), Vector2(0.11, 0.70), Vector2(0, 0.67)], Manor.WAX, 16)
	var rng := RandomNumberGenerator.new()
	rng.seed = 90 + net_index
	for i in 9:
		var a := TAU * i / 9.0 + rng.randf() * 0.4
		var long := rng.randf_range(0.08, 0.34)
		w.ball(Sculpt.PAINT, Vector3(sin(a) * 0.14, 0.68 - long / 2, cos(a) * 0.14), Vector3(0.026, long / 2 + 0.02, 0.026), Manor.WAX * 1.04, 8)
	w.rod(Sculpt.PAINT, Vector3(0, 0.66, 0), Vector3(0.01, 0.76, 0), 0.010, Color(0.05, 0.04, 0.04), 6)
	w.ball(Sculpt.PAINT, Vector3(0, 0.30, 0.142), Vector3(0.05, 0.032, 0.012), Color(0.10, 0.06, 0.05), 10)   # a mouth
	_skin.append(w.node(_wax))
	Manor.flame(_wax, Vector3(0, 0.80, 0), 0.22)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.6, 0)
	_light.light_color = Color(1.0, 0.66, 0.32)
	_light.light_energy = 0.8
	_light.omni_range = 4.0
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 18.0
	add_child(_light)
	_add_eyes(_wax, Vector3(0, 0.46, 0.142), 0.058, 0.042)

func can_release() -> bool:
	return not _lit

func is_ready() -> bool:
	return not _lit

func primary(_aim: Vector3) -> void:
	if _lit:
		return
	_lit = true
	_walk = walk_for

func secondary(aim: Vector3) -> void:
	if not _lit or _flame > 0.0 or _fired:
		return
	_flame_dir = World.flat(aim).normalized()
	_face = atan2(_flame_dir.x, _flame_dir.z)
	_flame = Tuning.CANDLE_FLAME_WINDUP
	_swing += 1

func _may_move() -> bool:
	return _flame <= 0.0          # it plants its feet to breathe

func _walk_ended() -> void:
	destroy()

func incoming_attack() -> Dictionary:
	if _flame <= 0.0 or not in_cone(body().global_position, _flame_dir, Tuning.CANDLE_FLAME_RANGE, Tuning.CANDLE_FLAME_ANGLE * 1.3):
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _flame_dir, "eta": _flame}

func usefulness(at: Vector3) -> float:
	return clampf(0.95 - World.flat_dist(global_position, at) / 10.0, 0.0, 0.75)

func bot_act(bot: BotInput) -> bool:
	var d := dist_to_body()
	if not _lit:
		if d < 7.0 and bot.may_fire(self):
			bot.press(PlayerInput.A_PRIMARY)
		return d < 7.0
	if (d < Tuning.CANDLE_FLAME_RANGE * 0.75 or _walk < 0.6) and _flame <= 0.0 and world.open_between(global_position, body().global_position):
		bot.aim_at(self, Tuning.CANDLE_FLAME_WINDUP)
		bot.press(PlayerInput.A_SECONDARY)
	else:
		_chase(bot)
	return true

func _net_extra() -> Array:
	return [_lit, _flame, atan2(_flame_dir.x, _flame_dir.z)]

func _apply_extra(s: Array) -> void:
	_lit = s[0]
	_flame = s[1]
	_flame_dir = Vector3(sin(s[2]), 0, cos(s[2]))

func _process(delta: float) -> void:
	var d := _tick_walk(delta)
	if is_queued_for_deletion():
		return
	if world.is_server and _flame > 0.0:
		_flame -= d
		if _flame <= 0.0:
			_fired = true
			if in_cone(body().global_position, _flame_dir, Tuning.CANDLE_FLAME_RANGE, Tuning.CANDLE_FLAME_ANGLE):
				hit_body(Tuning.CANDLE_DAMAGE)
			destroy()
			return
	if _lit and not _seen_lit:
		Sfx.at("candle_wake", global_position, 0.0)
		Fx.flash(world, global_position + Vector3(0, 1.4, 0), Color(1.0, 0.6, 0.2), 5.0, 0.4)
	_seen_lit = _lit
	_seen_flame = _seen_flame or _flame > 0.0
	_turn(_model, delta)
	var run := clampf(_speed / 4.0, 0.0, 1.0)
	_model.position = Vector3(0, absf(sin(_stride * 1.3)) * 0.14 * run, 0) + _tremble(0.004 if is_haunted() else 0.0)
	_model.rotation.z = sin(_stride * 1.3) * 0.12 * run
	var left := _walk / walk_for if _lit else 1.0
	_wax.scale = Vector3(1.0 + 0.35 * (1.0 - left), 0.25 + 0.75 * left, 1.0 + 0.35 * (1.0 - left))
	var rear := 1.0 - _flame / Tuning.CANDLE_FLAME_WINDUP if _flame > 0.0 else 0.0
	_model.rotation.x = -0.4 * rear
	_light.position.y = 0.9 + 0.7 * left
	_light.light_energy = (2.2 if _lit else 0.8) * (0.9 + 0.12 * sin(Time.get_ticks_msec() / 70.0)) + rear * 4.0
	if _lit:
		_drip -= delta
		if _drip <= 0.0:
			_drip = 0.16
			Fx.burst(world, global_position + Vector3(0, 0.4, 0), Color(0.95, 0.88, 0.7, 0.8), 3, 0.8, 0.10, 0.6, -5.0, true)
	update_common(("melting  %.1f" % _walk if _lit else "READY") if occupant_known() else "", rear)

func destroy() -> void:
	# A client only learns it is gone, so it works out from the wind-up whether
	# it went in a gout of flame or just ran down.
	if _fired or _seen_flame:
		Sfx.at("flame_burst", global_position, 3.0)
		world.shake(0.4, global_position)
		Fx.flash(world, global_position + _flame_dir * 1.4 + Vector3(0, 1.0, 0), Color(1.0, 0.5, 0.15), 10.0, 0.5)
		for q in [Color(1.0, 0.85, 0.35), Color(1.0, 0.45, 0.10), Color(0.8, 0.15, 0.05)]:
			Fx.spray(world, global_position + Vector3(0, 1.1, 0), _flame_dir, q, 50, 8.0, Tuning.CANDLE_FLAME_ANGLE, 0.38, 0.5)
	else:
		Sfx.at("candle_out", global_position, 0.0)
	Fx.burst(world, global_position + Vector3(0, 0.3, 0), Color(0.95, 0.88, 0.7, 0.7), 26, 2.2, 0.25, 0.9, -5.0, true)
	super()
