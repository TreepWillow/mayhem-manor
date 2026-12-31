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

## Online only: which peer drives this player, and the role pair they locked in
## back in the lobby. Roles persist for the whole match, per
## ai/notes/Lobby and Match Settings.md -- they are not re-picked on possession.
var peer_id := 0
var lobby_name := ""
var is_bot := false
## Seconds before this ghost may step through another mirror.
var warp_cd := 0.0
## Shown instead of "P1" when set: "You" and the bots' names in a solo match.
var nick := ""
var body_role_id := ""
var ghost_role_id := ""

## Client only: the host did not send this ghost's position, because the player
## receiving the snapshot is holding the body and is not allowed to know.
var net_hidden := false

# --- The one bar. Ghost currency and body health are the same number. -------
var sanity := Tuning.SANITY_START
var state: State = State.GHOST

# Reset every possession; decides succession.
var damage_dealt := 0.0
# Scoring stand-in for memory fragments.
var body_time := 0.0
# Body exchanges sat out, for catch-up regen.
var exchanges_sat_out := 0
## Memory Fragments mode. Collected fragments are permanent -- ejection takes
## nothing back -- so this only ever goes up (ai/notes/Memory Fragment System).
var fragments_held := 0

var possessed: Possessable = null

var _dust_timer := 0.0
## A dodge press waiting for the physics tick that will act on it. Input is
## polled per rendered frame but the body moves per physics tick, so reading the
## edge directly from HostBody lost most presses on a 144 Hz screen. The short
## life also forgives pressing a hair before the cooldown ends.
var _dodge_buffer := 0.0

var _launch_vel := Vector3.ZERO
var _launch_time := 0.0

var _avatar: Node3D            # everything that should hide while not a ghost
var _model: GhostModel
var _ring: MeshInstance3D
var _tag: Label3D
var _shown := Vector3.ZERO
var _vel := Vector3.ZERO
var _heading := 0.0
var _glowing := false
var _was_state: State = State.GHOST

func setup(p_world: World, p_index: int, p_input: PlayerInput) -> void:
	world = p_world
	index = p_index
	input = p_input
	color = Tuning.PLAYER_COLORS[p_index % Tuning.PLAYER_COLORS.size()]

func _ready() -> void:
	_build_avatar()

func label() -> String:
	return nick if not nick.is_empty() else "P%d" % (index + 1)

func display_name() -> String:
	if peer_id != 0 and Net.players.has(peer_id):
		return Net.players[peer_id].name
	return label()

## Online: they were in the lobby when the match began and are not any more.
func gone() -> bool:
	return peer_id != 0 and Net.is_online and not Net.players.has(peer_id)

## Role modifiers. Offline, or before a lobby has run, these are all 1.0.
func ghost_mod(key: String) -> float:
	if ghost_role_id.is_empty():
		return 1.0
	return Roles.mod(Roles.ghost_role(ghost_role_id), key)

func body_mod(key: String) -> float:
	if body_role_id.is_empty():
		return 1.0
	return Roles.mod(Roles.body_role(body_role_id), key)

func regen_rate() -> float:
	var base := Tuning.GHOST_REGEN
	if Tuning.CATCHUP_ENABLED:
		base += Tuning.CATCHUP_PER_EXCHANGE * float(exchanges_sat_out)
	return base * ghost_mod("regen")

func _process(delta: float) -> void:
	# Clients simulate nothing; their state arrives in snapshots. They still run
	# the presentation below, so avatars still bob and dust still fades.
	if world.is_server and world.winner == null:
		input.poll()
		var scaled := delta * world.time_scale_at(global_position)
		match state:
			State.GHOST:
				_tick_ghost(scaled)
			State.BODY:
				_tick_body(scaled)
			State.POSSESSING:
				_tick_possessing(scaled)

	_update_avatar(delta)

# ---------------------------------------------------------------------------
# Ghost
# ---------------------------------------------------------------------------

func _tick_ghost(delta: float) -> void:
	sanity = minf(Tuning.SANITY_MAX, sanity + regen_rate() * delta)
	warp_cd = maxf(0.0, warp_cd - delta)

	var running := input.pressed(PlayerInput.A_RUN)
	var speed := Tuning.GHOST_RUN_SPEED if running else Tuning.GHOST_WALK_SPEED
	var vel := input.move_vector() * (speed * Tuning.MOVE_SPEED * ghost_mod("move"))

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
			# A quieter ghost drops puffs further apart, so there is less of a
			# trail to follow rather than fainter puffs to squint at.
			_dust_timer = Tuning.DUST_INTERVAL / maxf(ghost_mod("dust"), 0.05)
			_spawn_dust()
			world.pending_dust.append(global_position)

	if input.just_pressed(PlayerInput.A_CONFIRM):
		_try_possess()

func _try_possess() -> void:
	var best := nearest_possessable()
	if best != null:
		possessed = best
		best.on_possessed(self)
		state = State.POSSESSING

