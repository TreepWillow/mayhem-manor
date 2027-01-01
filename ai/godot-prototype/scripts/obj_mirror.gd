class_name ObjMirror
extends Possessable

## Mirror -- fast travel, for the body and for ghosts. Each belongs to a pair of
## one colour, fixed every match, so the network can be learned.
##
## A ghost inside one has nothing to press: being there is the ability. The
## mirror still works, but it throws whoever uses it out of some OTHER mirror. The
## glass visibly sickens while that is so -- a body that looks will not step in.

const TONES := {"red": Color(1.0, 0.18, 0.20), "blue": Color(0.22, 0.45, 1.0), "green": Color(0.20, 0.95, 0.45),
	"gold": Color(1.0, 0.72, 0.12), "violet": Color(0.68, 0.28, 1.0)}

var _swirl: MeshInstance3D
var _light: OmniLight3D
var _sick := 0.0

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Mirror"
	radius = 24.0 * Tuning.S
	eye_out = 0.25

func label_height() -> float:
	return 2.7

func verbs() -> Array:
	return ["Scrambled", "--"]

func about() -> Array:
	return ["Walking in sends the body astray. Just wait", ""]

func tone() -> Color:
	return TONES.get(extra, TONES.red)

func out_dir() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

func _build_visual() -> void:
	rotation.y = yaw
	var s := Sculpt.new()
	var frame := (tone() * 0.42).lerp(Manor.BRASS, 0.18)
	frame.a = 1.0
	const H := 2.25
	const R := 0.56
	s.box(Sculpt.WOOD, Vector3(0, H / 2, 0.03), Vector3(R * 2 + 0.1, H, 0.05), Manor.EBONY, 0.01)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.METAL, Vector3(k * R, 1.02, 0.09), Vector3(0.12, 2.0, 0.12), frame, 0.035)
		s.ball(Sculpt.METAL, Vector3(k * R, 0.07, 0.12), Vector3(0.12, 0.08, 0.14), frame, 10)
		s.ball(Sculpt.METAL, Vector3(k * R, 2.06, 0.10), Vector3(0.10, 0.13, 0.08), frame * 1.3, 10)
	s.box(Sculpt.METAL, Vector3(0, 0.06, 0.09), Vector3(R * 2, 0.12, 0.13), frame, 0.03)
	for i in 9:             # an arched crest
		var a := lerpf(-1.25, 1.25, i / 8.0)
		s.box(Sculpt.METAL, Vector3(sin(a) * R * 1.04, 2.02 + cos(a) * 0.24, 0.09), Vector3(0.19, 0.12, 0.12), frame, 0.035, Basis(Vector3.BACK, -a * 0.55))
	s.ball(Sculpt.GLOW, Vector3(0, 2.32, 0.14), Vector3(0.075, 0.095, 0.05), tone() * 0.8, 12)
	_skin.append(s.node(self))
	_swirl = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(R * 2 - 0.08, 2.04)
	_swirl.mesh = qm
	_swirl.material_override = Manor.shader_mat("mirror", {"tone": tone()})
	_swirl.position = Vector3(0, 1.10, 0.10)
	_swirl.set_meta("no_glow", true)
	_swirl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_swirl)
	_light = OmniLight3D.new()
	_light.position = Vector3(0, 1.3, 0.7)
	_light.light_color = tone()
	_light.light_energy = 0.55
	_light.omni_range = 3.2
	_light.distance_fade_enabled = true
	_light.distance_fade_begin = 18.0
	add_child(_light)
	_add_eyes(self, Vector3(0, 1.62, 0.13), 0.17, 0.10)

func is_ready() -> bool:
	return false

func _mirrors(partner: bool) -> Array:
	return world.objects.filter(func(o): return is_instance_valid(o) and o is ObjMirror and o != self \
		and ((o as ObjMirror).extra == extra) == partner)

## Where this one leads right now: its partner, or anywhere else while haunted.
func _exit() -> ObjMirror:
	var go: Array = _mirrors(occupant == null and not armed())
	if go.is_empty():
		go = _mirrors(true)
	return go.pick_random() if not go.is_empty() else null

## You have to mean it: right up against the glass, and walking into it.
func _walking_in(at: Vector3, going: Vector3, least: float) -> bool:
	if not World.level(at, global_position):
		return false
	var to := World.flat(at - global_position)
	var off := to.dot(out_dir())
	var side := absf(to.dot(Vector3(out_dir().z, 0, -out_dir().x)))
	return off > 0.0 and off < 0.62 and side < 0.5 and going.dot(out_dir()) < -least

func _process(delta: float) -> void:
	if world.is_server and world.warp_cd <= 0.0 and world.winner == null \
			and _walking_in(body().global_position, body().velocity, 0.5):
		var to := _exit()
		if to != null:
			unhaunt()                  # a haunted one lies to you once
			world.warp_body(to.global_position + to.out_dir() * 1.25)
	if world.is_server and world.winner == null:
		for p in world.players:
			if p.state == Player.State.GHOST and p.warp_cd <= 0.0 and _walking_in(p.global_position, p.input.move_vector(), 0.2) \
					and p.input.wants_mirror(self):
				var to := _exit()
				if to != null:
					p.warp_cd = Tuning.GHOST_WARP_COOLDOWN
					p.global_position = to.global_position + to.out_dir() * 1.25
	_sick = move_toward(_sick, 1.0 if is_haunted() else 0.0, delta * 2.5)
	_swirl.set_instance_shader_parameter("sick", _sick)
	_light.light_color = tone().lerp(Color(0.55, 1.0, 0.25), _sick)
	_light.light_energy = 0.55 + _sick * (0.8 + 0.6 * sin(Time.get_ticks_msec() / 90.0))
	_see_through(out_dir(), _skin + [_swirl])
	update_common("scrambled" if occupant_known() else "")

## It is flat against a wall, so from behind there would only be bricks. Watch
## the floor in front of it instead: the wall fades and you look out of it.
func view_point() -> Vector3:
	return global_position + out_dir() * 1.1
