class_name Possessable
extends Node3D

## Base class for furniture a ghost can inhabit.
##
## Possession rules (ai/notes/Object System.md):
##   - one ghost per object, one object per ghost
##   - first come, first served; nobody can be pushed out
##   - contact range only
##   - cannot leave during an active attack
##
## Subclasses build their own mesh in `_build_visual()` and call
## `update_common()` from `_process` to refresh the halo and the label.

var world: World
var occupant: Player = null
## Position in the build order. Stable for the life of the match even after
## objects are destroyed, so snapshots can name one without the array index
## shifting under them.
var net_index := -1
## Client only: something is in this object, but this viewer is holding the body
## and is not allowed to know who. The "Haunted" tell from the design notes.
var net_anonymous := false
var display_name := "Object"
var radius := 26.0 * Tuning.S

var _halo: MeshInstance3D
var _label: Label3D

func setup(p_world: World, pos: Vector3) -> void:
	world = p_world
	position = World.flat(pos)

func _ready() -> void:
	_build_visual()
	# The "Haunted"-tier tell: a ring on the floor says something is wrong with
	# this object, and its colour says who -- but only once they act.
	_halo = Vis.ring(radius + 0.10, radius + 0.22, Color(1, 1, 1, 0.55))
	_halo.position.y = 0.03
	_halo.visible = false
	add_child(_halo)

	_label = Vis.label(display_name, Color(1, 1, 1, 0.45), 0.7)
	_label.position.y = label_height()
	add_child(_label)

## Overridden by subclasses to build their primitives.
func _build_visual() -> void:
	pass

## How high the name tag floats. Taller furniture pushes it up.
func label_height() -> float:
	return 0.9

func can_possess() -> bool:
	return occupant == null

func on_possessed(p: Player) -> void:
	occupant = p

func on_released() -> void:
	occupant = null

## True when the primary would fire if pressed now. Bots ask this.
func is_ready() -> bool:
	return true

## The floor this object blocks, in design units, for pathfinding. Empty means
## the body can walk through it.
func nav_footprint() -> Rect2:
	return Rect2()

## If a swing is on its way to the body right now: {key, eta, dir}. `key` is
## unique per swing, `eta` is seconds to contact. Otherwise empty. This is only
## ever what the wind-up already shows on screen.
func incoming_attack() -> Dictionary:
	return {}

static func _foot(centre: Vector3, size: Vector2) -> Rect2:
	var c := Vector2(centre.x, centre.z)
	return Rect2((c - size / 2.0) / Tuning.S, size / Tuning.S)

## False while an attack is mid-swing.
func can_release() -> bool:
	return true

func primary(_aim: Vector3) -> void:
	pass

func secondary(_aim: Vector3) -> void:
	pass

## The authoritative per-type state a client needs to draw this object.
## Occupancy is handled by World instead, because who is inside is filtered
## per client and the object does not know who is watching.
func net_state() -> Array:
	return []

func apply_net(_s: Array) -> void:
	pass

## A static collider matching a mesh of `size` centred at `height / 2`.
##
## Objects that never move can be solid; the Box deliberately is not, because it
## lunges by moving its own transform and a static body teleporting into the
## host body would shove it somewhere unpredictable.
func _static_box(size: Vector3, centre_y: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2          # same layer as the walls
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = centre_y
	sb.add_child(cs)
	return sb

func _static_cylinder(r: float, height: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = height
	cs.shape = shape
	cs.position.y = height / 2.0
	sb.add_child(cs)
	return sb

## Remove this object from the match for good.
##
## The only sanctioned way for a Possessable to leave play: it evicts its
## occupant, deregisters from the World, and only then frees the node. Calling
## queue_free() directly leaves `World.objects` holding a freed instance.
func destroy() -> void:
	if occupant != null:
		occupant.release_object()
	if world != null:
		world.forget_object(self)
	queue_free()

## Convenience: the body, or null if there isn't one right now.
func body() -> HostBody:
	return world.host_body

func hit_body(amount: float) -> void:
	if world.host_body == null:
		return
	var scaled := amount
	if occupant != null:
		scaled *= occupant.ghost_mod("damage")
	world.host_body.take_damage(scaled, occupant)

## Flat distance from this object to the body, or INF if there isn't one.
func dist_to_body() -> float:
	var b := body()
	if b == null:
		return INF
	return World.flat_dist(global_position, b.global_position)

## Somebody is in here. Everyone can tell.
func is_haunted() -> bool:
	return occupant != null or net_anonymous

## ...but only ghosts can tell who.
func occupant_known() -> bool:
	return occupant != null and not world.viewer_is_body()

## Refresh the halo and the label. `extra` carries whatever the occupant needs
## to read off the object itself -- ammo, cooldowns -- which in 2D was a second
## `draw_string` call per object.
func update_common(extra := "") -> void:
	if _halo != null:
		_halo.visible = is_haunted()
		if occupant_known():
			Vis.set_color(_halo, Color(occupant.color.r, occupant.color.g,
				occupant.color.b, 0.55))
		elif is_haunted():
			# Something is wrong with this object; the body does not get to know
			# whose colour it is.
			Vis.set_color(_halo, Color(0.85, 0.85, 0.90, 0.5))
	if _label != null:
		_label.text = display_name if extra.is_empty() else "%s  %s" % [display_name, extra]
		_label.modulate = Color(1, 1, 1, 0.75) if occupant_known() else Color(1, 1, 1, 0.45)
