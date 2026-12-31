class_name FloorPlan
extends RefCounted

## One storey of the house: its part of the plan, and what was built from it.
##
## Storeys are stacked for real. Storey n stands Tuning.STOREY * n metres up, and
## everything on it has its origin at that height, so "on the floor" is still what
## an origin means. A house with one storey is the same thing with n = 0.

var index := 0
var base := 0.0                 # metres up
var plan := {}                  # its entry in scripts/maps.gd
var rooms: Array = []           # [{name, rect, storey, ...}]
var walls: Array[Rect2] = []
var solids: Array[Rect2] = []   # everything that blocks the body, walls included
var doorways: Array = []        # [{rect, vertical}]
var holes: Array[Rect2] = []    # in its floor, where stairs come up
var open_above: Array[Rect2] = []   # in its ceiling, where they go on

func label() -> String:
	return plan.get("floor", "")

## What is left of `r` once `cuts` are taken out of it.
static func minus(r: Rect2, cuts: Array) -> Array:
	var left: Array = [r]
	for c in cuts:
		var next: Array = []
		for q in left:
			var x: Rect2 = q.intersection(c)
			if not x.has_area():
				next.append(q)
				continue
			for part in [Rect2(q.position, Vector2(q.size.x, x.position.y - q.position.y)),
					Rect2(q.position.x, x.end.y, q.size.x, q.end.y - x.end.y),
					Rect2(q.position.x, x.position.y, x.position.x - q.position.x, x.size.y),
					Rect2(x.end.x, x.position.y, q.end.x - x.end.x, x.size.y)]:
				if part.size.x > 0.5 and part.size.y > 0.5:
					next.append(part)
		left = next
	return left
