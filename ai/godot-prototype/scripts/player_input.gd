class_name PlayerInput
extends RefCounted

## Per-player input, polled straight from the device.
##
## Godot's InputMap does not handle "the same action on four different gamepads"
## without a lot of duplicated actions, so the prototype reads raw device state
## and does its own edge detection instead. Which button is which is up to Binds.
##
## Everything comes out as a Vector3 on the XZ plane. Stick and key axes map
## straight through -- screen-right is +X, screen-down is +Z -- because the
## camera is oriented to preserve exactly that.

enum Device { KEYBOARD_WASD = -1, KEYBOARD_ARROWS = -2, NETWORK = -3, BOT = -4 }

const A_CONFIRM := 0   # Dodge (as body) / Possess (as ghost)
const A_PRIMARY := 1
const A_SECONDARY := 2
const A_RUN := 3
const A_RISE := 4      # a ghost, up through the ceiling...
const A_SINK := 5      # ...or down through the floor
const A_COUNT := 6
## The same, as scripts/binds.gd names them.
const ACTIONS := ["confirm", "primary", "secondary", "run", "rise", "sink"]

var device: int
var label: String

## NETWORK only: the latest intent received from the peer that drives this
## player. Edge detection still happens here on the host, from the button mask,
## so a dropped packet costs a frame of input rather than a stuck button.
var net_move := Vector3.ZERO
var net_aim := Vector3.RIGHT
var net_buttons := 0
var net_span := 0.0             # how far off it is pointing

## Would this player step through that mirror if they walked into it?
func wants_mirror(_m: ObjMirror) -> bool:
	return true

## Set by the camera when this player has it to themselves. Movement and aim
## are then relative to where the camera looks, and a gamepad works alongside
## the keyboard without choosing one.
var third_person := false
var look_yaw := 0.0
var look_point := Vector3.ZERO
var look_floor := Vector3.ZERO

var _held := [false, false, false, false, false, false]
var _prev := [false, false, false, false, false, false]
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
			var pad := _any_pad() if third_person else -1
			for i in A_COUNT:
				_held[i] = Binds.down("p1", ACTIONS[i]) or (pad >= 0 and Binds.down("pad", ACTIONS[i], pad))
		Device.KEYBOARD_ARROWS:
			for i in A_COUNT:
				_held[i] = Binds.down("p2", ACTIONS[i])
		_:
			for i in A_COUNT:
				_held[i] = Binds.down("pad", ACTIONS[i], device)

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
			v = Binds.move("p1")
			if third_person:
				var pad := _any_pad()
				if pad >= 0:
					var st := Vector2(Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y))
					if st.length() > 0.22:
						v += st
				v = v.limit_length(1.0)
				return Basis(Vector3.UP, look_yaw) * Vector3(v.x, 0.0, v.y)
		Device.KEYBOARD_ARROWS:
			v = Binds.move("p2")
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
	if third_person:
		var to := World.flat(look_point - origin)
		return to.normalized() if to.length_squared() > 0.01 else _facing
	match device:
		Device.KEYBOARD_WASD:
			var hit: Variant = mouse_on_floor(cam, origin.y)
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

## The spot on the floor this player is pointing at, walls or no walls.
func aim_spot(origin: Vector3, cam: Camera3D) -> Vector3:
	if device == Device.NETWORK:
		return origin + net_aim * net_span
	if third_person:
		return look_floor
	if device == Device.KEYBOARD_WASD:
		var hit: Variant = mouse_on_floor(cam, origin.y)
		if hit != null:
			return hit
	return origin + aim_dir(origin, cam) * 6.0

static func _any_pad() -> int:
	var pads := Input.get_connected_joypads()
	return pads[0] if not pads.is_empty() else -1

func look_stick() -> Vector2:
	var pad := _any_pad()
	if pad < 0:
		return Vector2.ZERO
	var v := Vector2(Input.get_joy_axis(pad, JOY_AXIS_RIGHT_X), Input.get_joy_axis(pad, JOY_AXIS_RIGHT_Y))
	return v * v.length() if v.length() > 0.15 else Vector2.ZERO

## This device's held buttons as a bitmask, for sending to the host.
func buttons_mask() -> int:
	var m := 0
	for i in A_COUNT:
		if _held[i]:
			m |= 1 << i
	return m

## Where the cursor is pointing on the floor, or null if it misses (which it
## can, since the camera is a perspective one).
static func mouse_on_floor(cam: Camera3D, height := 0.0) -> Variant:
	if cam == null or not cam.is_inside_tree():
		return null
	var mouse := cam.get_viewport().get_mouse_position()
	var from := cam.project_ray_origin(mouse)
	var dir := cam.project_ray_normal(mouse)
	return Plane(Vector3.UP, height).intersects_ray(from, dir)
