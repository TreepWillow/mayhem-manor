class_name CameraRig
extends Camera3D

## Third person: behind your ghost, your body, or the trunk you are hiding in.
##
## Used whenever a screen belongs to one player (solo, online). A shared screen
## has nobody to stand behind, so it keeps the fixed view over the whole house.
##
## Movement and aim are both read relative to this camera, and turned back into
## the same world-space vectors as before in PlayerInput -- so the rules, the
## network protocol and the bots are none the wiser.

const PITCH_MIN := -1.15
const PITCH_MAX := 0.42

static var SENSITIVITY := 1.0
static var DISTANCE := 4.4

var world: World
var follow := false
var yaw := 0.0
var pitch := -0.25

var _focus := Vector3.ZERO
var _dist := DISTANCE
var _trauma := 0.0
var _kick := 0.0
var _placed := false
var _orbit := false
var _outside := 0.0

func setup(p_world: World, p_follow: bool) -> void:
	world = p_world
	follow = p_follow
	far = 120.0
	near = 0.06
	process_priority = 10          # after everyone has moved
	set_follow(p_follow)

func set_follow(on: bool) -> void:
	follow = on
	world.manor.upper.visible = on
	# Under the shared camera the walls drop to dado height so they hide less.
	world.manor.walls.scale.y = 1.0 if on else 0.46
	world.manor.set_distance_fade(on)
	if not on:
		overview()

func overview() -> void:
	var centre := Vector3(Tuning.ROOM_W / 2.0, 0.0, Tuning.ROOM_H / 2.0)
	var tilt := deg_to_rad(Tuning.CAM_TILT_DEG)
	fov = Tuning.CAM_FOV
	position = centre + Vector3(0.0, cos(tilt), sin(tilt)) * Tuning.CAM_HEIGHT
	rotation = Vector3(-PI / 2.0 + tilt, 0.0, 0.0)
	RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO)

## Slow drift through the house, for behind the main menu.
func backdrop() -> void:
	_orbit = true
	follow = false
	world.manor.upper.visible = true
	world.manor.walls.scale.y = 1.0
	fov = 62.0
	RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO)

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

func _capturing() -> bool:
	return follow and world.winner == null and not get_tree().paused and not world.menu_open() and world.viewer() != null

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _capturing() \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		yaw -= m.relative.x * 0.0026 * SENSITIVITY
		pitch = clampf(pitch - m.relative.y * 0.0022 * SENSITIVITY, PITCH_MIN, PITCH_MAX)

