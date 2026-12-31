class_name Nav
extends RefCounted

## Pathfinding for a bot holding the body.
##
## Only the body needs it: ghosts drift through walls, so a ghost bot flies
## straight. There is one grid to a storey, in design units like the floor plan it
## is cut from, and the stairs join them.
##
## Doors are deliberately NOT solid here. A shut door opens when shoved and a
## locked one breaks after three, so to the body a door is a delay, not a wall.

const CELL := 10.0
const MARGIN := Tuning.BODY_RADIUS / Tuning.S + 1.0

var _grids: Array[AStarGrid2D] = []
var _region: Rect2i
var _world: World

func _init(world: World) -> void:
	_world = world
	_region = Rect2i(0, 0, int(Tuning.ROOM_W_DU / CELL), int(Tuning.ROOM_H_DU / CELL))
	for f in world.floors:
		var g := AStarGrid2D.new()
		g.region = _region
		g.cell_size = Vector2(CELL, CELL)
		g.offset = Vector2(CELL, CELL) / 2.0
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.update()
		_grids.append(g)
	rebuild()

## Recut the grids. Cheap enough to call whenever a bookshelf falls or breaks.
func rebuild() -> void:
	for f in _world.floors:
		_grids[f.index].fill_solid_region(_region, false)
		for r in f.solids:
			_fill(f.index, r.grow(MARGIN))
	for o in _world.objects:
		if is_instance_valid(o):
			var foot: Rect2 = o.nav_footprint()
			if foot.has_area():
				_fill(_storey(o.position), foot.grow(MARGIN))

## Mark every cell whose centre falls inside `r`.
func _fill(storey: int, r: Rect2) -> void:
	_grids[storey].fill_solid_region(_cells(r))

func _storey(p: Vector3) -> int:
	return clampi(World.storey_of(p.y), 0, _grids.size() - 1)

func _cells(r: Rect2) -> Rect2i:
	var a := Vector2i(((r.position / CELL) - Vector2(0.5, 0.5)).ceil())
	var b := Vector2i(((r.end / CELL) - Vector2(0.5, 0.5)).floor())
	return Rect2i(a, b - a + Vector2i.ONE).intersection(_region)

static func _to_cell(p: Vector3) -> Vector2i:
	return Vector2i((Vector2(p.x, p.z) / Tuning.S / CELL).floor())

func _to_world(c: Vector2i, storey: int) -> Vector3:
	var p := _grids[storey].get_point_position(c) * Tuning.S
	return Vector3(p.x, storey * Tuning.STOREY, p.y)

func is_open(p: Vector3) -> bool:
	var c := _to_cell(p)
	return _region.has_point(c) and not _grids[_storey(p)].is_point_solid(c)

## The nearest place the body can actually stand, on the same storey.
func nearest_open(p: Vector3) -> Vector3:
	var s := _storey(p)
	var c := _open_cell(_to_cell(p), s)
	return Vector3(p.x, s * Tuning.STOREY, p.z) if c == _to_cell(p) else _to_world(c, s)

func _open_cell(c: Vector2i, storey: int) -> Vector2i:
	var grid := _grids[storey]
	c = c.clamp(Vector2i.ZERO, _region.size - Vector2i.ONE)
	if not grid.is_point_solid(c):
		return c
	for ring in range(1, 20):
		var best := Vector2i(-1, -1)
		var best_d := INF
		for x in range(-ring, ring + 1):
			for y in range(-ring, ring + 1):
				if maxi(absi(x), absi(y)) != ring:
					continue
				var n := c + Vector2i(x, y)
				if _region.has_point(n) and not grid.is_point_solid(n):
					var d := Vector2(x, y).length()
					if d < best_d:
						best_d = d
						best = n
		if best.x >= 0:
			return best
	return c

## A route from `from` to `to`, preferring to go round `threats`
## ([{pos, radius, cost}]) rather than through them. Empty if there is none.
func path(from: Vector3, to: Vector3, threats: Array = []) -> PackedVector3Array:
	for g in _grids:
		g.fill_weight_scale_region(_region, 1.0)
	for t in threats:
		var r: float = t.radius / Tuning.S
		var p := Vector2(t.pos.x, t.pos.z) / Tuning.S
		_grids[_storey(t.pos)].fill_weight_scale_region(
			_cells(Rect2(p - Vector2(r, r), Vector2(r, r) * 2.0)), t.cost)
	var on := _world.stairs_under(from)
	if on == null and _storey(from) == _storey(to):
		return _leg(from, to)
	return _by_stairs(from, to, on)

func _leg(from: Vector3, to: Vector3) -> PackedVector3Array:
	var s := _storey(to)
	var out := PackedVector3Array()
	for c in _grids[s].get_id_path(_open_cell(_to_cell(from), s), _open_cell(_to_cell(to), s), true):
		out.append(_to_world(c, s))
	return out

## Which stairs to take, by the straight-line length of the whole trip, and then
## the real path for each part of it. An end is [stairs, at the top?].
func _by_stairs(from: Vector3, to: Vector3, on: Stairs) -> PackedVector3Array:
	var ends := []
	var cost := []
	var back := []
	for st in _world.stairs:
		for top in [false, true]:
			var at: Vector3 = st.head() if top else st.foot()
			ends.append([st, top, at])
			back.append(-1)
			if on != null:
				cost.append(at.distance_to(from) if st == on else INF)
			else:
				cost.append(World.plan_dist(at, from) if _storey(at) == _storey(from) else INF)
	for turn in ends.size():
		var moved := false
		for a in ends.size():
			for b in ends.size():
				var step := INF
				if ends[a][0] == ends[b][0]:
					step = ends[a][2].distance_to(ends[b][2])
				elif _storey(ends[a][2]) == _storey(ends[b][2]):
					step = World.plan_dist(ends[a][2], ends[b][2])
				if a != b and cost[a] + step < cost[b] - 0.001:
					cost[b] = cost[a] + step
					back[b] = a
					moved = true
		if not moved:
			break
	var last := -1
	var least := INF
	for i in ends.size():
		if _storey(ends[i][2]) == _storey(to) and cost[i] + World.plan_dist(ends[i][2], to) < least:
			least = cost[i] + World.plan_dist(ends[i][2], to)
			last = i
	var out := PackedVector3Array()
	if last < 0:
		return out
	var way := []
	var at := last
	while at >= 0:
		way.push_front(at)
		at = back[at]
	var here := from
	for i in way.size():
		var e: Array = ends[way[i]]
		if i == 0 and on != null:           # already part of the way along it
			out.append(from)
			var rest := on.steps().filter(func(p): return p.y > from.y + 0.1 if e[1] else p.y < from.y - 0.1)
			if not e[1]:
				rest.reverse()
			out.append_array(PackedVector3Array(rest))
			out.append(e[2])
		elif i > 0 and ends[way[i - 1]][0] == e[0]:
			var flight: Array = e[0].steps()
			if not e[1]:
				flight.reverse()
			out.append_array(PackedVector3Array(flight))
		else:
			var leg := _leg(here, e[2])
			if leg.is_empty():
				return leg
			out.append_array(leg)
		here = e[2]
	var home := _leg(here, to)
	if home.is_empty():
		return home
	out.append_array(home)
	return out

## Anywhere at all, but `near` a storey more often than not.
func random_spot(near := -1) -> Vector3:
	for i in 40:
		var s := near if near >= 0 and near < _grids.size() and randf() < 0.6 else randi() % _grids.size()
		var c := Vector2i(randi() % _region.size.x, randi() % _region.size.y)
		if not _grids[s].is_point_solid(c):
			return _to_world(c, s)
	return _world.host_body.global_position
