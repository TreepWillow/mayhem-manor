class_name ViewHand
extends Node3D

## First person as the body: your own hand and the lantern in it.
##
## Built small and held close, which looks the same as full size at arm's length
## but cannot poke through a wall you are standing against.

const SCALE := 0.42
const LAYER := 1 << 18

var _role := "?"
var _t := 0.0
var _phase := 0.0
var _hold := Vector3.ZERO

func dress(role: String) -> void:
	if role == _role:
		return
	_role = role
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var o: Array = BodyModel.OUTFIT.get(role, BodyModel.OUTFIT[""])
	var sleeve: Color = o[0] if role != "athlete" else BodyModel.SKIN
	var s := Sculpt.new()
	# Forearm and cuff, coming in from the bottom right.
	s.rod(Sculpt.CLOTH, Vector3(0.035, -0.045, 0.10), Vector3(0.20, -0.34, 0.62), 0.056, sleeve, 14)
	s.rod(Sculpt.CLOTH, Vector3(0.028, -0.032, 0.075), Vector3(0.045, -0.062, 0.13), 0.064, o[1] if role != "athlete" else sleeve, 14)
	# A fist round the bail of the lantern.
	s.box(Sculpt.PAINT, Vector3(0.012, 0.004, 0.03), Vector3(0.088, 0.062, 0.088), BodyModel.SKIN, 0.026, Basis(Vector3.RIGHT, 0.35))
	for i in 4:
		var x := -0.026 + i * 0.024
		s.rod(Sculpt.PAINT, Vector3(x, 0.026, 0.0), Vector3(x, 0.012, -0.040), 0.0135, BodyModel.SKIN, 8)
		s.rod(Sculpt.PAINT, Vector3(x, 0.012, -0.040), Vector3(x, -0.026, -0.034), 0.0125, BodyModel.SKIN, 8)
	s.rod(Sculpt.PAINT, Vector3(-0.036, 0.0, 0.035), Vector3(-0.030, -0.014, -0.022), 0.0145, BodyModel.SKIN, 8)
	s.rod(Sculpt.METAL, Vector3(-0.05, -0.008, -0.016), Vector3(0.065, -0.008, -0.016), 0.007, Manor.BRASS, 6)
	for k in [-1.0, 1.0]:
		s.rod(Sculpt.METAL, Vector3(0.0075 + k * 0.0575, -0.008, -0.016), Vector3(0.0075 + k * 0.03, -0.10, -0.016), 0.006, Manor.BRASS, 6)
	BodyModel.lantern(s, Vector3(0.0075, -0.03, -0.016))
	var mi := s.node(self)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# The real lantern light is far too close to this one; it gets its own.
	mi.layers = LAYER
	var glow := OmniLight3D.new()
	glow.position = Vector3(-0.10, -0.12, 0.10)
	glow.light_color = Color(1.0, 0.72, 0.42)
	glow.light_energy = 0.10
	glow.omni_range = 0.6
	glow.light_cull_mask = LAYER
	add_child(glow)
	scale = Vector3.ONE * SCALE

## `speed` in m/s, `turn` how fast the view is turning, `dip` 0..1 through a dodge.
func animate(delta: float, speed: float, turn: Vector2, dip: float) -> void:
	_t += delta
	_phase += delta * speed * 2.05
	var run := clampf(speed / (Tuning.BODY_SPEED * Tuning.MOVE_SPEED), 0.0, 1.2)
	var want := Vector3(clampf(turn.x * 0.012, -0.05, 0.05), clampf(turn.y * 0.012, -0.05, 0.05), 0)
	_hold = _hold.lerp(want, 1.0 - exp(-10.0 * delta))
	position = (Vector3(0.40, -0.13, -0.78) + _hold
		+ Vector3(sin(_phase) * 0.018, -absf(cos(_phase)) * 0.022, 0) * run
		+ Vector3(0, sin(_t * 1.6) * 0.004 - dip * 0.12, 0)) * SCALE
	rotation = Vector3(0.05 + sin(_t * 1.3) * 0.02, 0.10, sin(_phase) * 0.05 * run + _hold.x * 2.0)
