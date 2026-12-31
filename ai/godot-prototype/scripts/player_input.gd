class_name PlayerInput
extends RefCounted

## Per-player input, polled straight from the device.
##
## Godot's InputMap does not handle "the same action on four different gamepads"
## without a lot of duplicated actions, so the prototype reads raw device state
## and does its own edge detection instead.
##
## Everything comes out as a Vector3 on the XZ plane. Stick and key axes map
## straight through -- screen-right is +X, screen-down is +Z -- because the
## camera is oriented to preserve exactly that.

enum Device { KEYBOARD_WASD = -1, KEYBOARD_ARROWS = -2, NETWORK = -3, BOT = -4 }

const A_CONFIRM := 0   # Dodge (as body) / Possess (as ghost)
const A_PRIMARY := 1
const A_SECONDARY := 2
const A_RUN := 3
const A_COUNT := 4

var device: int
var label: String

## NETWORK only: the latest intent received from the peer that drives this
## player. Edge detection still happens here on the host, from the button mask,
## so a dropped packet costs a frame of input rather than a stuck button.
var net_move := Vector3.ZERO
var net_aim := Vector3.RIGHT
var net_buttons := 0

var _held := [false, false, false, false]
var _prev := [false, false, false, false]
var _facing := Vector3.RIGHT

func _init(p_device: int) -> void:
	device = p_device
	match device:
		Device.KEYBOARD_WASD: label = "WASD + Mouse"
		Device.KEYBOARD_ARROWS: label = "Arrows + .  /  ,  /  M"
		Device.NETWORK: label = "Remote"
		Device.BOT: label = "Bot"
		_: label = "Gamepad %d" % device

func poll() -> void:
	for i in A_COUNT:
		_prev[i] = _held[i]
	match device:
		Device.NETWORK:
			for i in A_COUNT:
				_held[i] = (net_buttons & (1 << i)) != 0
		Device.KEYBOARD_WASD:
			_held[A_CONFIRM] = Input.is_key_pressed(KEY_SPACE)
			_held[A_PRIMARY] = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
			_held[A_SECONDARY] = Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT)
			_held[A_RUN] = Input.is_key_pressed(KEY_SHIFT)
		Device.KEYBOARD_ARROWS:
			_held[A_CONFIRM] = Input.is_key_pressed(KEY_M)
			_held[A_PRIMARY] = Input.is_key_pressed(KEY_PERIOD)
			_held[A_SECONDARY] = Input.is_key_pressed(KEY_COMMA)
			_held[A_RUN] = Input.is_key_pressed(KEY_SLASH)
		_:
			_held[A_CONFIRM] = Input.is_joy_button_pressed(device, JOY_BUTTON_A)
			_held[A_PRIMARY] = Input.is_joy_button_pressed(device, JOY_BUTTON_X)
			_held[A_SECONDARY] = Input.is_joy_button_pressed(device, JOY_BUTTON_Y)
			_held[A_RUN] = Input.get_joy_axis(device, JOY_AXIS_TRIGGER_RIGHT) > 0.4

	var mv := move_vector()
	if mv.length_squared() > 0.01:
		_facing = mv.normalized()

func pressed(action: int) -> bool:
	return _held[action]

func just_pressed(action: int) -> bool:
	return _held[action] and not _prev[action]

func facing() -> Vector3:
	return _facing

## Movement intent on the floor plane. Screen-down is +Z.
func move_vector() -> Vector3:
	if device == Device.NETWORK:
		return net_move
	var v := Vector2.ZERO
	match device:
		Device.KEYBOARD_WASD:
			v.x = float(Input.is_key_pressed(KEY_D)) - float(Input.is_key_pressed(KEY_A))
			v.y = float(Input.is_key_pressed(KEY_S)) - float(Input.is_key_pressed(KEY_W))
		Device.KEYBOARD_ARROWS:
			v.x = float(Input.is_key_pressed(KEY_RIGHT)) - float(Input.is_key_pressed(KEY_LEFT))
			v.y = float(Input.is_key_pressed(KEY_DOWN)) - float(Input.is_key_pressed(KEY_UP))
		_:
			v.x = Input.get_joy_axis(device, JOY_AXIS_LEFT_X)
			v.y = Input.get_joy_axis(device, JOY_AXIS_LEFT_Y)
			if v.length() < 0.22:
				v = Vector2.ZERO
	v = v.limit_length(1.0)
	return Vector3(v.x, 0.0, v.y)

## Where this player is aiming, as a unit vector on the floor plane from
## `origin`. Mouse for P1, right stick for gamepads, movement facing for the
## second keyboard player (who has no spare axis to aim with).
##
## The mouse case raycasts through the camera onto the floor plane rather than
## reading a 2D cursor position, so it stays correct at any CAM_TILT_DEG.
func aim_dir(origin: Vector3, cam: Camera3D) -> Vector3:
	if device == Device.NETWORK:
		return net_aim
	match device:
		Device.KEYBOARD_WASD:
			var hit: Variant = _mouse_on_floor(cam)
			if hit == null:
				return _facing
			var d: Vector3 = World.flat((hit as Vector3) - origin)
			return d.normalized() if d.length_squared() > 0.0001 else _facing
		Device.KEYBOARD_ARROWS:
			return _facing
		_:
			var stick := Vector2(
				Input.get_joy_axis(device, JOY_AXIS_RIGHT_X),
				Input.get_joy_axis(device, JOY_AXIS_RIGHT_Y))
			if stick.length() <= 0.3:
				return _facing
			stick = stick.normalized()
			return Vector3(stick.x, 0.0, stick.y)

## This device's held buttons as a bitmask, for sending to the host.
func buttons_mask() -> int:
	var m := 0
	for i in A_COUNT:
		if _held[i]:
			m |= 1 << i
	return m

## Where the cursor is pointing on the floor, or null if it misses (which it
## can, since the camera is a perspective one).
static func _mouse_on_floor(cam: Camera3D) -> Variant:
	if cam == null or not cam.is_inside_tree():
		return null
	var mouse := cam.get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)
