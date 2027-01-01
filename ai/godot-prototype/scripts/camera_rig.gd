class_name CameraRig
extends Camera3D

## Third person: behind your ghost, your body, or the trunk you are hiding in.
## First person, for those who prefer it: out of the eyes of the same three.
## Bird's eye: over the floor you are on, with the roof off. North is up, the
## cursor aims and the wheel zooms. V goes round all three.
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
static var FIRST_PERSON := false          # this screen's choice; nobody else is told
static var OVERHEAD := false              # never both
static var ZOOM := 17.0                   # metres up, for that one

const VIEWS := ["Third person", "First person", "Bird's eye"]
const ZOOM_RANGE := Vector2(9.0, 28.0)    # the furthest shows the whole floor

static func view_now() -> int:
	return 2 if OVERHEAD else int(FIRST_PERSON)

static func set_view(i: int) -> void:
	FIRST_PERSON = i == 1
	OVERHEAD = i == 2


const FP_PITCH := Vector2(-1.35, 1.25)
const FP_LEVEL := 0.2                     # a view from behind looks down; eyes look ahead
const OWN_LAYER := 1 << 19                # what a first-person camera does not draw: yourself
const EYE_BODY := 1.42
const EYE_GHOST := 1.32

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
var _fp := 0.0                 # 0 behind you, 1 in your head
var _fp_was := false
var _over := 0.0               # 0 down here, 1 up there
var _above := Vector3.INF
var _eye := Vector3.ZERO
var _eye_lag := Vector3.ZERO   # so moving into a new head is a glide, not a cut
var _head_of: Node = null
var _turn_left := 0.0
var _hidden: Array = []
var _hidden_key: Node = null
var _hand: ViewHand
var _look_was := Vector2.ZERO

func setup(p_world: World, p_follow: bool) -> void:
	world = p_world
	follow = p_follow
	far = 120.0
	near = 0.06
	process_priority = 10          # after everyone has moved
	cull_mask &= ~OWN_LAYER
	_fp_was = FIRST_PERSON
	_fp = 1.0 if FIRST_PERSON else 0.0
	_over = 1.0 if OVERHEAD else 0.0
	if FIRST_PERSON:
		pitch += FP_LEVEL
	_hand = ViewHand.new()
	_hand.visible = false
	add_child(_hand)
	set_follow(p_follow)

func set_follow(on: bool) -> void:
	follow = on
	_roof(on and not overhead())
	if not on:
		overview()

## Seen from above, ceilings come off and walls drop to dado height so they hide less.
func _roof(on: bool) -> void:
	_roofed = on
	for m in world.manors:
		m.upper.visible = on
		m.walls.scale.y = 1.0 if on else 0.46
		m.set_distance_fade(on)

var _roofed := true

## True once this screen is looking down on the house.
func overhead() -> bool:
	return follow and _over > 0.5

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
	_roof(true)
	fov = 62.0
	RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO)

func shake(amount: float) -> void:
	_trauma = minf(1.0, _trauma + amount)

## True once this screen really is looking out of somebody's eyes.
func first_person() -> bool:
	return follow and _fp > 0.55

func _pitch_limits() -> Vector2:
	return FP_PITCH if FIRST_PERSON else Vector2(PITCH_MIN, PITCH_MAX)

func _capturing() -> bool:
	return _playing() and not OVERHEAD          # up there you point with it

func _playing() -> bool:
	return follow and world.winner == null and not world.mouse_wanted and not get_tree().paused and not world.menu_open() and world.viewer() != null

