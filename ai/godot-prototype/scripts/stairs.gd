class_name Stairs
extends RefCounted

## A flight from one storey to the next: where it is, how high each step of it
## stands, and what the body may not walk through on the way. scripts/manor.gd
## draws it.

const RAIL := 16                # collision layer: stops people, not cameras or attacks
const SLAB := 8                 # the ramp itself and the floors between storeys
const LANDING := 30.0           # design units clear of each end

var from := 0                   # the storey it leaves
var rect: Rect2                 # design units
var up: Vector2                 # the way you climb: +X is east, +Y is south
var length := 0.0               # design units

func _init(d: Dictionary) -> void:
	from = d.from
	rect = d.rect
	up = {"N": Vector2.UP, "S": Vector2.DOWN, "E": Vector2.RIGHT, "W": Vector2.LEFT}[d.up]
	length = absf(rect.size.dot(up))

func width() -> float:
	return absf(rect.size.dot(up.orthogonal()))

## The middle of the bottom step or the top one, `out` design units clear of it.
func _end(top: bool, out: float) -> Vector3:
	var p := rect.get_center() + up * (length / 2.0 + out) * (1.0 if top else -1.0)
	return Vector3(p.x * Tuning.S, (from + int(top)) * Tuning.STOREY, p.y * Tuning.S)

func foot(out := LANDING) -> Vector3:
	return _end(false, out)

func head(out := LANDING) -> Vector3:
	return _end(true, out)

func covers(p: Vector3) -> bool:
	return rect.has_point(Vector2(p.x, p.z) / Tuning.S)

## How high the stairs are under `p`, which must be on them.
func height(p: Vector3) -> float:
	var q := (Vector2(p.x, p.z) / Tuning.S - rect.get_center()).dot(up)
	return (from + clampf(q / length + 0.5, 0.0, 1.0)) * Tuning.STOREY

## Points up the middle, close enough together to walk between.
func steps() -> Array:
	var out := [foot()]
	for i in 6:
		out.append(foot(0.0).lerp(head(0.0), i / 5.0))
	return out + [head()]

func facing() -> Basis:         # +Z climbs
	return Basis(Vector3.UP, atan2(up.x, up.y))

func build(world: World) -> void:
	var w := width() * Tuning.S
	var l := length * Tuning.S
	var h := Tuning.STOREY
	var at := foot(-length / 2.0)
	at.y = from * h
	var ramp := ConvexPolygonShape3D.new()
	var pts := PackedVector3Array()
	for x in [-w / 2, w / 2]:
		pts.append_array([Vector3(x, 0, -l / 2), Vector3(x, 0, l / 2), Vector3(x, h, l / 2)])
	ramp.points = pts
	_solid(world, at, ramp, Vector3.ZERO, SLAB)
	var side := BoxShape3D.new()
	side.size = Vector3(0.12, h + 1.0, l)
	for k in [-1.0, 1.0]:
		_solid(world, at, side, Vector3(k * (w / 2 - 0.06), side.size.y / 2, 0), RAIL)
	# Nobody walks in under the top step, or off the landing over the bottom one.
	var under := BoxShape3D.new()
	under.size = Vector3(w, h - 0.8, 0.3)
	_solid(world, at, under, Vector3(0, under.size.y / 2, l / 2 - 0.15), RAIL)
	var rail := BoxShape3D.new()
	rail.size = Vector3(w, 1.0, 0.12)
	_solid(world, at, rail, Vector3(0, h + 0.5, -l / 2 + 0.06), RAIL)

func _solid(world: World, at: Vector3, shape: Shape3D, off: Vector3, layer: int) -> void:
	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	sb.transform = Transform3D(facing(), at)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = off
	sb.add_child(cs)
	world.add_child(sb)
