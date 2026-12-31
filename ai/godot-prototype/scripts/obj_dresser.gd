class_name ObjDresser
extends ObjBookshelf

## Dresser -- the design notes call it a reskin of the Bookshelf, and it is: a
## finite magazine of shirts, then it falls on you.

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Dresser"
	ammo_name = "shirts"
	ammo_kind = Book.SHIRT

func verbs() -> Array:
	return ["Throw a shirt", "Topple"]

func _build_visual() -> void:
	rotation.y = yaw
	var w := radius * 1.4
	var d := radius * 0.7
	_model = Node3D.new()
	_model.position.z = d / 2.0
	add_child(_model)
	var s := Sculpt.new()
	var wood := Manor.MAHOGANY * 1.05
	var mid := -d / 2.0
	s.box(Sculpt.WOOD, Vector3(0, HEIGHT / 2, -d + 0.02), Vector3(w, HEIGHT, 0.04), wood * 0.4, 0.004)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 - 0.03), HEIGHT / 2, mid), Vector3(0.06, HEIGHT, d), wood, 0.012)
		s.turned(Sculpt.WOOD, Vector3(k * (w / 2 - 0.08), 0, -0.08), 0.12, 0.05, wood * 1.3, 8)
		# Wardrobe doors, flung wide.
		s.box(Sculpt.WOOD, Vector3(k * (w / 2 + 0.05), 1.42, 0.17), Vector3(0.04, 1.14, 0.42), wood * 1.15, 0.012, Basis(Vector3.UP, k * 0.35))
		s.ball(Sculpt.METAL, Vector3(k * (w / 2 + 0.09), 1.36, 0.34), Vector3.ONE * 0.03, Manor.BRASS, 8)
	s.box(Sculpt.WOOD, Vector3(0, HEIGHT - 0.03, mid), Vector3(w + 0.12, 0.10, d + 0.08), wood * 1.2, 0.035)
	s.box(Sculpt.WOOD, Vector3(0, 0.82, mid), Vector3(w, 0.05, d), wood * 1.2, 0.012)
	for i in 3:
		s.box(Sculpt.WOOD, Vector3(0, 0.22 + i * 0.22, -0.02), Vector3(w - 0.12, 0.19, 0.05), wood * 1.25, 0.02)
		for k in [-1.0, 1.0]:
			s.ball(Sculpt.METAL, Vector3(k * 0.24, 0.22 + i * 0.22, 0.03), Vector3.ONE * 0.028, Manor.BRASS, 8)
	s.rod(Sculpt.METAL, Vector3(-w / 2 + 0.05, 1.90, mid), Vector3(w / 2 - 0.05, 1.90, mid), 0.014, Manor.BRASS)
	# One hanging garment per throw, so the magazine can be counted.
	for i in Tuning.SHELF_MAGAZINE:
		var x := lerpf(-w / 2 + 0.13, w / 2 - 0.13, i / float(Tuning.SHELF_MAGAZINE - 1))
		var h := Sculpt.new()
		var col := Color.from_hsv(fmod(0.02 + i * 0.37, 1.0), 0.45, 0.62)
		h.box(Sculpt.CLOTH, Vector3(x, 1.42, mid + 0.06), Vector3(0.075, 0.78, 0.36), col, 0.03)
		h.box(Sculpt.CLOTH, Vector3(x, 1.68, mid + 0.06), Vector3(0.085, 0.24, 0.46), col * 1.1, 0.04)
		var mi := h.node(_model)
		_ammo.append(mi)
		_skin.append(mi)
	_skin.append(s.node(_model))
	_add_eyes(_model, Vector3(0, 1.62, 0.12), 0.17, 0.10)
	_solid = _static_box(Vector3(w, 2.0, d), 1.0)
	add_child(_solid)
