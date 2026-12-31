class_name BodyModel
extends Node3D

## The poor soul everyone is fighting over. Same face whoever is driving -- but
## the clothes are the driver's Body Role, and the eyes and scarf their colour.

const OUTFIT := {
	"cleric": [Color(0.10, 0.09, 0.11), Color(0.88, 0.84, 0.74), Color(0.12, 0.11, 0.13)],
	"investigator": [Color(0.58, 0.44, 0.26), Color(0.32, 0.22, 0.14), Color(0.22, 0.20, 0.20)],
	"little_girl": [Color(0.34, 0.50, 0.78), Color(0.94, 0.91, 0.86), Color(0.92, 0.88, 0.82)],
	"medium": [Color(0.40, 0.16, 0.46), Color(0.85, 0.64, 0.24), Color(0.24, 0.12, 0.30)],
	"athlete": [Color(0.86, 0.84, 0.78), Color(0.72, 0.12, 0.12), Color(0.80, 0.62, 0.48)],
	"": [Color(0.42, 0.30, 0.22), Color(0.80, 0.74, 0.62), Color(0.20, 0.18, 0.20)],
}
const SKIN := Color(0.86, 0.66, 0.52)
const SHOE := Color(0.10, 0.07, 0.06)

var _hips: Node3D
var _head: Node3D
var _legs: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tint: StandardMaterial3D
var _lamp: OmniLight3D
var _role := "?"
var _phase := 0.0
var _t := 0.0
var _roll := 0.0
var _flinch := 0.0
var _step_side := 1.0
signal stepped

func dress(role: String, col: Color) -> void:
	if _tint == null:
		_tint = StandardMaterial3D.new()
		_tint.emission_enabled = true
		_tint.roughness = 0.9
	_tint.albedo_color = col
	_tint.emission = col
	_tint.emission_energy_multiplier = 0.55
	if role == _role:
		return
	_role = role
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_legs.clear()
	_knees.clear()
	_arms.clear()
	_build(role, OUTFIT.get(role, OUTFIT[""]))

