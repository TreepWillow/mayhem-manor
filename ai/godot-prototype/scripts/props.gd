class_name Props
extends RefCounted

## The solid furniture of the Nursery Wing and the Cellars. The Old Manor's is in
## manor.gd. Each is modelled about the middle of its footprint, `w` by `d`
## metres, standing on y = 0.

static func build(id: String, s: Sculpt, n: Node3D, w: float, d: float, m: Manor) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(id) + int(w * 100.0) + int(n.position.x * 10.0)
	match id:
		"horse": _horse(s, w)
		"school_desks": _school_desks(s, w, d, m)
		"hampers": _hampers(s, w, d, rng)
		"blocks": _blocks(s, w, d, rng)
		"dollhouse": _dollhouse(s, w, d)
		"puppets": _puppets(s, w, d)
		"workbench": _workbench(s, n, w, d, m)
		"sewing": _sewing(s, w, d, m)
		"boiler": _boiler(s, n, w, d, m)
		"coal": _heap(s, w, d, rng, Color(0.05, 0.05, 0.06), 60, 0.12)
		"crates": _crates(s, w, d, rng)
		"ice": _ice(s, w, d, rng)
		"gold": _gold(s, w, d, rng)
		"tomb": _tomb(s, n, w, d, m)
		"still": _still(s, n, w, d, m)
		"bones": _bones(s, w, d, rng)
		"wine_rack": _wine_rack(s, w, d, rng)
		_: push_error("no such furniture: " + id)

static func _legs(s: Sculpt, w: float, d: float, h: float, r: float, col: Color) -> void:
	for x in [-1.0, 1.0]:
		for z in [-1.0, 1.0]:
			s.turned(Sculpt.WOOD, Vector3(x * (w / 2 - 0.12), 0, z * (d / 2 - 0.12)), h, r, col, 8)

static func _horse(s: Sculpt, w: float) -> void:
	var coat := Color(0.72, 0.70, 0.66)
	for k in [-1.0, 1.0]:
		for i in 12:            # rockers
			var a := lerpf(-0.62, 0.62, i / 11.0)
			var b := lerpf(-0.62, 0.62, minf(i + 1, 11) / 11.0)
			if i < 11:
				s.rod(Sculpt.WOOD, Vector3(sin(a) * 2.0, 2.05 - cos(a) * 2.0, k * 0.30), Vector3(sin(b) * 2.0, 2.05 - cos(b) * 2.0, k * 0.30), 0.045, Color(0.45, 0.07, 0.08))
		for x in [-1.0, 1.0]:
			s.rod(Sculpt.PAINT, Vector3(x * 0.80, 0.20, k * 0.30), Vector3(x * 0.42, 0.95, k * 0.16), 0.065, coat)
			s.ball(Sculpt.PAINT, Vector3(x * 0.80, 0.22, k * 0.30), Vector3(0.10, 0.07, 0.08), Color(0.10, 0.08, 0.08), 10)
	s.ball(Sculpt.PAINT, Vector3(0, 1.08, 0), Vector3(0.68, 0.30, 0.27), coat, 18)
	s.ball(Sculpt.PAINT, Vector3(0.58, 1.38, 0), Vector3(0.20, 0.42, 0.15), coat, 14, Basis(Vector3.BACK, -0.5))
	s.ball(Sculpt.PAINT, Vector3(0.88, 1.66, 0), Vector3(0.30, 0.15, 0.13), coat, 14, Basis(Vector3.BACK, -0.35))
	for i in 7:
		s.ball(Sculpt.CLOTH, Vector3(0.34 + i * 0.055, 1.30 + i * 0.085, 0), Vector3(0.10, 0.09, 0.05), Color(0.16, 0.09, 0.07), 8)
	for i in 4:
		s.ball(Sculpt.CLOTH, Vector3(-0.68 - i * 0.05, 1.12 - i * 0.14, 0), Vector3(0.07, 0.13, 0.06), Color(0.16, 0.09, 0.07), 8)
	for k in [-1.0, 1.0]:
		s.ball(Sculpt.PAINT, Vector3(0.84, 1.72, k * 0.115), Vector3(0.035, 0.035, 0.02), Color(0.02, 0.02, 0.02), 8)
		s.ball(Sculpt.PAINT, Vector3(0.70, 1.84, k * 0.07), Vector3(0.04, 0.09, 0.03), coat, 8)
	s.ball(Sculpt.CLOTH, Vector3(-0.02, 1.28, 0), Vector3(0.30, 0.13, 0.28), Color(0.48, 0.06, 0.09), 14)
	s.rod(Sculpt.WOOD, Vector3(0.58, 1.44, -0.34), Vector3(0.58, 1.44, 0.34), 0.028, Manor.BRASS)

