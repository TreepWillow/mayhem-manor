class_name Player
extends Node3D

## A player is a single persistent identity that moves between three states.
## The node's own position is the GHOST avatar's position; while holding the
## body or possessing an object it is kept in sync with whatever the player is
## driving, so proximity checks (the succession tiebreak) always just work.
##
## The node origin stays on the floor (y = 0) in every state. The ghost mesh
## hovers above it and a ring is drawn underneath: under a top-down camera a
## floating object is ambiguous unless something marks the spot below it.

enum State { GHOST, BODY, POSSESSING }

var world: World
var index := 0
var color := Color.WHITE
var input: PlayerInput

# --- The one bar. Ghost currency and body health are the same number. -------
var sanity := Tuning.SANITY_START
var state: State = State.GHOST

# Reset every possession; decides succession.
var damage_dealt := 0.0
# Scoring stand-in for memory fragments.
var body_time := 0.0
# Body exchanges sat out, for catch-up regen.
var exchanges_sat_out := 0

var possessed: Possessable = null

var _dust: Array = []          # [{node: MeshInstance3D, t: float}]
var _dust_timer := 0.0
var _launch_vel := Vector3.ZERO
var _launch_time := 0.0

var _avatar: Node3D            # everything that should hide while not a ghost
var _hem: MeshInstance3D
var _bob := 0.0

func setup(p_world: World, p_index: int, p_input: PlayerInput) -> void:
	world = p_world
	index = p_index
	input = p_input
	color = Tuning.PLAYER_COLORS[p_index % Tuning.PLAYER_COLORS.size()]

func _ready() -> void:
	_build_avatar()

func label() -> String:
	return "P%d" % (index + 1)

func regen_rate() -> float:
	if not Tuning.CATCHUP_ENABLED:
		return Tuning.GHOST_REGEN
	return Tuning.GHOST_REGEN + Tuning.CATCHUP_PER_EXCHANGE * float(exchanges_sat_out)

func _process(delta: float) -> void:
	if world.winner != null:
		return
	input.poll()

	var scaled := delta * world.time_scale_at(global_position)

	match state:
		State.GHOST:
			_tick_ghost(scaled)
		State.BODY:
			_tick_body(scaled)
		State.POSSESSING:
			_tick_possessing(scaled)

	_age_dust(delta)
	_update_avatar(delta)

# ---------------------------------------------------------------------------
# Ghost
# ---------------------------------------------------------------------------

func _tick_ghost(delta: float) -> void:
	sanity = minf(Tuning.SANITY_MAX, sanity + regen_rate() * delta)

	var running := input.pressed(PlayerInput.A_RUN)
	var speed := Tuning.GHOST_RUN_SPEED if running else Tuning.GHOST_WALK_SPEED
	var vel := input.move_vector() * speed

	# Ejection launch decays on top of normal control.
	if _launch_time > 0.0:
		_launch_time -= delta
		vel += _launch_vel * (_launch_time / Tuning.EJECT_LAUNCH_TIME)

	# Ghosts move through walls -- no collision, just stay inside the manor.
	position += vel * delta
	position.x = clampf(position.x, Tuning.WALL, Tuning.ROOM_W - Tuning.WALL)
	position.z = clampf(position.z, Tuning.WALL, Tuning.ROOM_H - Tuning.WALL)
	position.y = 0.0

	# Running leaves dust. This is the body's only passive read on ghosts.
	if running and vel.length_squared() > 0.0001:
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = Tuning.DUST_INTERVAL
			_spawn_dust()

	if input.just_pressed(PlayerInput.A_CONFIRM):
		_try_possess()

func _try_possess() -> void:
	var best: Possessable = null
	var best_d := Tuning.POSSESS_RANGE
	for o in world.objects:
		# Belt and braces: destroy() keeps this array clean, but a freed entry
		# here would crash every possession attempt for the rest of the match.
		if not is_instance_valid(o) or not o.can_possess():
			continue
		var d := World.flat_dist(global_position, o.global_position) - o.radius
		if d < best_d:
			best_d = d
			best = o
	if best != null:
		possessed = best
		best.on_possessed(self)
		state = State.POSSESSING

# ---------------------------------------------------------------------------
# Possessing an object
# ---------------------------------------------------------------------------

