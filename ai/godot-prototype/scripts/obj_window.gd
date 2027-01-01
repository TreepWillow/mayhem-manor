class_name ObjWindow
extends Possessable

## Window -- one use, until it mends: a cone of stained glass, straight out into the room. It is
## fixed to its wall and cannot aim, so it is all about who walks past.

const LO := 0.75
const HI := 2.95
const WIDE := 1.35

var spent := false
var _windup := 0.0
var _swing := 0
var _glass: MeshInstance3D
var _light: OmniLight3D
var _was_spent := false
var _was_winding := false

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Stained Window"
	radius = 26.0 * Tuning.S

func label_height() -> float:
	return 3.1

func verbs() -> Array:
	return ["Shatter", "--"]

func about() -> Array:
	return ["Sprays glass in front. Then it has to mend", ""]

func _build_visual() -> void:
	rotation.y = yaw
	var s := Sculpt.new()
	var mid := (LO + HI) / 2.0
	var h := HI - LO
	s.box(Sculpt.PAINT, Vector3(0, mid, 0.012), Vector3(WIDE, h, 0.01), Color(0.02, 0.03, 0.07), 0.002)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * WIDE / 2, mid, 0.07), Vector3(0.12, h + 0.12, 0.14), Manor.EBONY * 1.6, 0.02)
	for y in [LO, HI]:
		s.box(Sculpt.WOOD, Vector3(0, y, 0.07), Vector3(WIDE + 0.2, 0.12, 0.16), Manor.EBONY * 1.6, 0.02)
	_skin.append(s.node(self))
	# A rose of coloured panes with a skull at its heart, leaded together.
	var g := Sculpt.new()
	var cols := [Color(0.75, 0.10, 0.12), Color(0.10, 0.22, 0.75), Color(0.85, 0.55, 0.08), Color(0.10, 0.50, 0.28), Color(0.50, 0.12, 0.60)]
	for i in 8:
		var a := TAU * i / 8.0
		var c := Vector3(sin(a) * 0.36, mid + cos(a) * 0.36, 0.055)
		g.ball(Sculpt.GLOW, c, Vector3(0.15, 0.22, 0.012), (cols[i % 5] as Color) * 0.55, 12, Basis(Vector3.BACK, -a))
		g.rod(Sculpt.PAINT, Vector3(sin(a + 0.39) * 0.16, mid + cos(a + 0.39) * 0.16, 0.065), Vector3(sin(a + 0.39) * 0.62, mid + cos(a + 0.39) * 0.62, 0.065), 0.011, Color(0.03, 0.03, 0.04))
	g.ball(Sculpt.GLOW, Vector3(0, mid + 0.02, 0.06), Vector3(0.11, 0.12, 0.014), Color(0.55, 0.52, 0.40), 14)
	for k in [-1.0, 1.0]:
		g.ball(Sculpt.PAINT, Vector3(k * 0.045, mid + 0.02, 0.075), Vector3(0.028, 0.034, 0.008), Color(0.02, 0.02, 0.03), 8)
		for y in [LO + 0.24, HI - 0.24]:
			g.box(Sculpt.GLOW, Vector3(k * 0.33, y, 0.045), Vector3(0.58, 0.30, 0.012), (cols[int(y * 3 + k) % 5] as Color) * 0.4, 0.01)
	for y in [LO + 0.42, HI - 0.42]:
		g.rod(Sculpt.PAINT, Vector3(-WIDE / 2, y, 0.06), Vector3(WIDE / 2, y, 0.06), 0.014, Color(0.03, 0.03, 0.04))
	_glass = g.node(self, Vector3.ZERO, false)
	_skin.append(_glass)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.7, 0.8)
	_light.light_color = Color(0.85, 0.45, 0.75)
	_light.light_energy = 0.7
	_light.omni_range = 3.6
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 18.0
	add_child(_light)
	_add_eyes(self, Vector3(0, HI - 0.62, 0.10), 0.24, 0.11)

func can_possess() -> bool:
	return occupant == null and not spent

func used_up() -> bool:
	return spent

func mend() -> void:
	spent = false

func is_ready() -> bool:
	return not spent and _windup <= 0.0

func can_release() -> bool:
	return _windup <= 0.0

func primary(_aim: Vector3) -> void:
	if not is_ready():
		return
	_windup = Tuning.WINDOW_WINDUP
	_swing += 1

func _out() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func _covers(at: Vector3) -> bool:
	return in_cone(at, _out(), Tuning.WINDOW_RANGE, Tuning.WINDOW_ANGLE)

func incoming_attack() -> Dictionary:
	if _windup <= 0.0 or not _covers(body().global_position):
		return {}
	return {"key": "%d/%d" % [net_index, _swing], "dir": _out(), "eta": _windup}

func usefulness(at: Vector3) -> float:
	return 0.9 if _covers(at) else clampf(0.4 - World.flat_dist(global_position, at) / 14.0, 0.0, 0.3)

func bot_act(bot: BotInput) -> bool:
	var at := body().global_position + bot._body_velocity() * Tuning.WINDOW_WINDUP * float(bot.skill.lead)
	if _covers(at) and bot.may_fire(self):
		bot.press(PlayerInput.A_PRIMARY)
	return dist_to_body() < 6.0

func net_state() -> Array:
	return [spent, _windup]

func apply_net(s: Array) -> void:
	spent = s[0]
	_windup = s[1]

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	if world.is_server and _windup > 0.0:
		_windup -= d
		if _windup <= 0.0:
			spent = true
			if _covers(body().global_position):
				hit_body(Tuning.WINDOW_DAMAGE)
			if occupant != null:
				occupant.release_object()
	if _windup > 0.0 and not _was_winding:
		Sfx.at("glass_creak", global_position, 0.0)
	_was_winding = _windup > 0.0
	if spent and not _was_spent:
		Sfx.at("glass_break", global_position, 3.0)
		world.shake(0.5, global_position)
		for q in [[Color(1.0, 0.3, 0.3), -0.4], [Color(0.4, 0.55, 1.0), 0.0], [Color(1.0, 0.8, 0.3), 0.4]]:
			Fx.spray(world, global_position + _out() * 0.2 + Vector3(0, 1.5, 0), _out().rotated(Vector3.UP, q[1]), q[0], 34, 9.0, 22.0, 0.11, 0.6)
	elif _was_spent and not spent:
		world.welcome_back(self)
	_was_spent = spent
	_glass.visible = not spent
	_light.light_energy = 0.25 if spent else 0.7 + (3.0 * (1.0 - _windup / Tuning.WINDOW_WINDUP) if _windup > 0.0 else 0.0)
	_light.light_color = Color(0.4, 0.55, 1.0) if spent else Color(0.85, 0.45, 0.75)
	_glass.position = _tremble(0.02) if _windup > 0.0 else Vector3.ZERO
	_see_through(_out(), _skin)
	update_common("" if not occupant_known() else "one use", 1.0 - _windup / Tuning.WINDOW_WINDUP if _windup > 0.0 else 0.0)

## It is flat against a wall, so from behind there would only be bricks. Watch
## the floor in front of it instead: the wall fades and you look out of it.
func view_point() -> Vector3:
	return global_position + _out() * 1.1