func _build(role: String, o: Array) -> void:
	var coat: Color = o[0]
	var trim: Color = o[1]
	var trousers: Color = o[2]
	var skirted := role == "little_girl" or role == "cleric" or role == "medium"
	_hips = Node3D.new()
	_hips.position.y = 0.62
	add_child(_hips)

	# --- torso ---
	var s := Sculpt.new()
	var hem := 0.33 if skirted else 0.24
	var drop := -0.34 if skirted else (-0.24 if role == "investigator" else -0.06)
	s.lathe(Sculpt.CLOTH, Vector3.ZERO, [Vector2(0, drop + 0.02), Vector2(hem, drop), Vector2(hem, drop), Vector2(0.21, 0.02), Vector2(0.185, 0.12),
		Vector2(0.215, 0.30), Vector2(0.20, 0.42), Vector2(0.10, 0.50), Vector2(0.07, 0.54)], coat, 20, Basis.IDENTITY, Vector3(1, 1, 0.78))
	s.lathe(Sculpt.CLOTH, Vector3.ZERO, [Vector2(0.205, 0.05), Vector2(0.215, 0.08), Vector2(0.205, 0.11)], trim, 20, Basis.IDENTITY, Vector3(1, 1, 0.8))
	if role == "cleric":
		for k in [-1.0, 1.0]:
			s.box(Sculpt.CLOTH, Vector3(k * 0.075, 0.12, 0.175), Vector3(0.06, 0.62, 0.02), trim, 0.006, Basis(Vector3.RIGHT, 0.08))
		s.box(Sculpt.METAL, Vector3(0, 0.27, 0.185), Vector3(0.03, 0.13, 0.015), Manor.BRASS, 0.004)
		s.box(Sculpt.METAL, Vector3(0, 0.295, 0.185), Vector3(0.085, 0.03, 0.015), Manor.BRASS, 0.004)
	elif role == "athlete":
		s.lathe(Sculpt.CLOTH, Vector3.ZERO, [Vector2(0.217, 0.24), Vector2(0.224, 0.27), Vector2(0.219, 0.31)], trim, 20, Basis.IDENTITY, Vector3(1, 1, 0.79))
	else:
		for i in 4:
			s.ball(Sculpt.METAL, Vector3(0, 0.10 + i * 0.085, 0.168), Vector3.ONE * 0.014, Manor.BRASS, 8)
	s.node(_hips)
	var scarf := Sculpt.new()
	scarf.lathe(Sculpt.PAINT, Vector3(0, 0.46, 0), [Vector2(0.10, 0.0), Vector2(0.145, 0.0), Vector2(0.16, 0.035), Vector2(0.145, 0.07), Vector2(0.10, 0.075)], Color.WHITE, 16)
	scarf.box(Sculpt.PAINT, Vector3(0.05, 0.36, -0.17), Vector3(0.09, 0.30, 0.03), Color.WHITE, 0.01, Basis(Vector3.RIGHT, 0.2))
	scarf.node(_hips).material_override = _tint

	# --- head ---
	_head = Node3D.new()
	_head.position.y = 0.73
	_hips.add_child(_head)
	var h := Sculpt.new()
	h.ball(Sculpt.PAINT, Vector3.ZERO, Vector3(0.215, 0.225, 0.205), SKIN, 20)
	h.ball(Sculpt.PAINT, Vector3(0, -0.10, 0.03), Vector3(0.155, 0.12, 0.15), SKIN, 14)
	h.ball(Sculpt.PAINT, Vector3(0, -0.025, 0.215), Vector3(0.034, 0.042, 0.04), SKIN * 0.95, 10)
	for k in [-1.0, 1.0]:
		h.ball(Sculpt.PAINT, Vector3(k * 0.21, -0.01, 0), Vector3(0.03, 0.05, 0.035), SKIN * 0.95, 8)
		h.ball(Sculpt.PAINT, Vector3(k * 0.08, 0.035, 0.172), Vector3(0.056, 0.064, 0.036), Color(0.95, 0.94, 0.90), 14)
		h.box(Sculpt.PAINT, Vector3(k * 0.085, 0.125, 0.19), Vector3(0.09, 0.022, 0.025), Color(0.20, 0.12, 0.08), 0.008, Basis(Vector3.BACK, -k * 0.28))
	h.ball(Sculpt.PAINT, Vector3(0, -0.115, 0.168), Vector3(0.045, 0.02, 0.02), Color(0.32, 0.08, 0.08), 10)
	_hair_and_hat(h, role, coat, trim)
	h.node(_head)
	var eyes := Sculpt.new()
	for k in [-1.0, 1.0]:
		eyes.ball(Sculpt.PAINT, Vector3(k * 0.076, 0.033, 0.203), Vector3(0.024, 0.030, 0.012), Color.WHITE, 10)
	eyes.node(_head, Vector3.ZERO, false).material_override = _glow_like(_tint)

	# --- limbs ---
	for k in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(k * 0.095, 0.02, 0)
		_hips.add_child(leg)
		var t := Sculpt.new()
		t.lathe(Sculpt.CLOTH, Vector3(0, -0.30, 0), [Vector2(0, -0.02), Vector2(0.062, 0), Vector2(0.075, 0.15), Vector2(0.09, 0.30), Vector2(0, 0.34)], trousers, 12)
		t.node(leg)
		var knee := Node3D.new()
		knee.position.y = -0.29
		leg.add_child(knee)
		var shin := Sculpt.new()
		shin.lathe(Sculpt.CLOTH, Vector3(0, -0.27, 0), [Vector2(0.05, 0), Vector2(0.055, 0.1), Vector2(0.066, 0.24), Vector2(0, 0.3)], trousers if role != "athlete" else SKIN, 12)
		shin.ball(Sculpt.PAINT, Vector3(0, -0.295, 0.045), Vector3(0.068, 0.05, 0.125), SHOE if role != "athlete" else trim, 12)
		shin.node(knee)
		_legs.append(leg)
		_knees.append(knee)

		var arm := Node3D.new()
		arm.position = Vector3(k * 0.225, 0.39, 0)
		_hips.add_child(arm)
		var a := Sculpt.new()
		var sleeve := coat if role != "athlete" else SKIN
		a.ball(Sculpt.CLOTH, Vector3.ZERO, Vector3(0.078, 0.078, 0.078), coat, 12)
		a.rod(Sculpt.CLOTH, Vector3.ZERO, Vector3(k * 0.05, -0.21, 0), 0.052, sleeve, 12)
		a.rod(Sculpt.CLOTH, Vector3(k * 0.05, -0.20, 0), Vector3(k * 0.05, -0.36, 0.13), 0.047, sleeve, 12)
		a.ball(Sculpt.PAINT, Vector3(k * 0.05, -0.38, 0.16), Vector3(0.055, 0.055, 0.06), SKIN, 12)
		if k > 0.0:
			_lantern(a, arm, Vector3(0.05, -0.38, 0.17))
		a.node(arm)
		_arms.append(arm)

func _glow_like(m: StandardMaterial3D) -> StandardMaterial3D:
	var g := m.duplicate() as StandardMaterial3D
	g.emission_energy_multiplier = 2.5
	return g