func _tick_possessing(delta: float) -> void:
	sanity = minf(Tuning.SANITY_MAX, sanity + regen_rate() * delta)

	# The ghost is anchored to the furniture; keep the avatar there so the
	# proximity tiebreak measures from the object.
	if possessed != null:
		global_position = World.flat(possessed.global_position)

	if possessed == null or not is_instance_valid(possessed):
		state = State.GHOST
		possessed = null
		return

	var aim := input.aim_dir(global_position, world.camera)
	if input.just_pressed(PlayerInput.A_PRIMARY):
		possessed.primary(aim)
	if input.just_pressed(PlayerInput.A_SECONDARY):
		possessed.secondary(aim)

	# "Cannot leave during an active attack."
	if input.just_pressed(PlayerInput.A_CONFIRM) and possessed.can_release():
		release_object()

func release_object() -> void:
	if possessed != null and is_instance_valid(possessed):
		possessed.on_released()
	possessed = null
	if state == State.POSSESSING:
		state = State.GHOST

# ---------------------------------------------------------------------------
# Holding the body
# ---------------------------------------------------------------------------

func _tick_body(delta: float) -> void:
	body_time += delta
	# The body only ever drains. No regen in this state.
	sanity -= Tuning.BODY_PASSIVE_DRAIN * delta
	global_position = World.flat(world.host_body.global_position)
	if sanity <= 0.0:
		sanity = 0.0
		world.eject_body()

# ---------------------------------------------------------------------------
# Transitions
# ---------------------------------------------------------------------------

func enter_body() -> void:
	release_object()
	state = State.BODY
	exchanges_sat_out = 0
	_launch_time = 0.0

func leave_body(launch_dir: Vector3) -> void:
	state = State.GHOST
	# Ejection refunds the pool in full -- you always come back at 100.
	sanity = Tuning.SANITY_MAX
	global_position = World.flat(world.host_body.global_position)
	_launch_vel = World.flat(launch_dir).normalized() \
		* (Tuning.EJECT_LAUNCH_DIST / Tuning.EJECT_LAUNCH_TIME)
	_launch_time = Tuning.EJECT_LAUNCH_TIME

# ---------------------------------------------------------------------------
# Presentation
# ---------------------------------------------------------------------------

## A hovering blob with a tapered hem, a floor ring to locate it, and a name
## tag. All primitives -- see scripts/vis.gd.
func _build_avatar() -> void:
	_avatar = Node3D.new()
	add_child(_avatar)

	var ground := Vis.ring(0.30, 0.42, Color(color.r, color.g, color.b, 0.40))
	ground.position.y = 0.02
	_avatar.add_child(ground)

	var head := Vis.sphere(0.34, Color(color.r, color.g, color.b, 0.75), true)
	head.position.y = Tuning.GHOST_FLOAT
	_avatar.add_child(head)

	var glow := Vis.sphere(0.46, Color(color.r, color.g, color.b, 0.22), true)
	glow.position.y = Tuning.GHOST_FLOAT
	_avatar.add_child(glow)

	_hem = Vis.cone(0.34, 0.46, 0.5, Color(color.r, color.g, color.b, 0.45))
	_hem.position.y = Tuning.GHOST_FLOAT - 0.42
	_avatar.add_child(_hem)

	var tag := Vis.label(label(), Color(1, 1, 1, 0.85), 0.8)
	tag.position.y = Tuning.GHOST_FLOAT + 0.65
	_avatar.add_child(tag)

func _update_avatar(delta: float) -> void:
	_avatar.visible = state == State.GHOST
	if not _avatar.visible:
		return
	# A slow hover, so a parked ghost still looks alive.
	_bob += delta
	_avatar.position.y = sin(_bob * 2.2) * 0.06
	var f := input.facing()
	if f.length_squared() > 0.0001:
		_hem.rotation.y = atan2(f.x, f.z)

func _spawn_dust() -> void:
	# Dust lives in world space, not on the player, so it stays where it fell.
	var puff := Vis.sphere(Tuning.DUST_SIZE, Color(0.85, 0.85, 0.95, 0.45), true)
	puff.position = global_position + Vector3(0.0, 0.12, 0.0)
	world.add_child(puff)
	_dust.append({"node": puff, "t": Tuning.DUST_LIFETIME})

func _age_dust(delta: float) -> void:
	for i in range(_dust.size() - 1, -1, -1):
		var d = _dust[i]
		d.t -= delta
		var node: MeshInstance3D = d.node
		if d.t <= 0.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_dust.remove_at(i)
			continue
		# Fade out while swelling, the same read the 2D puffs gave.
		var a: float = clampf(d.t / Tuning.DUST_LIFETIME, 0.0, 1.0)
		node.scale = Vector3.ONE * (1.0 + 1.6 * (1.0 - a))
		Vis.set_color(node, Color(0.85, 0.85, 0.95, a * 0.45))
