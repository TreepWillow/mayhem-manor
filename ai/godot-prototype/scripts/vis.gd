class_name Vis
extends RefCounted

## Small helpers for markers, rings and labels. Anything meant to look like
## something is modelled in scripts/sculpt.gd instead.

static func mat(col: Color, unshaded := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	if unshaded:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	if col.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

static func box(size: Vector3, col: Color, unshaded := false) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _wrap(mesh, col, unshaded)

static func sphere(radius: float, col: Color, unshaded := false) -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 16
	mesh.rings = 8
	return _wrap(mesh, col, unshaded)

static func cylinder(radius: float, height: float, col: Color, unshaded := false) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = 24
	return _wrap(mesh, col, unshaded)

static func cone(top_r: float, bottom_r: float, height: float, col: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top_r
	mesh.bottom_radius = bottom_r
	mesh.height = height
	mesh.radial_segments = 16
	return _wrap(mesh, col, true)

## A flat ring lying on the XZ plane. Does the job `draw_arc` did in 2D:
## occupancy halos, aura edges, and the shadow discs that tell you where a
## floating ghost actually is on the floor.
static func ring(inner: float, outer: float, col: Color) -> MeshInstance3D:
	var mesh := TorusMesh.new()
	mesh.inner_radius = inner
	mesh.outer_radius = outer
	# `rings` subdivides the circle, `ring_segments` the tube's cross-section --
	# not the other way round, which turns the ring into a diamond.
	mesh.rings = 48
	mesh.ring_segments = 6
	var mi := _wrap(mesh, col, true)
	mi.scale = Vector3(1.0, 0.08, 1.0)      # squash it flat against the floor
	return mi

## A flat disc lying on the XZ plane.
static func disc(radius: float, col: Color) -> MeshInstance3D:
	return cylinder(radius, 0.03, col, true)

## World-space text. Replaces the 2D build's `draw_string` calls.
##
## Billboarded, so it stays legible whatever CAM_TILT_DEG is set to, and
## depth-test-free so furniture never swallows its own label.
static func label(text: String, col: Color, size := 1.0) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.modulate = col
	l.font_size = 48
	l.pixel_size = 0.010 * size
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.render_priority = 2
	l.outline_size = 12
	l.outline_modulate = Color(0, 0, 0, 0.75)
	return l

## A name over somebody's head: the same size on screen however far off they are.
static func tag(text: String, col: Color) -> Label3D:
	var l := label(text, col)
	l.fixed_size = true
	l.font_size = 40
	l.outline_size = 10
	l.pixel_size = 0.00055
	return l

static func _wrap(mesh: Mesh, col: Color, unshaded: bool) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat(col, unshaded)
	if col.a < 1.0:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

## Recolour a node built by one of the factories above.
static func set_color(mi: GeometryInstance3D, col: Color) -> void:
	var m := mi.material_override as StandardMaterial3D
	if m == null:
		return
	m.albedo_color = col
	if col.a < 1.0 and m.transparency == BaseMaterial3D.TRANSPARENCY_DISABLED:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