static func _school_desks(s: Sculpt, w: float, d: float, m: Manor) -> void:
	for x in 3:
		for z in 2:
			var at := Vector3((x - 1) * w / 3.0, 0, (z - 0.5) * d / 2.0 - 0.22)
			var tilt := Basis(Vector3.RIGHT, 0.20)
			s.box(Sculpt.WOOD, at + Vector3(0, 0.66, 0), Vector3(1.05, 0.18, 0.56), Manor.OAK * 0.8, 0.02)
			s.box(Sculpt.WOOD, at + Vector3(0, 0.79, 0.02), Vector3(1.10, 0.04, 0.60), Manor.OAK, 0.012, tilt)
			s.ball(Sculpt.PAINT, at + Vector3(0.40, 0.86, -0.20), Vector3(0.04, 0.03, 0.04), Color(0.03, 0.03, 0.08), 8)
			s.box(Sculpt.PAINT, at + Vector3(-0.15, 0.825, 0.04), Vector3(0.30, 0.012, 0.22), Color(0.06, 0.07, 0.08), 0.004, tilt * Basis(Vector3.UP, 0.2 * (x - 1)))
			for k in [-1.0, 1.0]:
				s.rod(Sculpt.METAL, at + Vector3(k * 0.44, 0, -0.18), at + Vector3(k * 0.44, 0.60, -0.18), 0.022, Manor.IRON)
				s.rod(Sculpt.METAL, at + Vector3(k * 0.44, 0, 0.62), at + Vector3(k * 0.44, 0.42, 0.62), 0.022, Manor.IRON)
				s.rod(Sculpt.METAL, at + Vector3(k * 0.44, 0.04, -0.18), at + Vector3(k * 0.44, 0.04, 0.62), 0.018, Manor.IRON)
			s.box(Sculpt.WOOD, at + Vector3(0, 0.44, 0.60), Vector3(1.0, 0.04, 0.26), Manor.OAK * 0.9, 0.012)

