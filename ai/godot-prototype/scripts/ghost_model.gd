class_name GhostModel
extends Node3D

## A bedsheet with ambitions. Colour says whose it is; the headgear says which
## Ghost Role they locked in.

var _sheet: MeshInstance3D
var _arms: Array[MeshInstance3D] = []
var _t := randf() * 10.0
var _drag := Vector3.ZERO

static var _mat: ShaderMaterial

func build(col: Color, role: String) -> void:
	if _mat == null:
		_mat = Manor.shader_mat("ghost")
	var s := Sculpt.new()
	s.lathe(Sculpt.PAINT, Vector3.ZERO, [Vector2(0.40, -0.44), Vector2(0.40, -0.44), Vector2(0.36, -0.25), Vector2(0.31, -0.05),
		Vector2(0.29, 0.10), Vector2(0.31, 0.22), Vector2(0.33, 0.34), Vector2(0.31, 0.46), Vector2(0.24, 0.57),
		Vector2(0.13, 0.64), Vector2(0.0, 0.66)], Color.WHITE, 30)
	_sheet = _ghostly(s, col)
	for k in [-1.0, 1.0]:
		var a := Sculpt.new()
		a.lathe(Sculpt.PAINT, Vector3.ZERO, [Vector2(0, -0.26), Vector2(0.05, -0.24), Vector2(0.075, -0.17), Vector2(0.07, -0.05), Vector2(0.05, 0.04), Vector2(0, 0.07)], Color.WHITE, 12)
		var arm := _ghostly(a, col)
		arm.position = Vector3(k * 0.31, 0.16, 0.05)
		_arms.append(arm)
	var f := Sculpt.new()
	var ink := Color(0.02, 0.02, 0.05)
	for k in [-1.0, 1.0]:
		f.ball(Sculpt.PAINT, Vector3(k * 0.115, 0.37, 0.30), Vector3(0.062, 0.088, 0.035), ink, 14)
		f.ball(Sculpt.GLOW, Vector3(k * 0.115 + 0.02, 0.405, 0.334), Vector3(0.018, 0.022, 0.008), Color.WHITE, 8)
	f.ball(Sculpt.PAINT, Vector3(0, 0.21, 0.29), Vector3(0.055, 0.062, 0.035), ink, 12)
	match role:
		"poltergeist":
			f.cyl(Sculpt.CLOTH, Vector3(0.04, 0.62, 0), 0.27, 0.27, 0.025, ink, 20, Basis(Vector3.BACK, -0.15))
			f.cyl(Sculpt.CLOTH, Vector3(0.04, 0.63, 0), 0.16, 0.18, 0.28, ink, 20, Basis(Vector3.BACK, -0.15))
			f.cyl(Sculpt.CLOTH, Vector3(0.045, 0.655, 0), 0.168, 0.17, 0.05, col, 20, Basis(Vector3.BACK, -0.15))
		"wraith":
			for k in [-1.0, 1.0]:
				f.lathe(Sculpt.PAINT, Vector3(k * 0.17, 0.52, 0.02), [Vector2(0.075, 0), Vector2(0.06, 0.1), Vector2(0.035, 0.2), Vector2(0, 0.31)], Color(0.35, 0.10, 0.10), 10, Basis(Vector3.BACK, -k * 0.5))
				f.box(Sculpt.PAINT, Vector3(k * 0.115, 0.475, 0.31), Vector3(0.14, 0.035, 0.03), ink, 0.01, Basis(Vector3.BACK, k * 0.45))
		"banshee":
			for i in 9:
				var a := PI * 0.5 + PI * (i / 8.0)
				f.lathe(Sculpt.CLOTH, Vector3(cos(a + PI / 2) * 0.27, 0.0, sin(a + PI) * 0.22 - 0.06), [Vector2(0.0, -0.22), Vector2(0.05, 0.0), Vector2(0.06, 0.3), Vector2(0.03, 0.55)], Color(0.80, 0.82, 0.90), 7)
			f.ball(Sculpt.CLOTH, Vector3(0, 0.56, -0.04), Vector3(0.29, 0.15, 0.27), Color(0.80, 0.82, 0.90), 14)
		_:
			f.lathe(Sculpt.CLOTH, Vector3(0, 0, -0.035), [Vector2(0.42, 0.02), Vector2(0.38, 0.2), Vector2(0.385, 0.4), Vector2(0.35, 0.60), Vector2(0.20, 0.78), Vector2(0.06, 0.90), Vector2(0, 0.96)], Color(0.16, 0.14, 0.24), 22, Basis(Vector3.RIGHT, -0.34), Vector3(1, 1, 0.94))
	f.node(self, Vector3.ZERO, false)
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = 0.9
	l.omni_range = 2.8
	add_child(l)

func _ghostly(s: Sculpt, col: Color) -> MeshInstance3D:
	var mi := s.node(self, Vector3.ZERO, false)
	mi.material_override = _mat
	mi.set_instance_shader_parameter("tint", Color(col.r, col.g, col.b, 0.92))
	return mi

## `vel` is the ghost's velocity in the world; the sheet trails behind it.
func animate(delta: float, vel: Vector3, facing: float) -> void:
	_t += delta
	rotation.y = lerp_angle(rotation.y, facing, 1.0 - exp(-9.0 * delta))
	var local := Basis(Vector3.UP, -rotation.y) * vel
	_drag = _drag.lerp(-local * 0.075, 1.0 - exp(-6.0 * delta))
	_sheet.set_instance_shader_parameter("drag", _drag)
	position.y = Tuning.GHOST_FLOAT - 0.15 + sin(_t * 2.2) * 0.07
	rotation.x = lerpf(rotation.x, clampf(vel.length() * 0.035, 0.0, 0.3), 1.0 - exp(-6.0 * delta))
	for i in 2:
		var k := -1.0 if i == 0 else 1.0
		_arms[i].rotation = Vector3(-0.5 - vel.length() * 0.09 + sin(_t * 3.1 + i) * 0.16, 0, k * 0.55)
