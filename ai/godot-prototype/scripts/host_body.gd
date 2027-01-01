class_name HostBody
extends CharacterBody3D

## The single human body every ghost is fighting over. There is exactly one of
## these; `controller` swaps between players on ejection.
##
## Floating motion mode and no gravity: this is a top-down game that happens to
## be in 3D, so the body slides around a flat floor and never leaves it but by the
## stairs. The node origin is at its feet and the collider is offset upward.

var world: World
var controller: Player = null

var _iframes := 0.0
var _dodge_cd := 0.0
var _dodge_blocked := false
var _dodge_active := false
var _roll_time := 0.0
var _roll_dir := Vector3.ZERO
var _bump_cd := 0.0

## Client only: the host says the body is mid-dodge.
var net_safe := false

var _model: BodyModel
var _ring: MeshInstance3D
var _shield: MeshInstance3D
var _tag: Label3D
var _facing := 0.0
var _shown := Vector3.ZERO
var _speed := 0.0
var _seen_controller: Player = null
var _last_sanity := 0.0
var _was_safe := false
var _rolling := false
var _roll_view := 1.0
var _glow_state := -1

func setup(p_world: World) -> void:
	world = p_world
	collision_layer = 1
	collision_mask = 2 | 4 | Stairs.RAIL          # walls | breakable obstacles | banisters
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
	return _iframes > 0.0 or net_safe

func _physics_process(delta: float) -> void:
	# Clients take the body's position from the snapshot instead, unless it is them.
	if not world.is_server and not leads_itself():
		velocity = Vector3.ZERO
		return
	if world.winner != null or controller == null:
		velocity = Vector3.ZERO
		return

	var scaled := delta * world.time_scale_at(global_position)
	var input := controller.input

	_bump_cd = maxf(0.0, _bump_cd - scaled)
	if _dodge_cd > 0.0:
		_dodge_cd = maxf(0.0, _dodge_cd - scaled)

	# --- Dodge ---------------------------------------------------------------
	if dodge_ready() and controller.take_dodge():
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
		velocity = _roll_dir * (Tuning.ROLL_SPEED * Tuning.MOVE_SPEED * move_mod)
	else:
		velocity = input.move_vector() * (Tuning.BODY_SPEED * Tuning.MOVE_SPEED * move_mod)

	# move_and_slide works in real delta, so fold the time scale into velocity.
	var ts := world.time_scale_at(global_position)
	velocity *= ts
	velocity.y = 0.0
	move_and_slide()
	position = world.grounded(position)

	if world.is_server:
		_handle_bumps()
		_late_hits(delta)
	else:
		global_position = world.grounded(global_position + world.view.correction(delta / Engine.time_scale))
		world.view.moved_to(global_position)

## Client: we are the body, so it moves when we say and the host checks it.
func leads_itself() -> bool:
	return not world.is_server and controller != null and controller == world.local_player() \
		and controller.state == Player.State.BODY and world.winner == null

func apply_net(b: Array) -> void:
	if not leads_itself():
		global_position = Vector3(b[0], b[5], b[1])
		_dodge_active = false
		_iframes = 0.0
		_roll_time = 0.0
	net_safe = b[3]
	# Our own guess at a cooldown stands until the host has heard about the dodge.
	if not _dodge_active and (b[4] > 0.0 or not leads_itself() or _guess_until < NetView.now()):
		_dodge_cd = b[4]

var _guess_until := 0.0

## Host: hits on a body that is being played from somewhere else, each waiting for
## as long as that player's screen is behind this one. If they rolled in time on
## what they could see, they rolled in time.
var _late := []

func _late_hits(delta: float) -> void:
	for h in _late.duplicate():
		h[2] -= delta / Engine.time_scale
		if h[2] <= 0.0 or h[3] != controller or invulnerable():
			_late.erase(h)
			if h[3] == controller:
				_land(h[0], h[1], h[4])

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
	_guess_until = NetView.now() + 400.0

## Anything that hurts the body comes through here.
## `from` is the ghost who gets credit in the succession race.
func take_damage(amount: float, from: Player, by := "") -> void:
	if controller == null or world.winner != null or world.prep > 0.0:
		return
	if controller.net_behind > 0.02 and not invulnerable():
		_late.append([amount, from, controller.net_behind, controller, by])
		return
	_land(amount, from, by)

func _land(amount: float, from: Player, by := "") -> void:
	if invulnerable():
		_dodge_blocked = true          # a successful block, not a whiffed dodge
		world.note_block(from)
		if from != null and from.ghost_role_id == "wraith":
			from.power.stung = true
		blocked_effect()
		return
	if from != null:
		amount = from.power.sharpen(amount)
	amount *= world.crowd()
	controller.sanity -= amount
	if from != null and from != controller:
		from.damage_dealt += amount
	world.note_hit(from, amount, by)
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
	_model = BodyModel.new()
	add_child(_model)
	_model.stepped.connect(func():
		Sfx.at("step%d" % (1 + randi() % 4), _shown, -9.0, 0.12))

	_ring = Vis.ring(0.46, 0.60, Color(1, 1, 1, 0.5))
	_ring.position.y = 0.035
	_ring.set_meta("no_glow", true)
	add_child(_ring)

	_shield = Vis.sphere(0.95, Color(1, 1, 1, 0.16), true)
	_shield.material_override = Manor.shader_mat("bubble")
	_shield.position.y = 0.75
	_shield.visible = false
	_shield.set_meta("no_glow", true)
	add_child(_shield)

	_tag = Vis.tag("", Color.WHITE)
	_tag.position.y = 2.05
	add_child(_tag)
	_shown = position