static func _hampers(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	for x in 3:
		for z in 2:
			var at := Vector3((x - 1) * w / 3.0, 0, (z - 0.5) * d / 2.0)
			var h := rng.randf_range(0.66, 0.84)
			var cane := Color(0.52, 0.38, 0.20) * rng.randf_range(0.8, 1.1)
			s.lathe(Sculpt.WOOD, at, [Vector2(0, 0.02), Vector2(0.40, 0), Vector2(0.49, h), Vector2(0.45, h), Vector2(0.42, h - 0.12), Vector2(0, h - 0.12)], cane, 14)
			for i in 6:
				var y := h * (i + 0.5) / 6.0
				var r := lerpf(0.41, 0.50, y / h)
				s.lathe(Sculpt.WOOD, at + Vector3(0, y - 0.02, 0), [Vector2(r - 0.02, 0), Vector2(r + 0.014, 0.02), Vector2(r - 0.02, 0.04)], cane * 1.25, 14)
			for i in 5:
				var a := rng.randf() * TAU
				s.ball(Sculpt.CLOTH, at + Vector3(sin(a) * 0.2, h + 0.02 + 0.04 * i, cos(a) * 0.2), Vector3(0.24, 0.10, 0.20), Color(0.74, 0.74, 0.78) * rng.randf_range(0.75, 1.05), 10, Basis(Vector3.UP, a))

static func _blocks(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	# A play table with a town on it, half of it knocked down.
	var red := Color(0.50, 0.10, 0.10)
	s.box(Sculpt.WOOD, Vector3(0, 0.62, 0), Vector3(w, 0.08, d), Manor.WHITEWASH, 0.025)
	s.box(Sculpt.WOOD, Vector3(0, 0.52, 0), Vector3(w - 0.2, 0.14, d - 0.2), red, 0.02)
	_legs(s, w, d, 0.5, 0.08, Manor.WHITEWASH)
	var cols := [red, Color(0.12, 0.26, 0.52), Color(0.70, 0.52, 0.12), Color(0.16, 0.38, 0.22), Manor.CREAM]
	for t in 11:
		var at := Vector3(rng.randf_range(-w / 2 + 0.3, w / 2 - 0.3), 0.66, rng.randf_range(-d / 2 + 0.3, d / 2 - 0.3))
		var tall := rng.randi_range(1, 5)
		for i in tall:
			s.box(Sculpt.PAINT, at + Vector3(0, 0.09 + i * 0.18, 0), Vector3.ONE * 0.175, cols[rng.randi() % 5], 0.014, Basis(Vector3.UP, rng.randf_range(-0.3, 0.3)))
		if tall > 2:
			s.lathe(Sculpt.PAINT, at + Vector3(0, tall * 0.18, 0), [Vector2(0.12, 0), Vector2(0, 0.20)], cols[rng.randi() % 5], 4)

static func _dollhouse(s: Sculpt, w: float, d: float) -> void:
	var wall := Color(0.62, 0.44, 0.44)
	s.box(Sculpt.WOOD, Vector3(0, 0.22, 0), Vector3(w, 0.44, d), Manor.WALNUT, 0.03)
	s.box(Sculpt.PAINT, Vector3(0, 0.98, 0), Vector3(w - 0.16, 1.08, d - 0.16), wall, 0.01)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.PAINT, Vector3(0, 1.80, k * (d / 4 - 0.02)), Vector3(w + 0.02, 0.05, d * 0.66), Color(0.18, 0.17, 0.24), 0.01, Basis(Vector3.RIGHT, k * 0.75))
		s.box(Sculpt.PAINT, Vector3(k * (w / 2 - 0.09), 1.68, 0), Vector3(0.03, 0.5, d * 0.42), wall, 0.01)
	s.box(Sculpt.PAINT, Vector3(w * 0.25, 2.02, 0), Vector3(0.16, 0.42, 0.16), Color(0.34, 0.14, 0.12), 0.01)
	for face in [-1.0, 1.0]:
		var z: float = face * (d / 2 - 0.075)
		for x in 4:
			for y in 2:
				var at := Vector3((x - 1.5) * w * 0.21, 0.74 + y * 0.52, z)
				var lit := (x + y * 3 + int(face)) % 3 == 0
				s.box(Sculpt.PAINT, at, Vector3(0.25, 0.33, 0.02), Manor.CREAM, 0.006)
				s.box(Sculpt.GLOW if lit else Sculpt.PAINT, at + Vector3(0, 0, face * 0.012), Vector3(0.19, 0.27, 0.012), Color(0.85, 0.55, 0.20) * 0.6 if lit else Color(0.03, 0.03, 0.05), 0.003)
		s.box(Sculpt.PAINT, Vector3(0, 0.66, z + face * 0.016), Vector3(0.22, 0.42, 0.02), Color(0.22, 0.06, 0.08), 0.006)

static func _puppets(s: Sculpt, w: float, d: float) -> void:
	# A toy theatre you could stand inside, curtain up.
	var red := Color(0.46, 0.05, 0.08)
	s.box(Sculpt.WOOD, Vector3(0, 0.36, 0), Vector3(w, 0.72, d), Manor.MAHOGANY * 0.8, 0.03)
	for i in 9:
		s.ball(Sculpt.METAL, Vector3((i - 4) * w / 9.6, 0.36, d / 2), Vector3(0.10, 0.16, 0.03), Manor.BRASS, 10)
	s.box(Sculpt.PAINT, Vector3(0, 1.60, -d / 2 + 0.06), Vector3(w - 0.1, 1.80, 0.06), Color(0.10, 0.13, 0.26), 0.01)
	s.ball(Sculpt.GLOW, Vector3(w * 0.28, 2.12, -d / 2 + 0.10), Vector3(0.18, 0.18, 0.02), Color(0.75, 0.75, 0.60) * 0.7, 16)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.METAL, Vector3(k * (w / 2 - 0.1), 1.62, d / 2 - 0.12), Vector3(0.20, 1.90, 0.20), Manor.BRASS * 0.9, 0.05)
		for f in 7:
			s.lathe(Sculpt.CLOTH, Vector3(k * (w / 2 - 0.28 - f * 0.085), 0.74, d / 2 - 0.16 + 0.03 * (f % 2)), [Vector2(0.075, 0), Vector2(0.06, 0.6), Vector2(0.05, 0.9), Vector2(0.065, 1.7)], red * (0.85 + 0.2 * (f % 2)), 8)
	s.box(Sculpt.METAL, Vector3(0, 2.56, d / 2 - 0.12), Vector3(w + 0.1, 0.24, 0.26), Manor.BRASS * 0.9, 0.06)
	for i in 11:
		s.ball(Sculpt.CLOTH, Vector3((i - 5) * w / 11.0, 2.38, d / 2 - 0.10), Vector3(w / 20.0, 0.16, 0.08), red * 1.1, 10)
	for i in 3:              # the company, hanging on their strings
		var at := Vector3((i - 1) * w * 0.22, 1.34 + 0.06 * (i % 2), 0.0)
		var col: Color = [Color(0.62, 0.50, 0.14), Color(0.16, 0.36, 0.30), Color(0.44, 0.16, 0.42)][i]
		for k in [-1.0, 1.0]:
			s.rod(Sculpt.PAINT, at + Vector3(k * 0.12, 0.1, 0), Vector3(at.x + k * 0.05, 2.5, 0), 0.004, Manor.CREAM, 4)
			s.rod(Sculpt.WOOD, at + Vector3(k * 0.08, 0.06, 0), at + Vector3(k * 0.20, -0.14, 0.05), 0.022, Manor.OAK)
			s.rod(Sculpt.WOOD, at + Vector3(k * 0.05, -0.24, 0), at + Vector3(k * 0.07, -0.52, 0.03), 0.026, Manor.OAK)
		s.lathe(Sculpt.CLOTH, at + Vector3(0, -0.28, 0), [Vector2(0.13, 0), Vector2(0.08, 0.22), Vector2(0.10, 0.38), Vector2(0.03, 0.42)], col, 12)
		s.ball(Sculpt.WOOD, at + Vector3(0, 0.24, 0), Vector3(0.09, 0.11, 0.09), Manor.OAK * 1.2, 12)
		s.lathe(Sculpt.CLOTH, at + Vector3(0, 0.31, 0), [Vector2(0.09, 0), Vector2(0, 0.20)], col * 1.3, 10)

