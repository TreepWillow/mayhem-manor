class_name HostBody
extends CharacterBody3D

## The single human body every ghost is fighting over. There is exactly one of
## these; `controller` swaps between players on ejection.
##
## Floating motion mode and no gravity: this is a top-down game that happens to
## be in 3D, so the body slides around one flat floor and never leaves it. The
## node origin stays at y = 0 and the collider is offset upward instead.

var world: World
var controller: Player = null

var _iframes := 0.0
var _dodge_cd := 0.0
var _dodge_blocked := false
var _dodge_active := false
var _roll_time := 0.0
var _roll_dir := Vector3.ZERO
var _hit_flash := 0.0
var _bump_cd := 0.0

var _mesh: MeshInstance3D
var _nose: MeshInstance3D
var _shield: MeshInstance3D
var _tag: Label3D
var _pivot: Node3D
var _facing := 0.0

func setup(p_world: World) -> void:
	world = p_world
	collision_layer = 1
	collision_mask = 2 | 4          # walls | breakable obstacles
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = Tuning.BODY_RADIUS
	cyl.height = Tuning.BODY_HEIGHT
	shape.shape = cyl
	shape.position.y = Tuning.BODY_HEIGHT / 2.0
	add_child(shape)

func _ready() -> void:
	_build_visual()

## The current holder's Body Role modifier, or 1.0 when nobody holds the body.
func _mod(key: String) -> float:
	return controller.body_mod(key) if controller != null else 1.0

func dodge_ready() -> bool:
	return _dodge_cd <= 0.0 and not _dodge_active

func dodge_cooldown() -> float:
	return _dodge_cd

func invulnerable() -> bool:
	return _iframes > 0.0

func _physics_process(delta: float) -> void:
	# Clients take the body's position from the snapshot instead.
	if not world.is_server:
		_update_visual(delta)
		return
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
	var move_mod := controller.body_mod("move")
	if _roll_time > 0.0:
		velocity = _roll_dir * (Tuning.ROLL_SPEED * move_mod)
	else:
		velocity = input.move_vector() * (Tuning.BODY_SPEED * move_mod)

	# move_and_slide works in real delta, so fold the time scale into velocity.
	var ts := world.time_scale_at(global_position)
	velocity *= ts
	velocity.y = 0.0
	move_and_slide()
	position.y = 0.0

	_handle_bumps()
	_update_visual(delta)

func _start_dodge(dir: Vector3) -> void:
	_dodge_active = true
	_dodge_blocked = false
	_iframes = Tuning.DODGE_IFRAMES * _mod("dodge_iframes")
	# A directional input turns the dodge into a roll.
	if dir.length_squared() > 0.01:
		_roll_dir = World.flat(dir).normalized()
		_roll_time = Tuning.ROLL_TIME

func _end_dodge() -> void:
	_dodge_active = false
	_iframes = 0.0
	# Reading the telegraph correctly keeps you in the fight; panicking does not.
	_dodge_cd = (Tuning.DODGE_CD_BLOCKED if _dodge_blocked else Tuning.DODGE_CD_MISSED) \
		* _mod("dodge_cd")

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

# ---------------------------------------------------------------------------
# Presentation
# ---------------------------------------------------------------------------

func _build_visual() -> void:
	_pivot = Node3D.new()
	add_child(_pivot)

	_mesh = Vis.cylinder(Tuning.BODY_RADIUS, Tuning.BODY_HEIGHT, Color(0.93, 0.90, 0.84))
	_mesh.position.y = Tuning.BODY_HEIGHT / 2.0
	_pivot.add_child(_mesh)

	# Which way the body is facing. The 2D build did not show this; in 3D it is
	# free and it makes a roll readable.
	_nose = Vis.box(Vector3(0.16, 0.16, 0.26), Color(0.2, 0.18, 0.22))
	_nose.position = Vector3(0.0, Tuning.BODY_HEIGHT * 0.78, Tuning.BODY_RADIUS * 0.9)
	_pivot.add_child(_nose)

	_shield = Vis.sphere(Tuning.BODY_RADIUS * 1.55, Color(1, 1, 1, 0.3), true)
	_shield.position.y = Tuning.BODY_HEIGHT / 2.0
	_shield.visible = false
	add_child(_shield)

	_tag = Vis.label("BODY", Color(1, 1, 1, 0.9), 0.85)
	_tag.position.y = Tuning.BODY_HEIGHT + 0.5
	add_child(_tag)

func _update_visual(delta: float) -> void:
	var base := Color(0.93, 0.90, 0.84)
	if controller != null:
		base = controller.color.lerp(Color.WHITE, 0.45)
	if _hit_flash > 0.0:
		base = base.lerp(Color(1, 0.25, 0.25), _hit_flash / 0.25)
	Vis.set_color(_mesh, base)

	_shield.visible = invulnerable()
	_tag.text = "BODY " + controller.label() if controller != null else "BODY"

	# Face the direction of travel; snap to the roll while rolling.
	var dir := _roll_dir if _roll_time > 0.0 else World.flat(velocity)
	if dir.length_squared() > 0.0001:
		var want := atan2(dir.x, dir.z)
		_facing = lerp_angle(_facing, want, clampf(delta * 14.0, 0.0, 1.0))
	_pivot.rotation.y = _facing
