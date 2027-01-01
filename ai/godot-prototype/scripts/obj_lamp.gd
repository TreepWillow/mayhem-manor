class_name ObjLamp
extends Possessable

## Lamp -- the only thing in the house that attacks what the body knows rather
## than its Sanity. It drinks the light: for three seconds a body nearby can
## barely see past its own hands, and every other trap gets a free look.

var _cd := 0.0
var _out := 0.0
var _seen_out := false
var _shade: MeshInstance3D
var _light: OmniLight3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Lamp"
	radius = 15.0 * Tuning.S

func label_height() -> float:
	return 2.0

func verbs() -> Array:
	return ["Snuff the light", "--"]

func about() -> Array:
	return ["Blinds the body if it is near", ""]

func _build_visual() -> void:
	var s := Sculpt.new()
	s.lathe(Sculpt.METAL, Vector3.ZERO, [Vector2(0, 0.04), Vector2(0.20, 0.02), Vector2(0.23, 0), Vector2(0.24, 0.03), Vector2(0.09, 0.09), Vector2(0.03, 0.14), Vector2(0.028, 0.75), Vector2(0.06, 0.79), Vector2(0.028, 0.83), Vector2(0.024, 1.38)], Manor.BRASS, 16)
	for i in 3:
		var a := TAU * i / 3.0
		s.ball(Sculpt.METAL, Vector3(sin(a) * 0.2, 0.03, cos(a) * 0.2), Vector3(0.06, 0.045, 0.06), Manor.BRASS, 8)
	_skin.append(s.node(self))
	var g := Sculpt.new()
	g.lathe(Sculpt.GLOW, Vector3(0, 1.32, 0), [Vector2(0.30, 0), Vector2(0.27, 0.10), Vector2(0.17, 0.30), Vector2(0.10, 0.40)], Color(0.80, 0.34, 0.12) * 0.75, 18)
	for i in 14:
		var a := TAU * i / 14.0
		g.ball(Sculpt.GLOW, Vector3(sin(a) * 0.30, 1.285, cos(a) * 0.30), Vector3(0.014, 0.04, 0.014), Color(0.85, 0.55, 0.20) * 0.7, 6)
	_shade = g.node(self, Vector3.ZERO, false)
	var rim := Sculpt.new()
	rim.lathe(Sculpt.CLOTH, Vector3(0, 1.31, 0), [Vector2(0.305, 0), Vector2(0.315, 0.02), Vector2(0.30, 0.04)], Color(0.30, 0.08, 0.06), 18)
	rim.lathe(Sculpt.METAL, Vector3(0, 1.71, 0), [Vector2(0.10, 0), Vector2(0.11, 0.015), Vector2(0.03, 0.05), Vector2(0, 0.09)], Manor.BRASS, 12)
	_skin.append(rim.node(self))
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.45, 0)
	_light.light_color = Color(1.0, 0.62, 0.32)
	_light.omni_range = 5.5
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 20.0
	add_child(_light)
	_add_eyes(self, Vector3(0, 1.48, 0.25), 0.10, 0.065)

func is_ready() -> bool:
	return _cd <= 0.0

func primary(_aim: Vector3) -> void:
	if _cd > 0.0:
		return
	_cd = Tuning.LAMP_CD
	_out = Tuning.LAMP_DARK_TIME
	if dist_to_body() <= Tuning.LAMP_RANGE:
		world.dim_left = Tuning.LAMP_DARK_TIME
		hit_body(Tuning.LAMP_FRIGHT)

func usefulness(at: Vector3) -> float:
	return 0.45 if _cd <= 0.0 and World.flat_dist(global_position, at) < Tuning.LAMP_RANGE else 0.0

func bot_act(bot: BotInput) -> bool:
	var near := dist_to_body() < Tuning.LAMP_RANGE * 0.9
	if near and bot.may_fire(self):
		bot.press(PlayerInput.A_PRIMARY)
		bot._rest()
	return near and _cd <= 0.0      # no reason to linger once it has gone out

func net_state() -> Array:
	return [_cd, _out]

func apply_net(s: Array) -> void:
	_cd = s[0]
	_out = s[1]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server:
		_cd = maxf(0.0, _cd - d)
		_out = maxf(0.0, _out - d)
	var dark := _out > 0.0
	if dark and not _seen_out:
		Sfx.at("lamp_out", global_position, 2.0, 0.0)
		Fx.ring(world, global_position, Color(0.5, 0.2, 0.9), Tuning.LAMP_RANGE, 0.5)
	_seen_out = dark
	var t := Time.get_ticks_msec() / 1000.0
	var flick := 1.0 + (0.35 * sin(t * 31.0) * sin(t * 17.0) if is_haunted() else 0.05 * sin(t * 7.0))
	_light.light_energy = lerpf(_light.light_energy, 0.0 if dark else 1.5 * flick, 1.0 - exp(-14.0 * delta))
	_shade.visible = _light.light_energy > 0.25
	update_common(("ready in %.1f" % _cd if _cd > 0.0 else "READY") if occupant_known() else "")