static func _workbench(s: Sculpt, n: Node3D, w: float, d: float, m: Manor) -> void:
	# Patients: some of the dolls are in more pieces than others.
	s.box(Sculpt.WOOD, Vector3(0, 0.76, 0), Vector3(w, 0.08, d), Manor.OAK, 0.02)
	s.box(Sculpt.WOOD, Vector3(0, 0.24, 0), Vector3(w - 0.3, 0.05, d - 0.3), Manor.OAK * 0.7, 0.01)
	_legs(s, w, d, 0.74, 0.09, Manor.OAK * 0.8)
	var china := Color(0.90, 0.80, 0.74)
	for i in 5:
		var at := Vector3(-w / 2 + 0.55 + i * w / 5.6, 0.80, 0.15 * (1 if i % 2 else -1))
		s.ball(Sculpt.PAINT, at + Vector3(0, 0.13, 0), Vector3(0.13, 0.15, 0.13), china, 14)
		if i % 2 == 0:
			s.ball(Sculpt.CLOTH, at + Vector3(0, 0.18, -0.02), Vector3(0.145, 0.13, 0.14), [Color(0.5, 0.3, 0.1), Color(0.1, 0.07, 0.06), Color(0.45, 0.14, 0.07)][i / 2], 12)
		for k in [-1.0, 1.0]:
			s.ball(Sculpt.PAINT, at + Vector3(k * 0.05, 0.14, 0.115), Vector3(0.028, 0.032, 0.014), Color(0.02, 0.02, 0.03), 8)
	for i in 9:
		s.rod(Sculpt.PAINT, Vector3(-w / 2 + 0.3 + i * 0.42, 0.82, 0.55), Vector3(-w / 2 + 0.42 + i * 0.42, 0.82, 0.70), 0.028, china)
	s.box(Sculpt.PAINT, Vector3(w / 2 - 0.45, 0.90, -0.3), Vector3(0.4, 0.2, 0.3), Color(0.60, 0.58, 0.52), 0.02)
	for k in [Vector3(0.18, 0.04, 0.01), Vector3(0.04, 0.14, 0.01)]:
		s.box(Sculpt.PAINT, Vector3(w / 2 - 0.45, 0.90, -0.145), k, Color(0.60, 0.06, 0.08), 0.003)
	m._candle(s, n, Vector3(0.3, 0.80, -0.5), 0.16)

