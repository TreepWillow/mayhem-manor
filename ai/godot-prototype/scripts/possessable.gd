class_name Possessable
extends Node2D

## Base class for furniture a ghost can inhabit.
##
## Possession rules (ai/notes/Object System.md):
##   - one ghost per object, one object per ghost
##   - first come, first served; nobody can be pushed out
##   - contact range only
##   - cannot leave during an active attack

var world: World
var occupant: Player = null
var display_name := "Object"
var radius := 26.0

func setup(p_world: World, pos: Vector2) -> void:
	world = p_world
	position = pos
	z_index = 2

func can_possess() -> bool:
	return occupant == null

func on_possessed(p: Player) -> void:
	occupant = p

func on_released() -> void:
	occupant = null

## False while an attack is mid-swing.
func can_release() -> bool:
	return true

func primary(_aim: Vector2) -> void:
	pass

func secondary(_aim: Vector2) -> void:
	pass

## Convenience: the body, or null if there isn't one right now.
func body() -> HostBody:
	return world.host_body

func hit_body(amount: float) -> void:
	if world.host_body != null:
		world.host_body.take_damage(amount, occupant)

## Halo shown while a ghost is inside. This is the "Haunted"-tier tell: the
## body can see that something is wrong, but not who is in there.
func draw_occupied_halo() -> void:
	if occupant == null:
		return
	draw_arc(Vector2.ZERO, radius + 9.0, 0, TAU, 28,
		Color(occupant.color.r, occupant.color.g, occupant.color.b, 0.55), 2.0)

func draw_label() -> void:
	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-radius, -radius - 8.0), display_name,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1, 1, 1, 0.35))