## What pressing possess right now would take. The HUD prompts with it.
func nearest_possessable() -> Possessable:
	var best: Possessable = null
	var best_d := Tuning.POSSESS_RANGE * ghost_mod("possess_range")
	for o in world.objects:
		# Belt and braces: destroy() keeps this array clean, but a freed entry
		# here would crash every possession attempt for the rest of the match.
		if not is_instance_valid(o) or not o.can_possess():
			continue
		var d := World.flat_dist(global_position, o.global_position) - o.radius
		if d < best_d:
			best_d = d
			best = o
	return best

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
	if possessed != null and is_instance_valid(possessed):      # some abilities are the last thing it does
		possessed.steer(input.move_vector(), delta)
		global_position = World.flat(possessed.global_position)
	else:
		return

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
	_dodge_buffer = maxf(0.0, _dodge_buffer - delta)
	if input.just_pressed(PlayerInput.A_CONFIRM):
		_dodge_buffer = 0.12
	# The body only ever drains. No regen in this state.
	sanity -= Tuning.BODY_PASSIVE_DRAIN * body_mod("drain") * delta
	global_position = World.flat(world.host_body.global_position)
	if sanity <= 0.0:
		sanity = 0.0
		world.eject_body()

# ---------------------------------------------------------------------------
# Transitions
# ---------------------------------------------------------------------------

func take_dodge() -> bool:
	var wanted := _dodge_buffer > 0.0
	_dodge_buffer = 0.0
	return wanted

func enter_body() -> void:
	_dodge_buffer = 0.0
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

func _build_avatar() -> void:
	_avatar = Node3D.new()
	add_child(_avatar)
	_ring = Vis.ring(0.30, 0.42, Color(color.r, color.g, color.b, 0.40))
	_ring.position.y = 0.03
	_ring.set_meta("no_glow", true)
	_avatar.add_child(_ring)
	_model = GhostModel.new()
	_avatar.add_child(_model)
	_model.build(color, ghost_role_id)
	_tag = Vis.tag(label(), color.lerp(Color.WHITE, 0.5))
	_tag.position.y = Tuning.GHOST_FLOAT + 0.85
	_avatar.add_child(_tag)
	_shown = position

## Where to draw this ghost: between snapshots online, exactly where it is otherwise.
func smooth_position() -> Vector3:
	return _shown

func model() -> GhostModel:
	return _model

func pace() -> float:
	return _vel.length()

## Seen by other ghosts only. The body learns nothing about ghosts from a mirror.
func _show_warp(was: Vector3) -> void:
	if state != State.GHOST or _was_state != State.GHOST or was.distance_to(_shown) < 2.5 or _avatar_hidden():
		return
	var ends := []
	for at in [was, _shown]:
		for o in world.objects:
			if is_instance_valid(o) and o is ObjMirror and World.flat_dist(o.global_position, at) < 2.2:
				ends.append([at, (o as ObjMirror).tone()])
				break
	if ends.size() < 2:
		return
	for e in ends:
		Sfx.at("warp", e[0], -6.0, 0.0)
		Fx.ring(world, e[0], e[1], 1.8, 0.45)
		Fx.burst(world, e[0] + Vector3(0, 1.1, 0), e[1], 24, 3.5, 0.15, 0.7, 1.0)

## The object this player is inside, on a client as well as the host.
func possessed_view() -> Possessable:
	if possessed != null and is_instance_valid(possessed):
		return possessed
	for o in world.objects:
		if is_instance_valid(o) and o.occupant == self:
			return o
	return null

func _update_avatar(delta: float) -> void:
	var was := _shown
	if world.is_server or _shown.distance_to(global_position) > 3.0:
		_shown = global_position
	else:
		_shown = _shown.lerp(global_position, 1.0 - exp(-16.0 * delta))
	_show_warp(was)
	if was.distance_to(_shown) < 3.0 and delta > 0.0:
		_vel = _vel.lerp((_shown - was) / delta, 1.0 - exp(-12.0 * delta))

	if state != _was_state:
		# The body hears furniture creak (that is its warning) but never a ghost.
		var mine := 0.0 if world.viewer() == self else -9.0
		if _was_state == State.GHOST and state == State.POSSESSING and not _avatar_hidden():
			Sfx.at("possess", global_position, mine - 2.0)
		elif _was_state == State.POSSESSING and state == State.GHOST and not _avatar_hidden():
			Sfx.at("release", global_position, mine - 5.0)
		_was_state = state

	# Whoever is looking through the body's eyes sees no ghosts, bots included.
	_avatar.visible = state == State.GHOST and not _avatar_hidden()
	if not _avatar.visible:
		return
	_avatar.position = _shown - global_position
	if _vel.length() > 0.6:
		_heading = atan2(_vel.x, _vel.z)
	elif world.viewer() == self:
		_heading = input.look_yaw + PI
	_model.animate(delta, _vel, _heading)

	# Every ghost can see every other one, wherever it is, so it shows through
	# walls -- except your own, which would just be in your way.
	var glow := world.viewer() != null and world.viewer() != self
	if glow != _glowing:
		_glowing = glow
		Fx.glow_through(_model, glow, color)
	_tag.visible = world.viewer() != self and not world.attract

func _avatar_hidden() -> bool:
	return net_hidden or gone() or world.viewer_is_body()

func _spawn_dust() -> void:
	# Dust is owned by the World, not by the ghost who dropped it: it has to
	# outlive the ghost leaving, and online it has to be drawable by a client
	# that is never told where that ghost is.
	world.spawn_dust(global_position)