static func _sewing(s: Sculpt, w: float, d: float, m: Manor) -> void:
	s.box(Sculpt.WOOD, Vector3(0, 0.76, 0), Vector3(w, 0.07, d), Manor.WALNUT, 0.02)
	_legs(s, w, d, 0.74, 0.08, Manor.WALNUT)
	s.box(Sculpt.CLOTH, Vector3(w * 0.18, 0.81, 0), Vector3(w * 0.5, 0.03, d + 0.02), Color(0.40, 0.10, 0.22), 0.01)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.CLOTH, Vector3(w * 0.18, 0.56, k * (d / 2 + 0.01)), Vector3(w * 0.5, 0.50, 0.03), Color(0.36, 0.09, 0.20), 0.01)
	var at := Vector3(-w * 0.28, 0.80, 0)
	s.box(Sculpt.METAL, at + Vector3(0, 0.04, 0), Vector3(0.62, 0.08, 0.28), Manor.IRON, 0.02)
	s.box(Sculpt.METAL, at + Vector3(0.22, 0.24, 0), Vector3(0.13, 0.36, 0.13), Manor.IRON * 0.7, 0.03)
	s.box(Sculpt.METAL, at + Vector3(0, 0.42, 0), Vector3(0.56, 0.12, 0.12), Manor.IRON * 0.7, 0.04)
	s.box(Sculpt.METAL, at + Vector3(-0.23, 0.28, 0), Vector3(0.09, 0.24, 0.09), Manor.IRON * 0.7, 0.02)
	s.cyl(Sculpt.METAL, at + Vector3(0.36, 0.34, 0), 0.15, 0.15, 0.03, Manor.BRASS, 18, Basis(Vector3.BACK, PI / 2))
	for i in 8:
		var p := Vector3(w * (-0.02 + 0.06 * (i % 4)), 0.83, -0.4 + 0.22 * (i / 4))
		s.cyl(Sculpt.WOOD, p, 0.05, 0.05, 0.02, Manor.OAK, 10)
		s.cyl(Sculpt.CLOTH, p + Vector3(0, 0.02, 0), 0.036, 0.036, 0.10, Color.from_hsv(i * 0.13, 0.6, 0.5), 10)
	m._chair(s, Vector3(-w * 0.28, 0, d / 2 + 0.12), PI, Manor.WALNUT, Color(0.30, 0.10, 0.16))

static func _boiler(s: Sculpt, n: Node3D, w: float, d: float, m: Manor) -> void:
	var iron := Color(0.17, 0.15, 0.15)
	s.box(Sculpt.STONE, Vector3(0, 0.14, 0), Vector3(w, 0.28, d), Color(0.36, 0.18, 0.14), 0.02)
	var side := Basis(Vector3.BACK, PI / 2)
	s.lathe(Sculpt.METAL, Vector3(w / 2 - 0.15, 1.18, 0), [Vector2(0, 0), Vector2(0.55, 0.02), Vector2(0.86, 0.22), Vector2(0.88, 0.3), Vector2(0.88, w - 0.6), Vector2(0.86, w - 0.5), Vector2(0.55, w - 0.32), Vector2(0, w - 0.3)], iron, 24, side)
	for i in 4:
		var x := w / 2 - 0.55 - i * (w - 1.1) / 3.0
		s.lathe(Sculpt.METAL, Vector3(x, 1.18, 0), [Vector2(0.87, 0), Vector2(0.92, 0.01), Vector2(0.92, 0.09), Vector2(0.87, 0.1)], Manor.BRASS * 0.7, 24, side)
	for f in [-1.0, 1.0]:     # furnace doors, one each side, grinning
		s.box(Sculpt.METAL, Vector3(0, 0.82, f * 0.92), Vector3(1.10, 0.62, 0.16), iron * 1.3, 0.04)
		for i in 5:
			s.box(Sculpt.GLOW, Vector3((i - 2) * 0.18, 0.80, f * 1.005), Vector3(0.10, 0.34 - 0.05 * absf(i - 2), 0.02), Color(1.0, 0.36, 0.08) * 0.8, 0.01)
		for k in [-1.0, 1.0]:
			s.ball(Sculpt.GLOW, Vector3(k * 0.30, 1.44, f * 0.86), Vector3(0.10, 0.10, 0.05), Color(1.0, 0.55, 0.14) * 0.6, 14)
			s.lathe(Sculpt.METAL, Vector3(k * 0.30, 1.44, f * 0.80), [Vector2(0.10, 0), Vector2(0.15, 0.02), Vector2(0.15, 0.08), Vector2(0.10, 0.10)], Manor.BRASS, 16, Basis(Vector3.RIGHT, f * PI / 2))
	for x in [-0.8, 0.9]:
		s.cyl(Sculpt.METAL, Vector3(x, 1.95, 0), 0.16, 0.16, Manor.CEILING - 1.95, iron * 1.2, 14)
		s.lathe(Sculpt.METAL, Vector3(x, 2.6, 0), [Vector2(0.16, 0), Vector2(0.21, 0.01), Vector2(0.21, 0.09), Vector2(0.16, 0.10)], Manor.BRASS * 0.7, 14)
	for f in [-1.0, 1.0]:
		m._omni(Vector3(0, 0.9, f * 1.5), Color(1.0, 0.42, 0.14), 1.5, 4.5, false, true, n)

static func _heap(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator, col: Color, count: int, size: float) -> void:
	for i in count:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var at := Vector3(sin(a) * r * w * 0.46, (1.0 - r) * 0.55 + size * 0.4, cos(a) * r * d * 0.46)
		s.box(Sculpt.PAINT, at, Vector3.ONE * size * rng.randf_range(1.3, 2.6), col * rng.randf_range(0.7, 1.8), size * 0.3, Basis(Vector3(rng.randf(), 1, rng.randf()).normalized(), a))

