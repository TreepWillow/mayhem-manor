class_name Book
extends Area3D

## Anything thrown: a book, a shirt, a plate, a knife. Dies on any wall.
##
## It flies at PROJECTILE_Y, which is deliberately low enough that a toppled
## bookshelf stops it -- in the 2D build that fell out of the flat collision
## layers for free, and in 3D it is a number that has to be chosen.

enum { BOOK, SHIRT, PLATE, KNIFE }

var world: World
var kind := BOOK
var damage := Tuning.BOOK_DAMAGE
var thrower: Player
var net_id := 0
var dir := Vector3.RIGHT
var life := Tuning.BOOK_LIFETIME

func setup(p_world: World, pos: Vector3, p_dir: Vector3, p_thrower: Player, p_kind := BOOK) -> void:
	world = p_world
	kind = p_kind
	if kind == PLATE or kind == KNIFE:
		damage = Tuning.DISH_DAMAGE
	position = pos + Vector3(0, Tuning.PROJECTILE_Y, 0)
	dir = World.flat(p_dir).normalized()
	thrower = p_thrower
	collision_layer = 0
	collision_mask = 1 | 2 | 4 | Stairs.SLAB        # body | walls | obstacles | stairs
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.15
	cs.shape = sphere
	add_child(cs)
	add_child(make_model(dir, kind))
	body_entered.connect(_on_body_entered)

static var _meshes := {}

## The thing itself, tumbling. Clients build the same one for each they are told
## of. `spin` off gives one lying still.
static func make_model(d: Vector3, what := BOOK, spin := true) -> Node3D:
	if not _meshes.has(what):
		var s := Sculpt.new()
		match what:
			BOOK:
				for k in [-1.0, 1.0]:
					s.box(Sculpt.CLOTH, Vector3(k * 0.12, 0.03, 0), Vector3(0.24, 0.02, 0.32), Color(0.55, 0.12, 0.10), 0.006, Basis(Vector3.BACK, k * 0.45))
					s.box(Sculpt.PAINT, Vector3(k * 0.11, 0.055, 0), Vector3(0.21, 0.035, 0.29), Manor.CREAM, 0.008, Basis(Vector3.BACK, k * 0.45))
			SHIRT:
				var linen := Color(0.78, 0.80, 0.86)
				s.box(Sculpt.CLOTH, Vector3.ZERO, Vector3(0.30, 0.05, 0.40), linen, 0.022)
				for k in [-1.0, 1.0]:
					s.box(Sculpt.CLOTH, Vector3(k * 0.24, 0.01, -0.10), Vector3(0.26, 0.05, 0.13), linen * 0.94, 0.022, Basis(Vector3.UP, k * 0.5))
					s.box(Sculpt.CLOTH, Vector3(k * 0.05, 0.03, -0.19), Vector3(0.10, 0.03, 0.05), linen * 1.1, 0.012, Basis(Vector3.UP, k * 0.5))
				for i in 4:
					s.ball(Sculpt.PAINT, Vector3(0, 0.028, -0.10 + i * 0.08), Vector3(0.012, 0.006, 0.012), Color(0.2, 0.2, 0.25), 6)
			PLATE:
				s.lathe(Sculpt.PAINT, Vector3.ZERO, [Vector2(0, 0.0), Vector2(0.06, 0.0), Vector2(0.10, 0.018), Vector2(0.105, 0.024), Vector2(0.065, 0.010), Vector2(0, 0.008)], Color(0.86, 0.87, 0.90), 18)
				s.lathe(Sculpt.PAINT, Vector3(0, 0.002, 0), [Vector2(0.080, 0.014), Vector2(0.088, 0.019), Vector2(0.094, 0.021)], Color(0.14, 0.24, 0.62), 18)
			_:
				s.rod(Sculpt.WOOD, Vector3(0, 0, -0.10), Vector3(0, 0, 0.0), 0.013, Manor.EBONY)
				s.box(Sculpt.METAL, Vector3(0, 0, 0.09), Vector3(0.026, 0.006, 0.18), Color(0.86, 0.88, 0.92), 0.002)
		_meshes[what] = s.mesh()
	var n: Node3D = Flap.new() if spin else Node3D.new()
	n.rotation.y = atan2(d.x, d.z)
	var mi := MeshInstance3D.new()
	mi.mesh = _meshes[what]
	mi.scale = Vector3.ONE * (1.25 if what <= SHIRT else (1.5 if spin else 1.0))
	n.add_child(mi)
	return n

class Flap:
	extends Node3D
	var _t := randf() * 6.0
	func _process(delta: float) -> void:
		_t += delta
		var m := get_child(0) as Node3D
		m.rotation = Vector3(sin(_t * 9.0) * 0.5, 0, _t * 13.0)

func _process(delta: float) -> void:
	if not world.is_server:
		return                      # clients are told where books are
	var d := delta * world.time_scale_at(global_position)
	position += dir * Tuning.BOOK_SPEED * d
	life -= d
	if life <= 0.0:
		queue_free()

func _on_body_entered(b: Node) -> void:
	if b is HostBody:
		(b as HostBody).take_damage(damage, thrower, ["Bookshelf", "Dresser", "Dishes", "Dishes"][kind])
	world.book_landed(global_position, kind)
	queue_free()
