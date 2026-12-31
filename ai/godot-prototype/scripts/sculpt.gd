class_name Sculpt
extends RefCounted

## A small modelling kit. Everything in the manor -- furniture, people, ghosts --
## is modelled in code from bevelled boxes and lathe-turned profiles, and comes
## out as ONE mesh per prop, with one surface per material.
##
## Vertex colour carries the tint and UVs are in metres with U along the grain,
## so a whole room of different woods is still a single material.

enum { PAINT, WOOD, METAL, CLOTH, GLOW, LEAF, MARBLE, PAPER, STONE }

static var _mats := {}
var _buf := {}

static func material(kind: int) -> ShaderMaterial:
	if not _mats.has(kind):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/prop.gdshader")
		m.set_shader_parameter("kind", kind)
		_mats[kind] = m
	return _mats[kind]

class Buf:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var t := PackedVector2Array()
	var i := PackedInt32Array()

func _get_buf(kind: int) -> Buf:
	if not _buf.has(kind):
		_buf[kind] = Buf.new()
	return _buf[kind]

## Emit a triangle facing the way its vertex normals say it should.
static func _tri(b: Buf, x: int, y: int, z: int) -> void:
	var face := (b.v[y] - b.v[x]).cross(b.v[z] - b.v[x])
	if face.dot(b.n[x] + b.n[y] + b.n[z]) > 0.0:
		b.i.append(x); b.i.append(z); b.i.append(y)
	else:
		b.i.append(x); b.i.append(y); b.i.append(z)

static var _box_idx: PackedInt32Array

## Which of a box's 24 vertices make its faces, bevels and corners. Vertex
## (corner s, axis k) has index s * 3 + k; worked out once, winding included.
static func _box_template() -> PackedInt32Array:
	if not _box_idx.is_empty():
		return _box_idx
	var b := Buf.new()
	for s in 8:
		var sg := Vector3(1 if s & 1 else -1, 1 if s & 2 else -1, 1 if s & 4 else -1)
		for k in 3:
			var p := sg * 0.8
			p[k] = sg[k]
			var n := Vector3.ZERO
			n[k] = sg[k]
			b.v.append(p)
			b.n.append(n)
	for k in 3:
		var u := (k + 1) % 3
		var w := (k + 2) % 3
		for side in 2:
			var o := side << k
			var q := [o, o | 1 << u, o | 1 << u | 1 << w, o | 1 << w]
			_tri(b, q[0] * 3 + k, q[1] * 3 + k, q[2] * 3 + k)
			_tri(b, q[0] * 3 + k, q[2] * 3 + k, q[3] * 3 + k)
		# the four bevels running along axis k
		for e in 4:
			var s0: int = (e & 1) << u | (e >> 1) << w
			var s1: int = s0 | 1 << k
			_tri(b, s0 * 3 + u, s1 * 3 + u, s1 * 3 + w)
			_tri(b, s0 * 3 + u, s1 * 3 + w, s0 * 3 + w)
	for s in 8:
		_tri(b, s * 3, s * 3 + 1, s * 3 + 2)
	_box_idx = b.i
	return _box_idx

## A box with softened edges. Bevels are most of what stops primitive modelling
## from looking like primitives: they are where the highlights live.
func box(kind: int, centre: Vector3, size: Vector3, col: Color, bevel := 0.02,
		rot := Basis.IDENTITY) -> Sculpt:
	var b := _get_buf(kind)
	var base := b.v.size()
	var h := size * 0.5
	bevel = minf(bevel, minf(h.x, minf(h.y, h.z)) * 0.9)
	var lin := col.srgb_to_linear()
	var shift := Vector2(centre.x * 3.7 + centre.y * 1.9, centre.z * 2.3 + centre.y * 5.1)
	for s in 8:
		var sg := Vector3(1 if s & 1 else -1, 1 if s & 2 else -1, 1 if s & 4 else -1)
		for k in 3:
			var p := sg * (h - Vector3(bevel, bevel, bevel))
			p[k] = sg[k] * h[k]
			var n := Vector3.ZERO
			n[k] = sg[k]
			b.v.append(centre + rot * p)
			b.n.append(rot * n)
			b.c.append(lin)
			var u := (k + 1) % 3
			var w := (k + 2) % 3
			if size[w] > size[u]:
				var t := u
				u = w
				w = t
			b.t.append(Vector2(p[u], p[w]) + shift)
	for i in _box_template():
		b.i.append(base + i)
	return self