static func _crate(s: Sculpt, at: Vector3, z: Vector3, yaw: float, wood: Color) -> void:
	var r := Basis(Vector3.UP, yaw)
	s.box(Sculpt.WOOD, at + Vector3(0, z.y / 2, 0), z * 0.96, wood * 0.75, 0.01, r)
	for f in [-1.0, 1.0]:
		for y in [0.09, 0.5, 0.91]:
			s.box(Sculpt.WOOD, at + r * Vector3(0, z.y * y, f * z.z / 2), Vector3(z.x, z.y * 0.17, 0.035), wood, 0.008, r)
			s.box(Sculpt.WOOD, at + r * Vector3(f * z.x / 2, z.y * y, 0), Vector3(0.035, z.y * 0.17, z.z), wood, 0.008, r)
		for k in [-1.0, 1.0]:
			s.box(Sculpt.WOOD, at + r * Vector3(k * z.x / 2, z.y / 2, f * z.z / 2), Vector3(0.09, z.y, 0.09), wood * 1.15, 0.012, r)

static func _crates(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var nx := maxi(2, roundi(w / 1.0))
	var nz := maxi(1, roundi(d / 0.95))
	for x in nx:
		for z in nz:
			var at := Vector3((x + 0.5 - nx / 2.0) * w / nx, 0, (z + 0.5 - nz / 2.0) * d / nz)
			var size := Vector3(w / nx * 0.92, rng.randf_range(0.70, 0.84), d / nz * 0.92)
			_crate(s, at, size, rng.randf_range(-0.05, 0.05), Manor.OAK * rng.randf_range(0.6, 0.95))
			if (x + z) % 2 == 0:
				_crate(s, at + Vector3(0, size.y, 0), Vector3(0.62, 0.5, 0.56), rng.randf_range(-0.5, 0.5), Manor.OAK * rng.randf_range(0.7, 1.0))

static func _ice(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	for x in 3:
		for z in 2:
			for y in (2 if (x + z) % 2 else 1):
				var at := Vector3((x - 1) * w / 3.0, 0.38 + y * 0.72, (z - 0.5) * d / 2.0)
				var col := Color(0.36, 0.58, 0.78) * rng.randf_range(0.85, 1.15)
				s.box(Sculpt.MARBLE, at, Vector3(w / 3.0 - 0.06, 0.70, d / 2.0 - 0.06), col, 0.05, Basis(Vector3.UP, rng.randf_range(-0.06, 0.06)))
				s.box(Sculpt.GLOW, at, Vector3(w / 3.0 - 0.052, 0.40, d / 2.0 - 0.052), Color(0.16, 0.36, 0.52) * 0.5, 0.06)
	# Something is in the middle one.
	s.ball(Sculpt.PAINT, Vector3(0, 0.80, d / 2 - 0.02), Vector3(0.12, 0.15, 0.03), Color(0.42, 0.52, 0.56), 12)
	for k in [-1.0, 1.0]:
		s.ball(Sculpt.GLOW, Vector3(k * 0.045, 0.83, d / 2 + 0.012), Vector3(0.018, 0.022, 0.006), Color(0.7, 0.9, 1.0) * 0.6, 8)
	for i in 18:
		s.ball(Sculpt.CLOTH, Vector3(rng.randf_range(-w / 2, w / 2), 0.02, (d / 2 + 0.04) * (1 if i % 2 else -1)), Vector3(0.14, 0.03, 0.10), Color(0.52, 0.44, 0.26), 7)

static func _gold(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	for x in 2:
		var at := Vector3((x - 0.5) * w / 2.0, 0, 0)
		s.box(Sculpt.WOOD, at + Vector3(0, 0.33, 0), Vector3(w / 2 - 0.16, 0.66, d - 0.16), Manor.MAHOGANY * 0.8, 0.03)
		for k in [-1.0, 0.0, 1.0]:
			s.box(Sculpt.METAL, at + Vector3(k * w * 0.18, 0.34, 0), Vector3(0.10, 0.70, d - 0.10), Manor.IRON, 0.02)
		s.box(Sculpt.METAL, at + Vector3(0, 0.50, d / 2 - 0.06), Vector3(0.18, 0.22, 0.06), Manor.BRASS, 0.02)
		s.box(Sculpt.WOOD, at + Vector3(0, 1.02, -d / 2 + 0.05), Vector3(w / 2 - 0.16, 0.72, 0.09), Manor.MAHOGANY, 0.03, Basis(Vector3.RIGHT, -0.25))
		for i in 44:
			var a := rng.randf() * TAU
			var r := sqrt(rng.randf())
			s.cyl(Sculpt.METAL, at + Vector3(sin(a) * r * w * 0.19, 0.66 + (1.0 - r) * 0.22, cos(a) * r * d * 0.34), 0.055, 0.055, 0.014, Color(1.0, 0.74, 0.24), 10, Basis(Vector3(sin(a), 0, cos(a)), rng.randf_range(-0.7, 0.7)))
		s.ball(Sculpt.GLOW, at + Vector3(0.2, 0.90, 0.1), Vector3(0.05, 0.06, 0.05), Color(0.80, 0.08, 0.14) * 0.7, 6)

static func _tomb(s: Sculpt, n: Node3D, w: float, d: float, m: Manor) -> void:
	var stone := Color(0.46, 0.50, 0.48)
	s.box(Sculpt.MARBLE, Vector3(0, 0.08, 0), Vector3(w, 0.16, d), stone * 0.7, 0.03)
	s.box(Sculpt.MARBLE, Vector3(0, 0.42, 0), Vector3(w - 0.24, 0.56, d - 0.24), stone * 0.85, 0.02)
	for i in 6:
		for f in [-1.0, 1.0]:
			s.box(Sculpt.MARBLE, Vector3((i - 2.5) * w / 6.6, 0.42, f * (d / 2 - 0.11)), Vector3(0.10, 0.54, 0.05), stone, 0.012)
	s.box(Sculpt.MARBLE, Vector3(0, 0.76, 0), Vector3(w - 0.04, 0.12, d - 0.04), stone, 0.03)
	# Its owner, in effigy, hands folded.
	s.ball(Sculpt.MARBLE, Vector3(w * 0.30, 0.90, 0), Vector3(0.24, 0.07, 0.22), stone * 0.9, 12)
	s.ball(Sculpt.MARBLE, Vector3(w * 0.30, 1.00, 0), Vector3(0.15, 0.12, 0.12), stone * 1.2, 14)
	s.ball(Sculpt.MARBLE, Vector3(w * 0.10, 0.90, 0), Vector3(0.40, 0.14, 0.24), stone * 1.1, 14)
	s.ball(Sculpt.MARBLE, Vector3(-w * 0.18, 0.88, 0), Vector3(0.62, 0.11, 0.20), stone * 1.1, 14)
	s.ball(Sculpt.MARBLE, Vector3(-w * 0.40, 0.93, 0), Vector3(0.09, 0.13, 0.15), stone * 1.1, 10)
	s.ball(Sculpt.MARBLE, Vector3(w * 0.10, 1.03, 0), Vector3(0.10, 0.05, 0.08), stone * 1.25, 10)
	for k in [-1.0, 1.0]:
		m._candle(s, n, Vector3(w * 0.44, 0.82, k * d * 0.36), 0.14)

static func _still(s: Sculpt, n: Node3D, w: float, d: float, m: Manor) -> void:
	var copper := Color(0.80, 0.40, 0.22)
	s.box(Sculpt.STONE, Vector3(0, 0.18, 0), Vector3(w, 0.36, d), Color(0.34, 0.24, 0.20), 0.03)
	s.lathe(Sculpt.METAL, Vector3(-w * 0.20, 0.36, 0), [Vector2(0.6, 0), Vector2(0.80, 0.16), Vector2(0.84, 0.56), Vector2(0.62, 0.90), Vector2(0.28, 1.06), Vector2(0.22, 1.22), Vector2(0.36, 1.42), Vector2(0.30, 1.62), Vector2(0.10, 1.76), Vector2(0, 1.78)], copper, 26)
	s.lathe(Sculpt.METAL, Vector3(-w * 0.20, 0.90, 0), [Vector2(0.84, 0), Vector2(0.87, 0.02), Vector2(0.84, 0.06)], Manor.BRASS, 26)
	var from := Vector3(-w * 0.20 + 0.1, 2.06, 0)
	for i in 12:
		var u := (i + 1) / 12.0
		var to := Vector3(lerpf(-w * 0.20 + 0.1, w * 0.30, u), 2.06 + 0.26 * sin(PI * u) - 0.5 * u, 0)
		s.rod(Sculpt.METAL, from, to, 0.07 - 0.03 * u, copper)
		from = to
	s.lathe(Sculpt.WOOD, Vector3(w * 0.30, 0.36, 0), [Vector2(0.50, 0), Vector2(0.52, 1.0), Vector2(0.47, 1.0), Vector2(0.46, 0.9), Vector2(0, 0.9)], Manor.OAK * 0.8, 18)
	for y in [0.5, 1.1]:
		s.lathe(Sculpt.METAL, Vector3(w * 0.30, y, 0), [Vector2(0.52, 0), Vector2(0.54, 0.01), Vector2(0.54, 0.07), Vector2(0.52, 0.08)], Manor.IRON, 18)
	var last := Vector3.INF
	for i in 30:
		var a := i * 0.7
		var p := Vector3(w * 0.30 + sin(a) * 0.32, 1.78 - i * 0.022, cos(a) * 0.32)
		if last != Vector3.INF:
			s.rod(Sculpt.METAL, last, p, 0.028, copper * 1.1, 6)
		last = p
	for f in [-1.0, 1.0]:
		s.box(Sculpt.GLOW, Vector3(-w * 0.20, 0.20, f * (d / 2 + 0.005)), Vector3(0.5, 0.16, 0.02), Color(1.0, 0.40, 0.10) * 0.7, 0.01)
	m._omni(Vector3(-w * 0.20, 0.7, d / 2 + 0.5), Color(1.0, 0.5, 0.2), 1.0, 3.5, false, true, n)

static func _bones(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var bone := Color(0.74, 0.69, 0.56)
	for i in 46:
		var a := rng.randf() * TAU
		var r := sqrt(rng.randf())
		var at := Vector3(sin(a) * r * w * 0.42, (1.0 - r) * 0.34 + 0.05, cos(a) * r * d * 0.42)
		var dir := Vector3(rng.randf_range(-1, 1), rng.randf_range(-0.3, 0.3), rng.randf_range(-1, 1)).normalized() * 0.20
		var c := bone * rng.randf_range(0.7, 1.05)
		s.rod(Sculpt.PAINT, at - dir, at + dir, 0.022, c, 6)
		for k in [-1.0, 1.0]:
			s.ball(Sculpt.PAINT, at + dir * k, Vector3(0.04, 0.034, 0.04), c, 7)
	for i in 9:
		var a := TAU * i / 9.0
		var up := i % 3 == 0
		var at := Vector3(sin(a) * w * (0.10 if up else 0.32), 0.50 if up else 0.24, cos(a) * d * (0.10 if up else 0.32))
		var r := Basis(Vector3.UP, a)
		s.ball(Sculpt.PAINT, at, Vector3(0.13, 0.14, 0.15), bone, 14)
		s.box(Sculpt.PAINT, at + r * Vector3(0, -0.12, 0.07), Vector3(0.13, 0.08, 0.10), bone * 0.95, 0.02, r)
		for k in [-1.0, 1.0]:
			s.ball(Sculpt.PAINT, at + r * Vector3(k * 0.05, -0.01, 0.128), Vector3(0.036, 0.040, 0.03), Color(0.03, 0.02, 0.02), 8)

static func _wine_rack(s: Sculpt, w: float, d: float, rng: RandomNumberGenerator) -> void:
	var h := 2.05
	var wood := Manor.WALNUT * 0.8
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.05), h / 2, 0), Vector3(0.10, h, d), wood, 0.015)
	for i in 6:
		s.box(Sculpt.WOOD, Vector3(0, 0.08 + i * (h - 0.12) / 5.0, 0), Vector3(w, 0.05, d), wood * 1.2, 0.01)
	var cols := int((w - 0.2) / 0.19)
	for y in 5:
		for x in cols:
			if rng.randf() < 0.14:
				continue            # somebody has been at it
			var at := Vector3(-w / 2 + 0.2 + x * (w - 0.4) / (cols - 1), 0.19 + y * (h - 0.12) / 5.0, 0)
			var f := 1.0 if (x + y) % 2 else -1.0
			var glass := [Color(0.06, 0.13, 0.07), Color(0.14, 0.05, 0.06), Color(0.12, 0.09, 0.04)][rng.randi() % 3] as Color
			s.cyl(Sculpt.MARBLE, at + Vector3(0, 0, -f * d * 0.40), 0.072, 0.072, d * 0.62, glass, 9, Basis(Vector3.RIGHT, f * PI / 2))
			s.cyl(Sculpt.MARBLE, at + Vector3(0, 0, f * d * 0.22), 0.030, 0.026, d * 0.30, glass, 7, Basis(Vector3.RIGHT, f * PI / 2))
			s.ball(Sculpt.PAINT, at + Vector3(0, 0, f * d * 0.52), Vector3(0.032, 0.032, 0.02), Color(0.42, 0.06, 0.08) if x % 3 else Color(0.70, 0.56, 0.20), 7)
