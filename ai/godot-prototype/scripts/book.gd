class_name Book
extends Area3D

## A thrown book. Chip damage, dies on any wall.
##
## It flies at PROJECTILE_Y, which is deliberately low enough that a toppled
## bookshelf stops it -- in the 2D build that fell out of the flat collision
## layers for free, and in 3D it is a number that has to be chosen.

var world: World
var thrower: Player
var net_id := 0
var dir := Vector3.RIGHT
var life := Tuning.BOOK_LIFETIME

func setup(p_world: World, pos: Vector3, p_dir: Vector3, p_thrower: Player) -> void:
	world = p_world
	position = Vector3(pos.x, Tuning.PROJECTILE_Y, pos.z)
	dir = World.flat(p_dir).normalized()
	thrower = p_thrower
	collision_layer = 0
	collision_mask = 1 | 2 | 4        # body | walls | obstacles
	var cs := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 0.15
	cs.shape = sphere
	add_child(cs)
	add_child(make_model(dir))
	body_entered.connect(_on_body_entered)

static var _mesh: ArrayMesh

## An open book, flapping. Clients build the same one for each book they are told of.
static func make_model(d: Vector3) -> Node3D:
	if _mesh == null:
		var s := Sculpt.new()
		for k in [-1.0, 1.0]:
			s.box(Sculpt.CLOTH, Vector3(k * 0.12, 0.03, 0), Vector3(0.24, 0.02, 0.32), Color(0.55, 0.12, 0.10), 0.006, Basis(Vector3.BACK, k * 0.45))
			s.box(Sculpt.PAINT, Vector3(k * 0.11, 0.055, 0), Vector3(0.21, 0.035, 0.29), Manor.CREAM, 0.008, Basis(Vector3.BACK, k * 0.45))
		_mesh = s.mesh()
	var n := Flap.new()
	n.rotation.y = atan2(d.x, d.z)
	var mi := MeshInstance3D.new()
	mi.mesh = _mesh
	mi.scale = Vector3.ONE * 1.25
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
		(b as HostBody).take_damage(Tuning.BOOK_DAMAGE, thrower)
	world.book_landed(global_position)
	queue_free()