static func lantern(s: Sculpt, at: Vector3) -> void:
	s.rod(Sculpt.METAL, at, at + Vector3(0, -0.07, 0), 0.008, Manor.BRASS)
	s.lathe(Sculpt.METAL, at + Vector3(0, -0.11, 0), [Vector2(0.065, 0), Vector2(0.03, 0.03), Vector2(0, 0.045)], Manor.BRASS, 10)
	s.cyl(Sculpt.GLOW, at + Vector3(0, -0.23, 0), 0.042, 0.042, 0.12, Color(1.0, 0.66, 0.28), 10)
	for i in 4:
		var d := Vector3(sin(TAU * i / 4.0), 0, cos(TAU * i / 4.0)) * 0.055
		s.rod(Sculpt.METAL, at + d + Vector3(0, -0.24, 0), at + d + Vector3(0, -0.10, 0), 0.006, Manor.BRASS, 5)
	s.cyl(Sculpt.METAL, at + Vector3(0, -0.255, 0), 0.066, 0.066, 0.025, Manor.BRASS, 10)

func _lantern(s: Sculpt, arm: Node3D, at: Vector3) -> void:
	lantern(s, at)
	_lamp = OmniLight3D.new()
	_lamp.position = at + Vector3(0.1, -0.05, 0.22)
	_lamp.light_color = Color(1.0, 0.76, 0.46)
	_lamp.light_energy = 2.2
	_lamp.omni_range = 7.5
	_lamp.omni_attenuation = 1.2
	_lamp.shadow_enabled = true
	_lamp.light_cull_mask &= ~ViewHand.LAYER
	arm.add_child(_lamp)

func _hair_and_hat(h: Sculpt, role: String, coat: Color, trim: Color) -> void:
	var hair := Color(0.24, 0.14, 0.08)
	match role:
		"cleric":
			h.ball(Sculpt.CLOTH, Vector3(0, 0.05, -0.04), Vector3(0.222, 0.19, 0.20), Color(0.45, 0.43, 0.42), 16)
			h.box(Sculpt.CLOTH, Vector3(0, 0.24, -0.01), Vector3(0.27, 0.12, 0.27), coat, 0.03, Basis(Vector3.UP, PI / 4))
			h.box(Sculpt.CLOTH, Vector3(0, 0.31, -0.01), Vector3(0.24, 0.05, 0.025), coat, 0.01)
			h.box(Sculpt.CLOTH, Vector3(0, 0.31, -0.01), Vector3(0.025, 0.05, 0.24), coat, 0.01)
			h.ball(Sculpt.CLOTH, Vector3(0, 0.35, -0.01), Vector3.ONE * 0.035, trim, 8)
		"investigator":
			h.ball(Sculpt.CLOTH, Vector3(0, 0.05, -0.04), Vector3(0.222, 0.18, 0.20), hair, 16)
			h.lathe(Sculpt.CLOTH, Vector3(0, 0.15, -0.01), [Vector2(0, 0.0), Vector2(0.36, -0.015), Vector2(0.37, 0.0), Vector2(0.21, 0.02), Vector2(0.20, 0.12), Vector2(0.16, 0.18), Vector2(0, 0.155)], trim, 24, Basis(Vector3.RIGHT, 0.08), Vector3(0.95, 1, 1.05))
			h.lathe(Sculpt.CLOTH, Vector3(0, 0.15, -0.01), [Vector2(0.215, 0.022), Vector2(0.217, 0.07), Vector2(0.20, 0.075)], Color(0.08, 0.06, 0.05), 24, Basis(Vector3.RIGHT, 0.08), Vector3(0.95, 1, 1.05))
		"little_girl":
			hair = Color(0.82, 0.58, 0.24)
			h.ball(Sculpt.CLOTH, Vector3(0, 0.055, -0.035), Vector3(0.232, 0.20, 0.215), hair, 18)
			for k in [-1.0, 1.0]:
				h.lathe(Sculpt.CLOTH, Vector3(k * 0.25, -0.24, -0.05), [Vector2(0, 0), Vector2(0.05, 0.05), Vector2(0.075, 0.16), Vector2(0.04, 0.27), Vector2(0, 0.3)], hair, 10, Basis(Vector3.BACK, k * 0.18))
				h.ball(Sculpt.CLOTH, Vector3(k * 0.075, 0.27, -0.02), Vector3(0.085, 0.055, 0.03), Color(0.80, 0.10, 0.16), 10, Basis(Vector3.BACK, k * 0.35))
			h.ball(Sculpt.CLOTH, Vector3(0, 0.26, -0.02), Vector3.ONE * 0.03, Color(0.66, 0.06, 0.12), 8)
		"medium":
			for i in 5:
				h.lathe(Sculpt.CLOTH, Vector3(0, 0.07 + i * 0.045, -0.02), [Vector2(0.10, 0), Vector2(0.235 - i * 0.022, 0.0), Vector2(0.25 - i * 0.025, 0.03), Vector2(0.22 - i * 0.025, 0.06), Vector2(0, 0.065)], coat * (1.5 - 0.12 * (i % 2)), 20, Basis(Vector3.BACK, 0.1 * (-1 if i % 2 else 1)))
			h.ball(Sculpt.GLOW, Vector3(0, 0.17, 0.215), Vector3(0.032, 0.042, 0.02), Color(0.15, 0.75, 0.6), 10)
			for k in [-1.0, 1.0]:
				h.lathe(Sculpt.METAL, Vector3(k * 0.225, -0.09, 0), [Vector2(0.035, 0), Vector2(0.045, 0.008), Vector2(0.055, 0), Vector2(0.045, -0.008), Vector2(0.035, 0)], trim, 14, Basis(Vector3.BACK, PI / 2))
		"athlete":
			h.ball(Sculpt.CLOTH, Vector3(0, 0.06, -0.03), Vector3(0.226, 0.185, 0.21), Color(0.10, 0.07, 0.05), 16)
			h.lathe(Sculpt.CLOTH, Vector3(0, 0.10, 0), [Vector2(0.20, 0), Vector2(0.226, 0.0), Vector2(0.226, 0.05), Vector2(0.19, 0.05)], trim, 20)
		_:
			h.ball(Sculpt.CLOTH, Vector3(0, 0.06, -0.035), Vector3(0.228, 0.195, 0.212), hair, 16)
			for i in 5:
				h.ball(Sculpt.CLOTH, Vector3(-0.1 + i * 0.05, 0.21, 0.09), Vector3(0.045, 0.05, 0.07), hair, 8)

