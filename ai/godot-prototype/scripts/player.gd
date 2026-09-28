class_name Player
extends Node2D

## A player is a single persistent identity that moves between three states.
## The node's own position is the GHOST avatar's position; while holding the
## body or possessing an object it is kept in sync with whatever the player is
## driving, so proximity checks (the succession tiebreak) always just work.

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

var _dust: Array = []          # [{pos, t}]
var _dust_timer := 0.0
var _launch_vel := Vector2.ZERO
var _launch_time := 0.0

func setup(p_world: World, p_index: int, p_input: PlayerInput) -> void:
	world = p_world
	index = p_index
	input = p_input
	color = Tuning.PLAYER_COLORS[p_index % Tuning.PLAYER_COLORS.size()]
	z_index = 5

func label() -> String:
	return "P%d" % (index + 1)

func regen_rate() -> float:
	if not Tuning.CATCHUP_ENABLED:
		return Tuning.GHOST_REGEN
	return Tuning.GHOST_REGEN + Tuning.CATCHUP_PER_EXCHANGE * float(exchanges_sat_out)

func _process(delta: float) -> void:
	if world.winner != null:
		queue_redraw()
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
	queue_redraw()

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
	position.y = clampf(position.y, Tuning.WALL, Tuning.ROOM_H - Tuning.WALL)

	# Running leaves dust. This is the body's only passive read on ghosts.
	if running and vel.length_squared() > 1.0:
		_dust_timer -= delta
		if _dust_timer <= 0.0:
			_dust_timer = Tuning.DUST_INTERVAL
			_dust.append({"pos": global_position, "t": Tuning.DUST_LIFETIME})

	if input.just_pressed(PlayerInput.A_CONFIRM):
		_try_possess()

func _try_possess() -> void:
	var best: Possessable = null
	var best_d := Tuning.POSSESS_RANGE
	for o in world.objects:
		if not o.can_possess():
			continue
		var d := global_position.distance_to(o.global_position) - o.radius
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
		global_position = possessed.global_position

	if possessed == null or not is_instance_valid(possessed):
		state = State.GHOST
		possessed = null
		return

	var aim := input.aim_dir(global_position, get_viewport())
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
	global_position = world.host_body.global_position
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

func leave_body(launch_dir: Vector2) -> void:
	state = State.GHOST
	# Ejection refunds the pool in full -- you always come back at 100.
	sanity = Tuning.SANITY_MAX
	global_position = world.host_body.global_position
	_launch_vel = launch_dir.normalized() * (Tuning.EJECT_LAUNCH_DIST / Tuning.EJECT_LAUNCH_TIME)
	_launch_time = Tuning.EJECT_LAUNCH_TIME

# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------

func _age_dust(delta: float) -> void:
	for i in range(_dust.size() - 1, -1, -1):
		_dust[i].t -= delta
		if _dust[i].t <= 0.0:
			_dust.remove_at(i)

func _draw() -> void:
	# Dust is drawn in world space, so undo this node's transform.
	for d in _dust:
		var a: float = clampf(d.t / Tuning.DUST_LIFETIME, 0.0, 1.0)
		draw_circle(to_local(d.pos), 3.0 + 3.0 * (1.0 - a), Color(0.85, 0.85, 0.95, a * 0.45))

	if state != State.GHOST:
		return

	# Ghost avatar: a soft blob with a ragged hem.
	draw_circle(Vector2.ZERO, 15.0, Color(color.r, color.g, color.b, 0.30))
	draw_circle(Vector2.ZERO, 11.0, Color(color.r, color.g, color.b, 0.75))
	draw_circle(Vector2(-4, -3), 2.0, Color(0, 0, 0, 0.8))
	draw_circle(Vector2(4, -3), 2.0, Color(0, 0, 0, 0.8))

	var font := ThemeDB.fallback_font
	draw_string(font, Vector2(-9, -20), label(), HORIZONTAL_ALIGNMENT_LEFT, -1, 11,
		Color(1, 1, 1, 0.75))