## Take the mouse to look around with, or give it back. The pause menu calls this
## as well, because this camera is paused along with the rest of the match.
func sync_mouse() -> void:
	if not follow or DisplayServer.get_name() == "headless":
		return
	var mode := Input.MOUSE_MODE_CAPTURED if _capturing() else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != mode:
		Input.mouse_mode = mode

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and _capturing() \
			and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		yaw -= m.relative.x * 0.0026 * SENSITIVITY
		pitch = clampf(pitch - m.relative.y * 0.0022 * SENSITIVITY, _pitch_limits().x, _pitch_limits().y)
	elif _playing() and (Binds.hit(event, "p1", "view") or Binds.hit(event, "pad", "view")):
		set_view((view_now() + 1) % VIEWS.size())
		Settings.save()
	elif OVERHEAD and _playing() and event is InputEventMouseButton and event.pressed:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_WHEEL_UP: ZOOM = maxf(ZOOM_RANGE.x, ZOOM - 1.5)
			MOUSE_BUTTON_WHEEL_DOWN: ZOOM = minf(ZOOM_RANGE.y, ZOOM + 1.5)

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
	sync_mouse()
	var me := world.viewer()
	if me == null:
		return
	if want_capture:
		var stick := me.input.look_stick() / Engine.time_scale      # turning your head is not part of the match
		yaw -= stick.x * delta * 2.9 * SENSITIVITY
		pitch -= stick.y * delta * 2.1 * SENSITIVITY
	if FIRST_PERSON != _fp_was:            # by key, stick or the Settings screen
		_fp_was = FIRST_PERSON
		pitch += FP_LEVEL if FIRST_PERSON else -FP_LEVEL
	pitch = clampf(pitch, _pitch_limits().x, _pitch_limits().y)
	_fp = move_toward(_fp, 1.0 if FIRST_PERSON else 0.0, delta / Engine.time_scale / 0.28)

	_over = move_toward(_over, 1.0 if OVERHEAD else 0.0, delta / Engine.time_scale / 0.3)
	if _roofed == overhead():
		_roof(not overhead())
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
				at = World.feet(o.view_point())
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
	var target := at + Vector3(0, height, 0)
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
	var base := World.feet(at).y
	if _near_stairs(at):
		# There are holes in it here, so look for what is really in the way.
		var reach := off.length()
		var q := PhysicsRayQueryParameters3D.create(_focus, _focus + off * (1.0 + 2.0 / reach), Stairs.SLAB)
		var hit := world.get_world_3d().direct_space_state.intersect_ray(q)
		if not hit.is_empty():
			# Stay the same distance off it however shallow the angle.
			var slant := maxf(absf((off / reach).dot(hit.normal)), 0.12)
			room = clampf((_focus.distance_to(hit.position) - 0.28 / slant) / reach, 0.05, 1.0)
	elif absf(_focus.y - base - height) > 0.4:
		pass                      # a ghost on its way through a ceiling
	elif off.y > 0.0:
		room = minf(room, (base + Manor.CEILING - 0.28 - _focus.y) / off.y)
	elif off.y < 0.0:
		room = minf(room, (_focus.y - base - 0.22) / -off.y)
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

	var duck := world.host_body.duck() if solid and _fp > 0.0 else 0.0
	_look_out(me, delta)
	if _fp > 0.0:
		pos = pos.lerp(_eye - Vector3(0, duck * 0.62, 0), smoothstep(0.0, 1.0, _fp))
	_hide_self(me)
	_hand.visible = solid and first_person()
	if _hand.visible:
		_hand.dress(me.body_role_id)
		var turned := Vector2(wrapf(yaw - _look_was.x, -PI, PI), _look_was.y - pitch) / maxf(delta, 0.001)
		_hand.animate(delta, pace, turned, duck)
	_look_was = Vector2(yaw, pitch)

	_trauma = move_toward(_trauma, 0.0, delta * 1.7)
	var j := _trauma * _trauma
	var t := Time.get_ticks_msec() / 1000.0
	global_position = pos + look * Vector3(sin(t * 61.0), sin(t * 53.0 + 1.0), 0) * 0.09 * j
	rotation = Vector3(pitch + sin(t * 47.0) * 0.02 * j, yaw + sin(t * 41.0) * 0.02 * j, sin(t * 37.0) * 0.035 * j - duck * 0.10 * _fp)
	_kick = lerpf(_kick, clampf(pace / 8.0, 0.0, 1.0), 1.0 - exp(-4.0 * delta))
	fov = 66.0 + _kick * 7.0
	RenderingServer.global_shader_parameter_set("cut_focus",
		Vector4(_focus.x, _focus.y - 0.35, _focus.z, (0.75 if solid else hole) * (1.0 - _fp) * (1.0 - _over)))      # your own eyes do not see through walls
	if _over > 0.0:
		_from_above(at, delta)
	if me.input.third_person and overhead():
		me.input.look_yaw = 0.0
		me.input.look_point = _pointed_at(me, at)
		me.input.look_floor = me.input.look_point
	elif me.input.third_person:
		me.input.look_yaw = yaw
		me.input.look_point = _aim_point(Vector3(_eye.x, base, _eye.z) if first_person() else at, base)
		var gaze := -global_basis.z
		var down: Variant = Plane(Vector3.UP, base).intersects_ray(global_position, gaze)
		var far_off := global_position + gaze * 60.0
		me.input.look_floor = down if down != null else Vector3(far_off.x, base, far_off.z)

func _near_stairs(at: Vector3) -> bool:
	for st in world.stairs:
		if at.y > (st.from - 0.5) * Tuning.STOREY and at.y < (st.from + 1.5) * Tuning.STOREY \
				and World.plan_dist(at, st.foot(-st.length / 2.0)) < st.length * Tuning.S / 2.0 + DISTANCE + 1.0:
			return true
	return false