func flinch() -> void:
	_flinch = 1.0

## speed in m/s; `roll` runs 0..1 across a dodge roll, or is negative when not rolling.
func animate(delta: float, speed: float, roll: float, sanity: float) -> void:
	if _hips == null:
		return
	_t += delta
	_flinch = move_toward(_flinch, 0.0, delta * 3.5)
	var run := clampf(speed / (Tuning.BODY_SPEED * Tuning.MOVE_SPEED), 0.0, 1.3)
	_phase += delta * speed * 2.05
	var sw := sin(_phase)
	if signf(sw) != _step_side and run > 0.25 and roll < 0.0:
		_step_side = signf(sw)
		stepped.emit()
	# The nearer to being thrown out, the more they shake.
	var fear := clampf(1.0 - sanity / 35.0, 0.0, 1.0)
	var shake := sin(_t * 47.0) * 0.02 * fear
	for i in 2:
		var k := -1.0 if i == 0 else 1.0
		_legs[i].rotation.x = -sw * k * 0.85 * run
		_knees[i].rotation.x = maxf(0.0, cos(_phase) * k) * 1.25 * run + 0.06
	_arms[0].rotation = Vector3(-sw * 0.9 * run - 0.05 - _flinch * 1.6, 0, -0.10 - _flinch * 0.7)
	# The lantern arm is held out rather than swung, so the light stays useful.
	_arms[1].rotation = Vector3(-0.85 + sw * 0.13 * run + sin(_t * 1.6) * 0.03 - _flinch * 0.9, 0, 0.12 + _flinch * 0.5)
	_hips.position.y = 0.62 + absf(cos(_phase)) * 0.055 * run - 0.05 * run + sin(_t * 1.8) * 0.006
	_hips.rotation = Vector3(0.20 * run - _flinch * 0.45, sw * 0.09 * run, shake)
	_head.rotation = Vector3(-0.14 * run + _flinch * 0.3, sin(_t * 0.7) * 0.25 * (1.0 - run), sin(_t * 1.1) * 0.03 + shake * 2.0)
	if roll >= 0.0:
		# Tuck and tumble once, all the way over.
		_hips.position.y = 0.42
		_hips.rotation.x = roll * TAU
		for i in 2:
			_legs[i].rotation.x = -1.7
			_knees[i].rotation.x = 2.0
			_arms[i].rotation.x = -1.6
		_head.rotation.x = 0.7
	if _lamp != null:
		_lamp.light_energy = 2.2 + sin(_t * 11.0) * 0.12 + sin(_t * 5.3) * 0.12