## Revolve a profile of (radius, height) points. Repeat a point to get a hard edge.
func lathe(kind: int, at: Vector3, profile: Array, col: Color, segs := 16,
		rot := Basis.IDENTITY, squash := Vector3.ONE) -> Sculpt:
	var b := _get_buf(kind)
	var lin := col.srgb_to_linear()
	var rows := profile.size()
	var base := b.v.size()
	var run := 0.0
	for r in rows:
		var p: Vector2 = profile[r]
		var prev: Vector2 = profile[maxi(r - 1, 0)]
		var next: Vector2 = profile[mini(r + 1, rows - 1)]
		var tan := Vector2.ZERO
		if not p.is_equal_approx(prev):
			tan += (p - prev).normalized()
			run += p.distance_to(prev)
		if not next.is_equal_approx(p):
			tan += (next - p).normalized()
		var nr := Vector2(tan.y, -tan.x).normalized()
		for s in segs + 1:
			var a := TAU * s / segs
			var dir := Vector3(sin(a), 0.0, cos(a))
			b.v.append(at + rot * ((dir * p.x + Vector3.UP * p.y) * squash))
			b.n.append((rot * ((dir * nr.x + Vector3.UP * nr.y) / squash)).normalized())
			b.c.append(lin)
			b.t.append(Vector2(run, a * maxf(p.x, 0.05)))
	for r in rows - 1:
		if (profile[r] as Vector2).is_equal_approx(profile[r + 1]):
			continue
		for s in segs:
			var i0 := base + r * (segs + 1) + s
			var i1 := i0 + segs + 1
			if profile[r].x > 0.0:
				_tri(b, i0, i0 + 1, i1)
			if profile[r + 1].x > 0.0:
				_tri(b, i0 + 1, i1 + 1, i1)
	return self

func ball(kind: int, centre: Vector3, radii: Vector3, col: Color, segs := 14,
		rot := Basis.IDENTITY) -> Sculpt:
	var prof: Array = []
	var rows := maxi(segs / 2, 5)
	for r in rows + 1:
		var a := PI * r / rows
		prof.append(Vector2(maxf(sin(a), 0.0) if r > 0 and r < rows else 0.0, -cos(a)))
	return lathe(kind, centre, prof, col, segs, rot, radii)

func cyl(kind: int, base: Vector3, r0: float, r1: float, h: float, col: Color,
		segs := 14, rot := Basis.IDENTITY) -> Sculpt:
	return lathe(kind, base, [Vector2(0, 0), Vector2(r0, 0), Vector2(r0, 0),
		Vector2(r1, h), Vector2(r1, h), Vector2(0, h)], col, segs, rot)

func rod(kind: int, a: Vector3, b: Vector3, r: float, col: Color, segs := 8) -> Sculpt:
	var d := b - a
	var up := d.normalized()
	var side := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.BACK).normalized()
	return cyl(kind, a, r, r, d.length(), col, segs, Basis(side, up, side.cross(up)))

## A turned leg or baluster, `h` tall.
func turned(kind: int, base: Vector3, h: float, r: float, col: Color, segs := 10) -> Sculpt:
	var p: Array = []
	for q in [[0.55, 0.0], [0.8, 0.04], [0.55, 0.09], [0.5, 0.2], [1.0, 0.42], [0.85, 0.6],
			[0.45, 0.72], [0.8, 0.78], [0.5, 0.83], [0.9, 0.9], [0.9, 1.0]]:
		p.append(Vector2(q[0] * r, q[1] * h))
	return lathe(kind, base, p, col, segs)

## A flat rectangle with UVs in metres, facing `n`.
func sheet(kind: int, origin: Vector3, u: Vector3, v: Vector3, n: Vector3, col: Color,
		uv := Vector2.ZERO) -> Sculpt:
	var b := _get_buf(kind)
	var base := b.v.size()
	var lu := u.length()
	var lv := v.length()
	for q in [[origin, 0.0, 0.0], [origin + u, lu, 0.0], [origin + u + v, lu, lv], [origin + v, 0.0, lv]]:
		b.v.append(q[0])
		b.n.append(n)
		b.c.append(col.srgb_to_linear())
		b.t.append(uv + Vector2(q[1], q[2]))
	_tri(b, base, base + 1, base + 2)
	_tri(b, base, base + 2, base + 3)
	return self

## Any four corners, in order round the edge, facing `n`.
func quad(kind: int, p: Array, n: Vector3, col: Color) -> Sculpt:
	var b := _get_buf(kind)
	var base := b.v.size()
	for q in p:
		b.v.append(q)
		b.n.append(n)
		b.c.append(col.srgb_to_linear())
		b.t.append(Vector2(q.x + q.y, q.z))
	_tri(b, base, base + 1, base + 2)
	_tri(b, base, base + 2, base + 3)
	return self

func mesh() -> ArrayMesh:
	var m := ArrayMesh.new()
	for kind in _buf:
		var b: Buf = _buf[kind]
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = b.v
		arr[Mesh.ARRAY_NORMAL] = b.n
		arr[Mesh.ARRAY_COLOR] = b.c
		arr[Mesh.ARRAY_TEX_UV] = b.t
		arr[Mesh.ARRAY_INDEX] = b.i
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		m.surface_set_material(m.get_surface_count() - 1, material(kind))
	return m

func node(parent: Node3D = null, at := Vector3.ZERO, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh()
	mi.position = at
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent != null:
		parent.add_child(mi)
	return mi
