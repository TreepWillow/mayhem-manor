class_name Book
extends Area2D

## A thrown book. Chip damage, dies on any wall.

var world: World
var thrower: Player
var dir := Vector2.RIGHT
var life := Tuning.BOOK_LIFETIME

func setup(p_world: World, pos: Vector2, p_dir: Vector2, p_thrower: Player) -> void:
	world = p_world
	position = pos
	dir = p_dir.normalized()
	thrower = p_thrower
	z_index = 7
	collision_layer = 0
	collision_mask = 1 | 2 | 4        # body | walls | obstacles
	var cs := CollisionShape2D.new()
	var c := CircleShape2D.new()
	c.radius = 6.0
	cs.shape = c
	add_child(cs)
	body_entered.connect(_on_body_entered)

func _process(delta: float) -> void:
	var d := delta * world.time_scale_at(global_position)
	position += dir * Tuning.BOOK_SPEED * d
	life -= d
	if life <= 0.0:
		queue_free()
	queue_redraw()

func _on_body_entered(b: Node) -> void:
	if b is HostBody:
		(b as HostBody).take_damage(Tuning.BOOK_DAMAGE, thrower)
	queue_free()

func _draw() -> void:
	draw_set_transform(Vector2.ZERO, dir.angle(), Vector2.ONE)
	draw_rect(Rect2(-7, -5, 14, 10), Color(0.85, 0.78, 0.62))
	draw_rect(Rect2(-7, -5, 14, 10), Color(0.3, 0.2, 0.12), false, 1.5)
