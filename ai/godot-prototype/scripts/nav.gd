class_name Nav
extends RefCounted

## Pathfinding for a bot holding the body.
##
## Only the body needs it: ghosts drift through walls, so a ghost bot flies
## straight. The grid is in design units, like the floor plan it is cut from.
##
## Doors are deliberately NOT solid here. A shut door opens when shoved and a
## locked one breaks after three, so to the body a door is a delay, not a wall.

const CELL := 10.0
const MARGIN := Tuning.BODY_RADIUS / Tuning.S + 1.0

var _grid := AStarGrid2D.new()
var _region: Rect2i
var _world: World

func _init(world: World) -> void:
	_world = world
	_region = Rect2i(0, 0, int(Tuning.ROOM_W_DU / CELL), int(Tuning.ROOM_H_DU / CELL))
	_grid.region = _region
	_grid.cell_size = Vector2(CELL, CELL)
	_grid.offset = Vector2(CELL, CELL) / 2.0
	_grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	_grid.update()
	rebuild()

## Recut the grid. Cheap enough to call whenever a bookshelf falls or breaks.
func rebuild() -> void:
	_grid.fill_solid_region(_region, false)
	for r in _world.solid_rects:
		_fill(r.grow(MARGIN))
	for o in _world.objects:
		if is_instance_valid(o):
			var foot: Rect2 = o.nav_footprint()
			if foot.has_area():
				_fill(foot.grow(MARGIN))

## Mark every cell whose centre falls inside `r`.
func _fill(r: Rect2) -> void:
	_grid.fill_solid_region(_cells(r))

func _cells(r: Rect2) -> Rect2i:
	var a := Vector2i(((r.position / CELL) - Vector2(0.5, 0.5)).ceil())
	var b := Vector2i(((r.end / CELL) - Vector2(0.5, 0.5)).floor())
	return Rect2i(a, b - a + Vector2i.ONE).intersection(_region)

static func _to_cell(p: Vector3) -> Vector2i:
	return Vector2i((Vector2(p.x, p.z) / Tuning.S / CELL).floor())

func _to_world(c: Vector2i) -> Vector3:
	var p := _grid.get_point_position(c) * Tuning.S
	return Vector3(p.x, 0.0, p.y)

func is_open(p: Vector3) -> bool:
	var c := _to_cell(p)
	return _region.has_point(c) and not _grid.is_point_solid(c)

## The nearest place the body can actually stand.
func nearest_open(p: Vector3) -> Vector3:
	var c := _open_cell(_to_cell(p))
	return p if c == _to_cell(p) else _to_world(c)

func _open_cell(c: Vector2i) -> Vector2i:
	c = c.clamp(Vector2i.ZERO, _region.size - Vector2i.ONE)
	if not _grid.is_point_solid(c):
		return c
	for ring in range(1, 20):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var n := c + Vector2i(x, y)
				if _region.has_point(n) and not _grid.is_point_solid(n):
					var d := Vector2(x, y).length()
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return c

## A route from `from` to `to`, preferring to go round `threats`
## ([{pos, radius, cost}]) rather than through them.
func path(from: Vector3, to: Vector3, threats: Array = []) -> PackedVector3Array:
	_grid.fill_weight_scale_region(_region, 1.0)
	for t in threats:
		var r: float = t.radius / Tuning.S
		var p := Vector2(t.pos.x, t.pos.z) / Tuning.S
		_grid.fill_weight_scale_region(
			_cells(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)), t.cost)
	var out := PackedVector3Array()
	for c in _grid.get_id_path(_open_cell(_to_cell(from)), _open_cell(_to_cell(to)), true):
		out.append(_to_world(c))
	return out

func random_spot() -> Vector3:
	for i in 40:
		var c := Vector2i(randi() % _region.size.x, randi() % _region.size.y)
		if not _grid.is_point_solid(c):
			return _to_world(c)
	return _world.host_body.global_position