## Where to draw the body, on every frame rather than every physics step.
func smooth_position() -> Vector3:
	return _shown

## 0..1..0 across a dodge: how far down a first-person view ducks.
func duck() -> float:
	return sin(clampf(_roll_view, 0.0, 1.0) * PI) * (1.0 if _rolling else 0.45)

func model() -> BodyModel:
	return _model

func pace() -> float:
	return _speed

## Everything here is worked out from state a client also has, so the host and
## every client see and hear the same thing.
func _process(delta: float) -> void:
	if _model == null or world == null:
		return
	var was := _shown
	if world.is_server or leads_itself():
		# Between physics ticks, so a fast display does not show 60 Hz steps.
		_shown = global_position + velocity * Engine.get_physics_interpolation_fraction() \
			* get_physics_process_delta_time()
		if world.winner != null:
			_shown = global_position
		elif world.floors.size() > 1:
			_shown = world.grounded(_shown)
	else:
		_shown = global_position          # smooth already: see NetView
	var step := World.flat(_shown - was)
	if _shown.distance_to(was) > 2.5 and was != Vector3.ZERO:        # through a mirror or a painting
		for at in [was, _shown]:
			Sfx.at("warp", at, 0.0, 0.0)
			Fx.ring(world, at, Color(0.75, 0.5, 1.0), 2.4, 0.5)
			Fx.burst(world, at + Vector3(0, 1.0, 0), Color(0.75, 0.5, 1.0), 40, 5.0, 0.18, 0.8, 1.0)
	if delta > 0.0 and step.length() < 3.0:
		_speed = lerpf(_speed, step.length() / delta, 1.0 - exp(-14.0 * delta))
	if world.viewer_is_body() and world.camera.first_person():
		_facing = world.camera.yaw + PI          # the lantern lights what you look at
	elif step.length() > 0.004:
		_facing = lerp_angle(_facing, atan2(step.x, step.z), 1.0 - exp(-13.0 * delta))
	var off := _shown - global_position
	_model.position = off
	_model.rotation.y = _facing
	_ring.position = off + Vector3(0, 0.035, 0)
	_shield.position = off + Vector3(0, 0.75, 0)
	_tag.position = off + Vector3(0, 2.05, 0)

	# --- a new tenant ---
	if controller != _seen_controller:
		var first := _seen_controller == null
		_seen_controller = controller
		_last_sanity = controller.sanity if controller != null else 0.0
		if controller != null:
			var col := controller.color
			_model.dress(controller.body_role_id, col)
			Vis.set_color(_ring, Color(col.r, col.g, col.b, 0.5))
			_tag.text = controller.label()
			_tag.modulate = col.lerp(Color.WHITE, 0.4)
			_glow_state = -1
			if not first:
				Sfx.at("transfer", _shown, 3.0, 0.0)
				Fx.burst(world, _shown + Vector3(0, 1, 0), col, 60, 6.0, 0.22, 0.9, 1.0)
				Fx.ring(world, _shown, col, 5.0, 0.7)
				Fx.flash(world, _shown + Vector3(0, 1.2, 0), col, 9.0, 0.5)
				world.shake(0.7, _shown)

	if controller == null:
		return
	# --- damage ---
	var lost := _last_sanity - controller.sanity
	_last_sanity = controller.sanity
	if lost > 1.5:
		_model.flinch()
		Sfx.at("hurt", _shown, 1.0)
		Fx.burst(world, _shown + Vector3(0, 1.1, 0), Color(1.0, 0.25, 0.2), 22, 4.5, 0.15)
		Fx.number(world, _shown + Vector3(randf_range(-0.2, 0.2), 1.9, 0), "-%d" % roundi(lost), Color(1.0, 0.45, 0.35))
		world.shake(0.25 + lost * 0.025, _shown)
	# --- dodge ---
	var safe := invulnerable()
	if safe and not _was_safe:
		_roll_view = 0.0
		_rolling = _speed > 1.0
		Sfx.at("dodge", _shown, -2.0)
		Fx.burst(world, _shown + Vector3(0, 0.15, 0), Color(0.75, 0.7, 0.62, 0.35), 12, 1.8, 0.5, 0.6, 0.3, true)
	_was_safe = safe
	_roll_view += delta / 0.36
	_shield.visible = safe
	_model.animate(delta, _speed, _roll_view if _rolling and _roll_view < 1.0 else -1.0, controller.sanity)

	# Ghosts can see the body anywhere on the map, so for them it glows through
	# walls in its driver's colour. Redder as it gets close to giving out.
	var v := world.viewer()
	var want := 1 if v != null and v.state != Player.State.BODY else 0
	if want != _glow_state:
		_glow_state = want
		Fx.glow_through(_model, want == 1, controller.color)
	_tag.visible = not world.viewer_is_body() and not world.attract

func blocked_effect() -> void:
	Sfx.at("block", _shown, 1.0)
	Fx.burst(world, _shown + Vector3(0, 1.0, 0), Color(0.8, 0.95, 1.0), 26, 5.0, 0.14)
	Fx.ring(world, _shown, Color(0.8, 0.95, 1.0), 2.2, 0.35)
