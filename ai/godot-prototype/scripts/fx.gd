class_name Fx
extends RefCounted

## One-shot effects. Each builds its own node, plays once and frees itself.

static var _spark: ShaderMaterial
static var _puff: ShaderMaterial

static func _quad(size: float, puff: bool) -> QuadMesh:
	if _spark == null:
		_spark = Manor.shader_mat("soft")
		_puff = Manor.shader_mat("soft", {"puff": true})
	var q := QuadMesh.new()
	q.size = Vector2(size, size)
	q.material = _puff if puff else _spark
	return q

static func _off(parent: Node) -> bool:
	return parent == null or not parent.is_inside_tree() or DisplayServer.get_name() == "headless"

static func burst(parent: Node, at: Vector3, col: Color, count := 24, speed := 3.0,
		size := 0.16, life := 0.6, gravity := -3.0, puff := false) -> void:
	if _off(parent):
		return
	var p := GPUParticles3D.new()
	p.amount = count
	p.lifetime = life
	p.one_shot = true
	p.explosiveness = 0.95
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	m.emission_sphere_radius = 0.15
	m.direction = Vector3.UP
	m.spread = 100.0
	m.initial_velocity_min = speed * 0.3
	m.initial_velocity_max = speed
	m.gravity = Vector3(0, gravity, 0)
	m.damping_min = 1.0
	m.damping_max = 3.0
	m.scale_min = 0.4
	m.scale_max = 1.3
	m.color = col
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	p.draw_pass_1 = _quad(size, puff)
	p.position = at
	parent.add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)

## A cone of particles: glass, flame. `half` is degrees either side of `dir`.
static func spray(parent: Node, at: Vector3, dir: Vector3, col: Color, count: int, speed: float,
		half: float, size: float, life: float) -> void:
	if _off(parent):
		return
	burst(parent, at, col, count, speed, size, life, -2.0)
	var p := parent.get_child(parent.get_child_count() - 1) as GPUParticles3D
	var m := p.process_material as ParticleProcessMaterial
	m.direction = dir
	m.spread = half
	m.initial_velocity_min = speed * 0.5

## A ring of light running out across the floor.
static func ring(parent: Node, at: Vector3, col: Color, reach := 3.0, time := 0.5) -> void:
	if _off(parent):
		return
	var r := Vis.ring(0.86, 1.0, Color(col.r, col.g, col.b, 0.8))
	r.position = Vector3(at.x, 0.06, at.z)
	r.scale = Vector3(0.2, 0.1, 0.2)
	parent.add_child(r)
	var t := r.create_tween().set_parallel()
	t.tween_property(r, "scale", Vector3(reach, 0.1, reach), time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(r.material_override, "albedo_color:a", 0.0, time)
	t.chain().tween_callback(r.queue_free)

static func flash(parent: Node, at: Vector3, col: Color, energy := 5.0, time := 0.35) -> void:
	if _off(parent):
		return
	var l := OmniLight3D.new()
	l.light_color = col
	l.light_energy = energy
	l.omni_range = 6.0
	l.position = at
	parent.add_child(l)
	var t := l.create_tween()
	t.tween_property(l, "light_energy", 0.0, time)
	t.tween_callback(l.queue_free)

## A number floating off whoever was hit.
static func number(parent: Node, at: Vector3, text: String, col: Color) -> void:
	if _off(parent):
		return
	var l := Vis.label(text, col, 0.62)
	l.position = at
	l.font = Ui.title_font()
	parent.add_child(l)
	var t := l.create_tween().set_parallel()
	t.tween_property(l, "position:y", at.y + 0.9, 0.8).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	t.tween_property(l, "modulate:a", 0.0, 0.8).set_ease(Tween.EASE_IN)
	t.chain().tween_callback(l.queue_free)

# ---------------------------------------------------------------------------
# The glow that shows through walls
# ---------------------------------------------------------------------------

static var _xray: ShaderMaterial

## Make everything under `root` show through walls in `col`, or stop.
static func glow_through(root: Node, on: bool, col := Color.WHITE) -> void:
	if _xray == null:
		_xray = ShaderMaterial.new()
		_xray.shader = preload("res://shaders/xray.gdshader")
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if m.has_meta("no_glow"):
			continue
		(m as MeshInstance3D).material_overlay = _xray if on else null
		if on:
			(m as MeshInstance3D).set_instance_shader_parameter("xray", col)
