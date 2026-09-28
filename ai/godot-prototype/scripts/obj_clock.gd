class_name ObjClock
extends Possessable

## Clock -- area control, and the prototype's one deliberate technical risk.
##
## The aura slows EVERYTHING inside it: the body, other objects, projectiles,
## and other ghosts' attacks. Finding out how that interacts with projectile
## movement in week one is the reason this object is in the prototype at all.

var _aura_time := 0.0
var _aura_cd := 0.0
var _tick_cd := 0.0

func setup(p_world: World, pos: Vector2) -> void:
	super.setup(p_world, pos)
	display_name = "Clock"
	radius = 24.0

func aura_active() -> bool:
	return _aura_time > 0.0

func aura_radius() -> float:
	return Tuning.CLOCK_AURA_RADIUS

func primary(_aim: Vector2) -> void:
	if _aura_cd > 0.0 or _aura_time > 0.0:
		return
	_aura_time = Tuning.CLOCK_AURA_TIME
	_aura_cd = Tuning.CLOCK_AURA_CD

func secondary(_aim: Vector2) -> void:
	if _tick_cd > 0.0 or not aura_active():
		return
	var b := body()
	if b == null:
		return
	if global_position.distance_to(b.global_position) <= Tuning.CLOCK_AURA_RADIUS:
		hit_body(Tuning.CLOCK_TICK_DAMAGE)
		_tick_cd = Tuning.CLOCK_TICK_CD

func _process(delta: float) -> void:
	# The clock itself is deliberately NOT slowed by its own aura -- otherwise
	# it can never turn the field off again.
	if _aura_time > 0.0:
		_aura_time = maxf(0.0, _aura_time - delta)
	if _aura_cd > 0.0:
		_aura_cd = maxf(0.0, _aura_cd - delta)
	if _tick_cd > 0.0:
		_tick_cd = maxf(0.0, _tick_cd - delta)
	queue_redraw()

func _draw() -> void:
	if aura_active():
		var a: float = 0.10 + 0.05 * sin(Time.get_ticks_msec() / 220.0)
		draw_circle(Vector2.ZERO, Tuning.CLOCK_AURA_RADIUS, Color(0.55, 0.65, 1.0, a))
		draw_arc(Vector2.ZERO, Tuning.CLOCK_AURA_RADIUS, 0, TAU, 48,
			Color(0.7, 0.8, 1.0, 0.45), 2.0)

	draw_circle(Vector2.ZERO, radius, Color(0.75, 0.70, 0.55))
	draw_arc(Vector2.ZERO, radius, 0, TAU, 28, Color(0.25, 0.2, 0.14), 2.5)
	# Hands sweep faster while the field is up.
	var t := Time.get_ticks_msec() / 1000.0
	var spin := 3.0 if aura_active() else 1.0
	draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(t * spin) * (radius * 0.7),
		Color(0.2, 0.15, 0.1), 2.0)
	draw_line(Vector2.ZERO, Vector2.RIGHT.rotated(t * spin * 0.35) * (radius * 0.5),
		Color(0.2, 0.15, 0.1), 2.0)

	draw_occupied_halo()
	draw_label()
