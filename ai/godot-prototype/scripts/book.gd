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
	var mesh := Vis.box(Vector3(0.3, 0.1, 0.22), Color(0.85, 0.78, 0.62))
	mesh.rotation.y = atan2(dir.x, dir.z)
	add_child(mesh)
	body_entered.connect(_on_body_entered)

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
	queue_free()
