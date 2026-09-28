class_name HostBody
extends CharacterBody2D

## The single human body every ghost is fighting over. There is exactly one of
## these; `controller` swaps between players on ejection.

var world: World
var controller: Player = null

var _iframes := 0.0
var _dodge_cd := 0.0
var _dodge_blocked := false
var _dodge_active := false
var _roll_time := 0.0
var _roll_dir := Vector2.ZERO
var _hit_flash := 0.0
var _bump_cd := 0.0

func setup(p_world: World) -> void:
	world = p_world
	z_index = 6
	collision_layer = 1
	collision_mask = 2 | 4          # walls | breakable obstacles
	var shape := CollisionShape2D.new()
	var circle := CircleShape2D.new()
	circle.radius = 16.0
	shape.shape = circle
	add_child(shape)

func dodge_ready() -> bool:
	return _dodge_cd <= 0.0 and not _dodge_active

func dodge_cooldown() -> float:
	return _dodge_cd

func invulnerable() -> bool:
	return _iframes > 0.0

func _physics_process(delta: float) -> void:
	if world.winner != null or controller == null:
		return

	var scaled := delta * world.time_scale_at(global_position)
	var input := controller.input

	_hit_flash = maxf(0.0, _hit_flash - delta)
	_bump_cd = maxf(0.0, _bump_cd - scaled)
	if _dodge_cd > 0.0:
		_dodge_cd = maxf(0.0, _dodge_cd - scaled)

	# --- Dodge ---------------------------------------------------------------
	if input.just_pressed(PlayerInput.A_CONFIRM) and dodge_ready():
		_start_dodge(input.move_vector())

	if _dodge_active:
		_iframes -= scaled
		if _iframes <= 0.0:
			_end_dodge()

	if _roll_time > 0.0:
		_roll_time -= scaled

	# --- Movement ------------------------------------------------------------
	if _roll_time > 0.0:
		velocity = _roll_dir * Tuning.ROLL_SPEED
	else:
		velocity = input.move_vector() * Tuning.BODY_SPEED

	# move_and_slide works in real delta, so fold the time scale into velocity.
	var ts := world.time_scale_at(global_position)
	velocity *= ts
	move_and_slide()

	_handle_bumps()
	queue_redraw()

func _start_dodge(dir: Vector2) -> void:
	_dodge_active = true
	_dodge_blocked = false
	_iframes = Tuning.DODGE_IFRAMES
	# A directional input turns the dodge into a roll.
	if dir.length_squared() > 0.01:
		_roll_dir = dir.normalized()
		_roll_time = Tuning.ROLL_TIME

func _end_dodge() -> void:
	_dodge_active = false
	_iframes = 0.0
	# Reading the telegraph correctly keeps you in the fight; panicking does not.
	_dodge_cd = Tuning.DODGE_CD_BLOCKED if _dodge_blocked else Tuning.DODGE_CD_MISSED

## Anything that hurts the body comes through here.
## `from` is the ghost who gets credit in the succession race.
func take_damage(amount: float, from: Player) -> void:
	if controller == null or world.winner != null:
		return
	if invulnerable():
		_dodge_blocked = true          # a successful block, not a whiffed dodge
		world.note_block(from)
		return
	controller.sanity -= amount
	if from != null and from != controller:
		from.damage_dealt += amount
	_hit_flash = 0.25
	world.note_hit(from, amount)
	if controller.sanity <= 0.0:
		controller.sanity = 0.0
		world.eject_body()

## Running into blocking furniture breaks it, given enough shoves.
func _handle_bumps() -> void:
	if _bump_cd > 0.0:
		return
	for i in get_slide_collision_count():
		var c := get_slide_collision(i)
		var col := c.get_collider()
		if col != null and col.has_method("body_bumped"):
			col.body_bumped(self)
			_bump_cd = Tuning.DOOR_BUMP_COOLDOWN
			return

func _draw() -> void:
	var base := Color(0.93, 0.90, 0.84)
	if controller != null:
		base = controller.color.lerp(Color.WHITE, 0.45)
	if _hit_flash > 0.0:
		base = base.lerp(Color(1, 0.25, 0.25), _hit_flash / 0.25)

	if invulnerable():
		draw_circle(Vector2.ZERO, 24.0, Color(1, 1, 1, 0.35))
	draw_circle(Vector2.ZERO, 16.0, base)
	draw_arc(Vector2.ZERO, 16.0, 0, TAU, 24, Color(0.1, 0.1, 0.12), 2.0)

	var font := ThemeDB.fallback_font
	if controller != null:
		draw_string(font, Vector2(-26, -24), "BODY " + controller.label(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.9))