func _process(delta: float) -> void:
	if _orbit:
		var t := Time.get_ticks_msec() / 1000.0
		var u := fmod(t * 0.018, 1.0)
		position = Manor.du(lerpf(120, 1500, 0.5 - 0.5 * cos(u * TAU)), 442, 1.75 + sin(t * 0.3) * 0.08)
		rotation = Vector3(-0.05, -PI / 2.0 * signf(sin(u * TAU)) + sin(t * 0.21) * 0.45, 0)
		return
	if not follow:
		return
	var want_capture := _capturing()
	if DisplayServer.get_name() != "headless":
		var mode := Input.MOUSE_MODE_CAPTURED if want_capture else Input.MOUSE_MODE_VISIBLE
		if Input.mouse_mode != mode:
			Input.mouse_mode = mode
	var me := world.viewer()
	if me == null:
		return
	if want_capture:
		var stick := me.input.look_stick() / Engine.time_scale      # turning your head is not part of the match
		yaw -= stick.x * delta * 2.9 * SENSITIVITY
		pitch = clampf(pitch - stick.y * delta * 2.1 * SENSITIVITY, PITCH_MIN, PITCH_MAX)

	var at := me.global_position
	var height := 1.25
	var shoulder := 0.42
	var dist := DISTANCE
	var solid := false
	var pace := 0.0
	var hole := 1.7
	match me.state:
		Player.State.BODY:
			at = world.host_body.smooth_position()
			height = 1.42
			solid = true
			pace = world.host_body.pace()
		Player.State.POSSESSING:
			height = 1.35
			shoulder = 0.0           # the reticle has to mean exactly what it says
			dist = DISTANCE + 0.9
			var o := me.possessed_view()
			if o != null:
				at = World.flat(o.view_point())
				if o.view_point() != o.anchor():
					hole = 2.6
				else:
					# With a wall close behind it, stand off a little, so that the
					# wall is behind the thing we are following and can fade.
					var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
					var from := at + fwd * 0.3 + Vector3.UP
					var q := PhysicsRayQueryParameters3D.create(from, from - fwd * 1.3, 2)
					var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
					if not hit.is_empty():
						at += fwd * clampf(1.3 - from.distance_to(hit.position), 0.0, 1.0)
		_:
			at = me.smooth_position()
			pace = me.pace()
	var target := World.flat(at) + Vector3(0, height, 0)
	if not _placed or _focus.distance_to(target) > 5.0:
		_focus = target
		if not _placed:
			# Start out looking down the longest view: along the house.
			yaw = -PI / 2.0 if at.x < Tuning.ROOM_W / 2.0 else PI / 2.0
		_placed = true
	_focus = _focus.lerp(target, 1.0 - exp(-14.0 * delta))

	var look := Basis.from_euler(Vector3(pitch, yaw, 0))
	var off := look * Vector3(shoulder, 0.12, dist)
	# Never through the ceiling or the floor: come in closer instead.
	var room := 1.0
	if off.y > 0.0:
		room = minf(room, (Manor.CEILING - 0.28 - _focus.y) / off.y)
	elif off.y < 0.0:
		room = minf(room, (_focus.y - 0.22) / -off.y)
	if solid:
		# The body is made of meat, so its camera stops at walls.
		var q := PhysicsRayQueryParameters3D.create(_focus, _focus + off * 1.06, 2)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			room = minf(room, _focus.distance_to(hit.position) / (off.length() * 1.06) - 0.05)
	room = clampf(room, 0.12, 1.0)
	_dist = room if room < _dist else lerpf(_dist, room, 1.0 - exp(-5.0 * delta))
	var pos := _focus + off * _dist
	if not solid:
		# Backed up against the outside of the house: go through it, and fade
		# most of that wall rather than a porthole, like opening a doll's house.
		var over := maxf(maxf(0.75 - pos.x, pos.x - Tuning.ROOM_W + 0.75), maxf(0.75 - pos.z, pos.z - Tuning.ROOM_H + 0.75))
		_outside = lerpf(_outside, clampf(over / 1.2, 0.0, 1.0), 1.0 - exp(-9.0 * delta))
		hole = lerpf(hole, 9.0, _outside)

	_trauma = move_toward(_trauma, 0.0, delta * 1.7)
	var j := _trauma * _trauma
	var t := Time.get_ticks_msec() / 1000.0
	global_position = pos + look * Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), 0) * 0.09 * j
	rotation = Vector3(pitch + sin(t * 47.0) * 0.02 * j, yaw + sin(t * 41.0) * 0.02 * j, sin(t * 37.0) * 0.035 * j)
	_kick = lerpf(_kick, clampf(pace / 8.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	fov = 66.0 + _kick * 7.0
	RenderingServer.global_shader_parameter_set("cut_focus",
		Vector4(_focus.x, _focus.y - 0.35, _focus.z, 0.75 if solid else hole))
	if me.input.third_person:
		me.input.look_yaw = yaw
		me.input.look_point = _aim_point(at)

## Where the reticle meets the floor, or a spot well ahead if it never does.
func _aim_point(from: Vector3) -> Vector3:
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var dir := -global_transform.basis.z
	if dir.y < -0.02:
		var hit := global_position - dir * (global_position.y / dir.y)
		if World.flat_dist(hit, global_position) < 30.0 \
				and World.flat(hit - from).dot(ahead) > 1.0:
			return World.flat(hit)
	return World.flat(from) + ahead * 12.0

func _exit_tree() -> void:
	if follow and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