## Over the player when close, over the middle of the house when far enough up to
## see all of it.
func _from_above(at: Vector3, delta: float) -> void:
	var k := smoothstep(0.0, 1.0, _over)
	var house := Vector3(Tuning.ROOM_W / 2.0, at.y, Tuning.ROOM_H / 2.0)
	var want := at.lerp(house, smoothstep(ZOOM_RANGE.x + 6.0, ZOOM_RANGE.y, ZOOM))
	_above = want if _above == Vector3.INF or _above.distance_to(want) > 14.0 else _above.lerp(want, 1.0 - exp(-9.0 * delta))
	var tilt := deg_to_rad(16.0)
	var pos := _above + Vector3(0, cos(tilt), sin(tilt)) * ZOOM
	var turn := Quaternion(Vector3.RIGHT, -PI / 2.0 + tilt)
	global_transform = Transform3D(Basis(global_basis.get_rotation_quaternion().slerp(turn, k)), global_position.lerp(pos, k))
	fov = lerpf(fov, 50.0, k)

## Where the cursor is on this floor. On a gamepad the right stick points, or
## failing that the way you are going.
func _pointed_at(me: Player, at: Vector3) -> Vector3:
	if Binds.on_pad:
		var stick := me.input.look_stick()
		var dir := Vector3(stick.x, 0, stick.y).normalized() if stick.length() > 0.05 else me.input.facing()
		return at + dir * 8.0
	var hit: Variant = PlayerInput.mouse_on_floor(self, World.feet(at).y)
	return hit if hit != null else at + me.input.facing() * 8.0

## Where this player's eyes are, whoever or whatever they are being.
func _look_out(me: Player, delta: float) -> void:
	var head: Node = me
	var at := me.smooth_position() + Vector3(0, EYE_GHOST + sin(Time.get_ticks_msec() / 455.0) * 0.03, 0)
	var o: Possessable = null
	if me.state == Player.State.BODY:
		head = world.host_body
		at = world.host_body.smooth_position() + Vector3(0, EYE_BODY, 0)
	elif me.state == Player.State.POSSESSING:
		o = me.possessed_view()
		if o != null:
			head = o
			at = o.eye_point()
	var jump := _eye - at
	if head != _head_of:
		_head_of = head
		_eye_lag = jump if jump.length() < 5.0 else Vector3.ZERO
		_turn_left = 0.0
		if o != null and first_person():
			# Climbing into something against a wall while facing that wall: turn
			# round to look out into the room, as the thing itself does.
			var fwd := Basis(Vector3.UP, yaw) * Vector3.FORWARD
			var q := PhysicsRayQueryParameters3D.create(at, at + fwd * 1.3, 2)
			if not world.get_world_3d().direct_space_state.intersect_ray(q).is_empty():
				_turn_to(o.faces())
	elif (head == world.host_body or head == me) and jump.length() - _eye_lag.length() > 2.5 and first_person():
		# Stepped through a mirror or a painting: come out of it facing forwards.
		for p in world.objects:
			if is_instance_valid(p) and (p is ObjMirror or p is ObjPainting) and World.flat_dist(p.global_position, at) < 2.2:
				_turn_to(p.faces())
				yaw += _turn_left
				_turn_left = 0.0
	_eye_lag *= exp(-11.0 * delta)
	_eye = at + _eye_lag
	var bit := _turn_left * (1.0 - exp(-9.0 * delta))
	yaw += bit
	_turn_left -= bit

func _turn_to(out: Vector3) -> void:
	_turn_left = wrapf(atan2(-out.x, -out.z) - yaw, -PI, PI)

## Your own head would be all you saw, so this camera leaves you out. You still
## cast a shadow, and everyone else still sees you.
func _hide_self(me: Player) -> void:
	var root: Node = null
	if first_person():
		match me.state:
			Player.State.BODY: root = world.host_body.model()
			Player.State.POSSESSING: root = me.possessed_view()
			_: root = me.model()
	# A model is rebuilt when somebody else's clothes go on, so watch its first part.
	var key: Node = root.get_child(0) if root != null and root.get_child_count() > 0 else null
	if key == _hidden_key and (key != null or _hidden.is_empty()):
		return
	_hidden_key = key
	for m in _hidden:
		if is_instance_valid(m):
			(m as VisualInstance3D).layers = 1
	_hidden = []
	if root != null:
		_hidden = (root as Possessable).own_meshes() if root is Possessable else root.find_children("*", "MeshInstance3D", true, false)
		for m in _hidden:
			(m as VisualInstance3D).layers = OWN_LAYER

## Where the reticle meets the floor, or a spot well ahead if it never does.
func _aim_point(from: Vector3, base: float) -> Vector3:
	var ahead := Basis(Vector3.UP, yaw) * Vector3.FORWARD
	var dir := -global_transform.basis.z
	if dir.y < -0.02:
		var hit := global_position - dir * ((global_position.y - base) / dir.y)
		if World.plan_dist(hit, global_position) < 30.0 \
				and World.flat(hit - from).dot(ahead) > 1.0:
			return hit
	return from + ahead * 12.0

func _exit_tree() -> void:
	if follow and DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
