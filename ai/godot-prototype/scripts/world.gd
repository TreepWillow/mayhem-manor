class_name World
extends Node3D

## The hub. Builds the room, owns the players and the body, and runs the
## succession rule. Everything else holds a reference to this.
##
## Third person when the screen is yours, overhead when it is shared (see
## scripts/camera_rig.gd). The simulation is strictly 2.5D: everything moves
## on the XZ plane and every logic node's origin sits at y = 0, so a distance
## check is a flat floor measurement exactly as it was in the 2D build. Height
## is presentation only -- meshes are lifted, origins are not.
##
## Screen mapping is deliberately identical to the 2D build: +X is right and
## +Z is down the screen, so WASD and the mouse read the same way they did.

var players: Array[Player] = []
var objects: Array[Possessable] = []
var host_body: HostBody = null
var current_body_player: Player = null
var winner: Player = null

## Ghosts aiming with a mouse raycast through it.
var camera: CameraRig = null

## The menu's backdrop: bots, no HUD, no sound, a camera that wanders.
var attract := false

## What the player at this screen would possess if they pressed the button now.
var offered: Possessable = null

var exchanges := 0
var elapsed := 0.0

# Rolling feed for the HUD, so you can see what just happened.
var log_lines: Array = []

var _hud: HudLayer
var _pause: PauseMenu
var _clocks: Array[ObjClock] = []

## True on the host, and offline. Clients simulate nothing: they send input up
## and draw what comes back.
var is_server := true

const SNAPSHOT_HZ := 20.0
var _snapshot_timer := 0.0
## Dust dropped since the last snapshot, so clients can be told about it. The
## body's client is never sent ghost positions, and dust is the only thing it
## is allowed to see instead, so this cannot be left to client-side prediction.
var pending_dust: Array = []
var _dust: Array = []                 # [{node, t}] -- every puff in the manor
var _by_net_index := {}
## Memory Fragments mode. Server-owned: player index -> remaining positions.
## Per ai/notes/Memory Fragment System.md every player has their OWN set, so
## nobody competes for a pickup, and a fragment is visible only to its owner --
## which online means it is only ever sent to that one client.
var fragments := {}
var fragment_target := 0
var _body_fragments: Array = []       # client: the current body's, if we may know
var front_door := Vector3.ZERO

## Everything solid the floor plan put down, in design units, for the bots' grid.
var solid_rects: Array[Rect2] = []
var wall_rects: Array[Rect2] = []
var doorways: Array = []              # [{rect, vertical}], design units
var manor: Manor
var env: Environment
var nav: Nav

var _books: Array = []                # live Book nodes (server)
var _next_book_id := 1
var _client_books := {}               # net id -> MeshInstance3D (client)
var _frag_markers: Array = []

func _ready() -> void:
	Sfx.muted = attract
	is_server = (not Net.is_online) or Net.is_host
	Net.world = self
	# One seed from the lobby, so every peer's manor and any randomised match
	# state line up. Offline it is just a fresh shuffle.
	if Net.is_online:
		seed(Net.config.get("seed", 0))
	else:
		randomize()
	_build_environment()
	_build_room()
	_build_objects()
	nav = Nav.new(self)
	_build_players()
	_build_body()
	_build_camera()
	if mode() == "fragments":
		_build_front_door()
		if is_server:
			_place_fragments()
	if not attract:
		_hud = HudLayer.new()
		_hud.world = self
		add_child(_hud)
		_pause = PauseMenu.new()
		_pause.world = self
		add_child(_pause)
		Sfx.music("game")
	# Nobody starts as the body; the first possession is won, not given.
	_start_first_possession()

## The match rules: from the lobby online, from the solo setup screen against
## bots, and always King of the Hill on a shared screen.
func mode() -> String:
	if Net.is_online:
		return Net.config.get("mode", "koth")
	return Match.mode if Match.has_bots() else "koth"

func fragments_each() -> int:
	return int(Net.config.get("fragments", 3)) if Net.is_online else Match.fragments

# ---------------------------------------------------------------------------
# Whose eyes this screen is
# ---------------------------------------------------------------------------

## The one player this screen belongs to, or null when it is shared.
func viewer() -> Player:
	if Net.is_online:
		return local_player()
	if Match.style == "solo" and not players.is_empty():
		return players[0]
	return null

## True when this screen is looking out of the body, and so must not show ghosts.
func viewer_is_body() -> bool:
	var v := viewer()
	return v != null and v.state == Player.State.BODY

## Second person for whoever is at the screen: "You take", "Agatha takes".
func vb(p: Player, third: String, second: String) -> String:
	return second if p == viewer() and p.nick == "You" else third

func menu_open() -> bool:
	return _pause != null and _pause.is_open()

func shake(amount: float, at: Vector3) -> void:
	if camera == null or viewer() == null or attract:
		return
	camera.shake(amount * clampf(1.2 - flat_dist(at, camera.global_position) / 14.0, 0.0, 1.0))

var _was_won := false

## The parts of the picture that depend on whose eyes these are.
func _tick_presentation(delta: float) -> void:
	var me := viewer()
	offered = me.nearest_possessable() if me != null and me.state == Player.State.GHOST else null
	if me != null:
		# The body has a lantern and not much else; the dead see far, and cold.
		var body := me.state == Player.State.BODY
		var k := 1.0 - exp(-3.0 * delta)
		env.fog_density = lerpf(env.fog_density, 0.055 if body else 0.012, k)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.42 if body else 0.72, k)
		env.ambient_light_color = env.ambient_light_color.lerp(
			Color(0.52, 0.48, 0.70) if body else Color(0.36, 0.62, 0.86), k)
		env.adjustment_saturation = lerpf(env.adjustment_saturation, 1.14 if body else 0.92, k)
	if not attract and current_body_player != null:
		# The music turns the screw as this possession nears its end, or the match does.
		var heat := clampf(1.0 - current_body_player.sanity / 55.0, 0.0, 1.0)
		if mode() == "koth":
			heat = maxf(heat, clampf((current_body_player.body_time / Tuning.WIN_BODY_SECONDS - 0.7) * 3.0, 0.0, 1.0))
		Sfx.heat(heat if winner == null else 0.0)
	if winner != null and not _was_won:
		_was_won = true
		if not attract:
			Sfx.music("")
			Sfx.ui("win" if me == null or me == winner else "lose", 0.0)
			Fx.burst(self, host_body.global_position + Vector3(0, 1.2, 0), winner.color, 120, 8.0, 0.25, 1.6, 0.5)

# ---------------------------------------------------------------------------
# What bots are allowed to notice
# ---------------------------------------------------------------------------

func recent_dust() -> Array:
	var out: Array = []
	for i in range(0, _dust.size(), 4):       # a trail, not every puff of it
		out.append(_dust[i].pos)
	return out

## Swings and books on course for the body: [{key, eta, dir}].
func incoming_attacks() -> Array:
	var out: Array = []
	for o in objects:
		if is_instance_valid(o):
			var a := o.incoming_attack()
			if not a.is_empty():
				out.append(a)
	for b in _books:
		if not is_instance_valid(b):
			continue
		var to := flat(host_body.global_position - b.global_position)
		var along: float = to.dot(b.dir)
		if along > 0.0 and along < 6.0 and (to - b.dir * along).length() < 0.7:
			out.append({"key": "b%d" % b.net_id, "eta": along / Tuning.BOOK_SPEED, "dir": b.dir})
	return out

var _route := PackedVector3Array()
var _route_at := -1.0

## Memory Fragments: the walk the body still has ahead of it. Ghosts are allowed
## to know this -- seeing the body's fragments is what lets them pre-position.
func body_route() -> PackedVector3Array:
	if mode() != "fragments" or current_body_player == null:
		return PackedVector3Array()
	if absf(elapsed - _route_at) > 0.25:
		_route_at = elapsed
		_route = PackedVector3Array()
		var at := host_body.global_position
		var left: Array = fragments.get(current_body_player.index, []).duplicate()
		for leg in 2:
			var next := front_door
			for f in left:
				if next == front_door or flat_dist(at, f) < flat_dist(at, next):
					next = f
			left.erase(next)
			_route.append_array(nav.path(at, next))
			at = next
	return _route

func nav_changed() -> void:
	if nav != null:
		nav.rebuild()

func _exit_tree() -> void:
	if Net.world == self:
		Net.world = null

func _process(delta: float) -> void:
	_age_dust(delta)
	manor.flicker(delta)
	_tick_presentation(delta)
	if mode() == "fragments":
		_refresh_fragment_markers()
	if Net.is_online:
		if is_server:
			_snapshot_timer -= delta
			if _snapshot_timer <= 0.0:
				_snapshot_timer = 1.0 / SNAPSHOT_HZ
				_broadcast()
		else:
			_send_local_input()
	if not is_server:
		return
	if winner == null:
		elapsed += delta
		if mode() == "fragments":
			_tick_fragments()
		else:
			for p in players:
				if p.state == Player.State.BODY and p.body_time >= Tuning.WIN_BODY_SECONDS:
					winner = p
	if Input.is_key_pressed(KEY_R) and winner != null and not attract and not Net.is_online:
		get_tree().reload_current_scene()
	# Esc no longer quits outright -- PauseMenu owns it now.

# ---------------------------------------------------------------------------
# Geometry helpers -- the simulation is flat, so distances ignore height
# ---------------------------------------------------------------------------

## Distance on the floor plane. Logic origins are all at y = 0 so this is
## usually the same as distance_to, but measuring flat keeps it true even if
## something is lifted later.
static func flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

# ---------------------------------------------------------------------------
# Time scaling -- the Clock's aura slows everything inside it
# ---------------------------------------------------------------------------

func time_scale_at(pos: Vector3) -> float:
	for c in _clocks:
		if not is_instance_valid(c):
			continue
		if c.aura_active() and flat_dist(pos, c.global_position) <= c.aura_radius():
			return Tuning.CLOCK_SLOW_FACTOR
	return 1.0

# ---------------------------------------------------------------------------
# Succession -- the competitive core
# ---------------------------------------------------------------------------

func _start_first_possession() -> void:
	var first: Player = players[randi() % players.size()]
	# The lobby may have named who starts with it.
	if Net.is_online and Net.config.get("first_body", 0) != 0:
		for p in players:
			if p.peer_id == Net.config.first_body:
				first = p
				break
	_give_body_to(first)
	push_log("%s %s with the body" % [first.label(), vb(first, "starts", "start")])

func _give_body_to(p: Player) -> void:
	current_body_player = p
	p.enter_body()
	if host_body != null:
		host_body.controller = p
	for q in players:
		q.damage_dealt = 0.0

## Called when the body's Sanity hits zero.
##
##   1. most Sanity damage dealt this possession wins the body
##   2. tiebreak: closest ghost to the body
func eject_body() -> void:
	if winner != null:
		return
	var old := current_body_player
	var best: Player = null
	var best_dmg := -1.0
	var best_dist := INF

	for p in players:
		if p == old:
			continue
		var dmg := p.damage_dealt
		var dist := flat_dist(p.global_position, host_body.global_position)
		var better := false
		if dmg > best_dmg + 0.0001:
			better = true
		elif absf(dmg - best_dmg) <= 0.0001 and dist < best_dist:
			better = true       # tie on damage -> nearest ghost takes it
		if better:
			best = p
			best_dmg = dmg
			best_dist = dist

	# Solo testing: with one player there is no successor, so they keep it.
	if best == null:
		best = old

	exchanges += 1
	for p in players:
		if p != best:
			p.exchanges_sat_out += 1

	if best == old:
		old.sanity = Tuning.SANITY_MAX
		push_log("No successor: %s %s the body" % [old.label(), vb(old, "keeps", "keep")])
		_give_body_to(old)
		return

	# Launch the outgoing player clear of the body, away from the incoming one.
	var away := flat(host_body.global_position - best.global_position)
	if away.length_squared() < 0.0001:
		var a := randf() * TAU
		away = Vector3(cos(a), 0.0, sin(a))
	old.leave_body(away)

	var how := "%.0f damage" % best_dmg if best_dmg > 0.0 else "nearest ghost"
	push_log("%s %s the body from %s (%s)"
		% [best.label(), vb(best, "takes", "take"), old.label().to_lower() if old.nick == "You" else old.label(), how])
	_give_body_to(best)

## Drop a destroyed object from the world's registries. Anything that frees a
## Possessable must come through Possessable.destroy(), which calls this --
## otherwise `objects` keeps a dangling entry and the next ghost to press
## possess walks into a freed instance.
func forget_object(o: Possessable) -> void:
	objects.erase(o)
	if o is ObjClock:
		_clocks.erase(o)
	nav_changed()

## Running totals for scripts/botsim.gd.
var stat_hits := 0
var stat_blocks := 0

func room_at(pos: Vector3) -> String:
	for r in ROOMS:
		if (r.rect as Rect2).grow(12.0).has_point(Vector2(pos.x, pos.z) / Tuning.S):
			return r.name
	return ""

func note_hit(from: Player, amount: float) -> void:
	stat_hits += 1
	if from != null:
		push_log("%s hits for %.0f" % [from.label(), amount], true)

func note_block(from: Player) -> void:
	stat_blocks += 1
	var who := from.label() if from != null else "an object"
	push_log("%s BLOCKED %s" % [current_body_player.label(), who], true)

func push_log(line: String, quiet := false) -> void:
	log_lines.push_front({"text": line, "t": 4.0, "quiet": quiet})
	if log_lines.size() > 8:
		log_lines.resize(8)

# ---------------------------------------------------------------------------
# Networking
# ---------------------------------------------------------------------------

## Dust is world-owned rather than ghost-owned: it has to outlive the ghost
## leaving, and online it must be drawable by a client that is never told where
## that ghost is.
func spawn_dust(pos: Vector3) -> void:
	if _dust_mesh == null:
		_dust_mesh = QuadMesh.new()
		_dust_mesh.material = Manor.shader_mat("soft", {"puff": true})
	var puff := MeshInstance3D.new()
	puff.mesh = _dust_mesh
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	puff.position = Vector3(pos.x + randf_range(-0.12, 0.12), 0.22, pos.z + randf_range(-0.12, 0.12))
	add_child(puff)
	_dust.append({"node": puff, "t": Tuning.DUST_LIFETIME, "pos": flat(pos)})

static var _dust_mesh: QuadMesh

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
		node.scale = Vector3.ONE * (0.35 + 0.65 * (1.0 - a))
		node.position.y += delta * 0.25
		node.set_instance_shader_parameter("tone", Color(0.62, 0.60, 0.68, a * 0.34))

func book_landed(at: Vector3) -> void:
	Sfx.at("book_hit", at, -1.0)
	Fx.burst(self, at, Color(0.95, 0.9, 0.78, 0.7), 12, 2.6, 0.13, 0.7, -3.0, true)

func register_book(b: Book) -> void:
	b.net_id = _next_book_id
	_next_book_id += 1
	_books.append(b)

## The player this peer is actually driving.
func local_player() -> Player:
	if not Net.is_online:
		return null
	for p in players:
		if p.peer_id == Net.local_id():
			return p
	return null

func _send_local_input() -> void:
	var me := local_player()
	if me == null:
		return
	me.input.poll()
	var mv := me.input.move_vector()
	var aim := me.input.aim_dir(me.global_position, camera)
	Net.send_input(Vector2(mv.x, mv.z), Vector2(aim.x, aim.z), me.input.buttons_mask())

## Host: stash what a client says it is doing. Edge detection happens on the
## host when the input is polled, so a dropped packet costs a frame rather than
## sticking a button down.
func receive_input(peer: int, move: Vector2, aim: Vector2, buttons: int) -> void:
	for p in players:
		if p.peer_id == peer:
			p.input.net_move = Vector3(move.x, 0.0, move.y)
			p.input.net_aim = Vector3(aim.x, 0.0, aim.y)
			p.input.net_buttons = buttons
			return

func _broadcast() -> void:
	for i in range(_books.size() - 1, -1, -1):
		if not is_instance_valid(_books[i]):
			_books.remove_at(i)
	for id in Net.players:
		if id == Net.SERVER_ID:
			continue
		Net.send_snapshot(id, _snapshot_for(id))
	pending_dust.clear()

## Build the snapshot this one client is allowed to have.
##
## ai/notes/Vision and Information.md: the body sees no ghosts. That is enforced
## HERE, by leaving their positions out of the packet -- not by declining to
## draw them. Anything a client is sent can be read back out of it, and
## ai/notes/Technical Design.md calls this out as a datamining risk by name.
##
## Stats are a different matter: the damage race belongs on every HUD by design
## (ai/notes/Controls and HUD.md), so Sanity and damage totals go to everyone.
func _snapshot_for(peer: int) -> Dictionary:
	var peer_is_body := current_body_player != null \
		and current_body_player.peer_id == peer

	var ps := []
	for p in players:
		var hide := peer_is_body and p.state != Player.State.BODY
		var x := NAN
		var z := NAN
		if not hide:
			x = p.global_position.x
			z = p.global_position.z
		ps.append([p.index, int(p.state), p.sanity, x, z, p.damage_dealt, p.body_time,
			p.fragments_held])

	var os := []
	for o in objects:
		if not is_instance_valid(o):
			continue
		var occ := -1
		if o.occupant != null:
			# The body is told something is in there, never who.
			occ = -2 if peer_is_body else o.occupant.index
		os.append([o.net_index, occ, o.net_state()])

	var ks := []
	for b in _books:
		if is_instance_valid(b):
			ks.append([b.net_id, b.global_position.x, b.global_position.z,
				atan2(b.dir.x, b.dir.z)])

	var ds := []
	for d in pending_dust:
		ds.append([d.x, d.z])

	# A fragment goes to exactly one client: its owner's. Nobody else's packet
	# ever contains it, so nobody else's client can be made to show it.
	var fs := []
	if mode() == "fragments":
		var owner := _player_for_peer(peer)
		if owner != null:
			for f in fragments.get(owner.index, []):
				fs.append([f.x, f.z])

	# Ghosts also see the fragments the BODY is after: that is what lets them get
	# ahead of it (ai/notes/Vision and Information.md).
	var bfs := []
	if mode() == "fragments" and not peer_is_body and current_body_player != null:
		for f in fragments.get(current_body_player.index, []):
			bfs.append([f.x, f.z])

	var body_idx := -1
	if current_body_player != null:
		body_idx = current_body_player.index
	var win_idx := -1
	if winner != null:
		win_idx = winner.index

	return {
		"b": [host_body.global_position.x, host_body.global_position.z,
			body_idx, host_body.invulnerable()],
		"p": ps, "o": os, "k": ks, "d": ds, "w": win_idx,
		"f": fs, "ft": fragment_target, "bf": bfs,
	}

func _player_for_peer(peer: int) -> Player:
	for p in players:
		if p.peer_id == peer:
			return p
	return null

func apply_snapshot(s: Dictionary) -> void:
	if is_server or players.is_empty():
		return

	var b: Array = s.b
	host_body.global_position = Vector3(b[0], 0.0, b[1])
	host_body.net_safe = b[3]
	current_body_player = _player_at(b[2])
	host_body.controller = current_body_player

	for e in s.p:
		var p := _player_at(e[0])
		if p == null:
			continue
		p.state = e[1] as Player.State
		p.sanity = e[2]
		p.net_hidden = is_nan(e[3])
		if not p.net_hidden:
			p.global_position = Vector3(e[3], 0.0, e[4])
		p.damage_dealt = e[5]
		p.body_time = e[6]
		p.fragments_held = e[7]

	var seen := {}
	for e in s.o:
		var o = _by_net_index.get(e[0])
		if o == null or not is_instance_valid(o):
			continue
		seen[e[0]] = true
		var occ: int = e[1]
		o.net_anonymous = occ == -2
		o.occupant = _player_at(occ)
		o.apply_net(e[2])
	# Anything the host has stopped sending has been destroyed.
	for idx in _by_net_index.keys():
		var o = _by_net_index[idx]
		if is_instance_valid(o) and not seen.has(idx):
			o.destroy()

	fragment_target = s.get("ft", 0)
	var me := local_player()
	if me != null:
		var mine: Array = []
		for e in s.get("f", []):
			mine.append(Vector3(e[0], 0.0, e[1]))
		fragments[me.index] = mine
	_body_fragments.clear()
	for e in s.get("bf", []):
		_body_fragments.append(Vector3(e[0], 0.0, e[1]))

	_apply_books(s.k)
	for d in s.d:
		spawn_dust(Vector3(d[0], 0.0, d[1]))
	winner = _player_at(s.w)

func _player_at(idx: int) -> Player:
	if idx < 0 or idx >= players.size():
		return null
	return players[idx]

## Books are drawn from the snapshot rather than simulated, so a client never
## disagrees with the host about whether one connected.
func _apply_books(list: Array) -> void:
	var seen := {}
	for e in list:
		var id: int = e[0]
		seen[id] = true
		var node: Node3D = _client_books.get(id)
		if node == null or not is_instance_valid(node):
			node = Book.make_model(Vector3(sin(e[3]), 0, cos(e[3])))
			add_child(node)
			node.position = Vector3(e[1], Tuning.PROJECTILE_Y, e[2])
			_client_books[id] = node
		node.position = node.position.lerp(Vector3(e[1], Tuning.PROJECTILE_Y, e[2]), 0.7)
	for id in _client_books.keys():
		if not seen.has(id):
			var n = _client_books[id]
			if is_instance_valid(n):
				book_landed(n.global_position)
				n.queue_free()
			_client_books.erase(id)

# ---------------------------------------------------------------------------
# Construction
# ---------------------------------------------------------------------------

## Lamplight does the work; this is the night it has to push back. The moon is
## only for the shared-screen camera, which looks in through where the roof was.
func _build_environment() -> void:
	env = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.012, 0.028)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.44, 0.46, 0.80)
	env.ambient_light_energy = 0.34
	env.tonemap_mode = Environment.TONE_MAPPER_AGX
	env.tonemap_exposure = 1.25
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.1
	env.ssao_enabled = true
	env.ssao_radius = 0.7
	env.ssao_intensity = 2.6
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.09, 0.17)
	env.fog_density = 0.012
	env.adjustment_enabled = true
	env.adjustment_saturation = 1.12
	env.adjustment_contrast = 1.05
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

## Rects are in design units (the 2D build's pixel space) because the layout
## reads better that way; the conversion to metres happens here, once.
func _add_wall(r: Rect2) -> void:
	wall_rects.append(r)
	_add_block(r, Tuning.WALL_HEIGHT)

## Manor furniture: solid, but not a wall.
##
## Height is load-bearing, not decoration. Books fly at PROJECTILE_Y, so a piece
## taller than that stops them and becomes cover, while anything lower blocks
## the body and lets the books pass over. That is the whole difference between
## hiding behind the dining table and vaulting past a chaise.
##
## `id` names the model scripts/manor.gd puts in this footprint.
func _add_furniture(r: Rect2, height: float, id: String) -> void:
	_add_block(r, height)
	manor.furnish(id, r)

func _add_block(r: Rect2, height: float) -> void:
	solid_rects.append(r)
	var centre_du := r.position + r.size / 2.0
	var size := Vector3(r.size.x * Tuning.S, height, r.size.y * Tuning.S)

	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = Vector3(centre_du.x * Tuning.S, 0.0, centre_du.y * Tuning.S)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = size.y / 2.0
	sb.add_child(cs)
	add_child(sb)

## The solid runs left over when `gaps` are cut out of the span `from`..`to`.
## Floor plans are written as "this wall, with doorways here"; computing the
## segments between the openings by hand is how plans acquire holes nobody meant.
static func _solid_runs(from: float, to: float, gaps: Array) -> Array:
	var ordered := gaps.duplicate()
	ordered.sort_custom(func(a, b): return a.x < b.x)
	var runs := []
	var at := from
	for g in ordered:
		if g.x > at:
			runs.append(Vector2(at, g.x))
		at = maxf(at, g.y)
	if at < to:
		runs.append(Vector2(at, to))
	return runs

## A wall running east-west at `z`, with doorway gaps given as x spans.
func _wall_h(z: float, from_x: float, to_x: float, gaps: Array = []) -> void:
	for g in gaps:
		doorways.append({"rect": Rect2(g.x, z, g.y - g.x, Tuning.WALL_DU), "vertical": false})
	for run in _solid_runs(from_x, to_x, gaps):
		_add_wall(Rect2(run.x, z, run.y - run.x, Tuning.WALL_DU))

## A wall running north-south at `x`, with doorway gaps given as z spans.
func _wall_v(x: float, from_z: float, to_z: float, gaps: Array = []) -> void:
	for g in gaps:
		doorways.append({"rect": Rect2(x, g.x, Tuning.WALL_DU, g.y - g.x), "vertical": true})
	for run in _solid_runs(from_z, to_z, gaps):
		_add_wall(Rect2(x, run.x, Tuning.WALL_DU, run.y - run.x))

# ---------------------------------------------------------------------------
# The manor
# ---------------------------------------------------------------------------
#
# A floor plan, not an arena. The layout rule falls out of what the objects can
# do: a trap only threatens the body if the body has to walk past it, so the
# manor is built to deny open ground.
#
#   - Corridors are lined, not empty. The Gallery is the quickest way across the
#     house and every stretch of it is covered by something.
#   - Rooms have their middles taken up -- the dining table, the billiard table,
#     the kitchen island, the staircase -- so crossing one means hugging a wall,
#     and the walls are where the furniture stands.
#   - A room is only left open where a real manor would leave it open: the
#     Drawing Room seats people round the edges, the Conservatory keeps its
#     planting in the middle.
#   - Every room has at least two ways out, most of them an enfilade door
#     through to the next room, so a chase has somewhere to go and the Door
#     objects have a route worth denying.
#
#       0         430      900    1180        1576
#       +---------+--------+------+-----------+  24
#       | LIBRARY | DINING | STUDY|CONSERVATRY|
#       |   []    |  []    |  []  |    []     |      [] = doorway
#       +---[]----+--[]----+-[]---+----[]-----+  360
#       |              THE GALLERY            |
#       +--[]--+-[]-+-[]--[]-+--[]--+---[]----+  500
#       |KITCHEN|SCU| ENTRANCE |DRAWING|BILLIARD|
#       |       |LLY|   HALL   |       |       |
#       +-------+---+----------+-------+-------+  876
#             400  560       1030    1330

const GALLERY_N := 360.0        # the Gallery's north wall
const GALLERY_S := 500.0        # and its south wall

## Interior extents, used for the floor tints and the room names.
const ROOMS := [
	{"name": "Library",       "rect": Rect2(24, 24, 406, 336),    "tint": Color(0.165, 0.130, 0.145)},
	{"name": "Dining Room",   "rect": Rect2(454, 24, 446, 336),   "tint": Color(0.155, 0.130, 0.175)},
	{"name": "Study",         "rect": Rect2(924, 24, 256, 336),   "tint": Color(0.140, 0.130, 0.150)},
	{"name": "Conservatory",  "rect": Rect2(1204, 24, 372, 336),  "tint": Color(0.120, 0.160, 0.145)},
	{"name": "The Gallery",   "rect": Rect2(24, 384, 1552, 116),  "tint": Color(0.175, 0.150, 0.195)},
	{"name": "Kitchen",       "rect": Rect2(24, 524, 376, 352),   "tint": Color(0.140, 0.150, 0.160)},
	{"name": "Scullery",      "rect": Rect2(424, 524, 136, 352),  "tint": Color(0.115, 0.120, 0.130)},
	{"name": "Entrance Hall", "rect": Rect2(584, 524, 446, 352),  "tint": Color(0.180, 0.150, 0.170)},
	{"name": "Drawing Room",  "rect": Rect2(1054, 524, 276, 352), "tint": Color(0.165, 0.130, 0.160)},
	{"name": "Billiard Room", "rect": Rect2(1354, 524, 222, 352), "tint": Color(0.130, 0.150, 0.140)},
]

func _build_room() -> void:
	manor = Manor.new(self)
	var W := Tuning.ROOM_W_DU
	var H := Tuning.ROOM_H_DU
	var t := Tuning.WALL_DU

	# Outer shell
	_add_wall(Rect2(0, 0, W, t))
	_add_wall(Rect2(0, H - t, W, t))
	_add_wall(Rect2(0, 0, t, H))
	_add_wall(Rect2(W - t, 0, t, H))

	# --- the Gallery's two long walls, one doorway per room ------------------
	_wall_h(GALLERY_N, t, W - t, [
		Vector2(150, 240),       # Library
		Vector2(600, 690),       # Dining Room   (door)
		Vector2(1010, 1100),     # Study
		Vector2(1330, 1420),     # Conservatory
	])
	_wall_h(GALLERY_S, t, W - t, [
		Vector2(120, 210),       # Kitchen
		Vector2(470, 545),       # Scullery      (service width)
		Vector2(700, 790),       # Entrance Hall, west opening
		Vector2(850, 940),       # Entrance Hall, east opening
		Vector2(1150, 1240),     # Drawing Room
		Vector2(1430, 1510),     # Billiard Room
	])

	# --- north range, with the enfilade doors between rooms ------------------
	_wall_v(430, t, GALLERY_N + t, [Vector2(120, 210)])    # Library  <-> Dining (door)
	_wall_v(900, t, GALLERY_N + t, [Vector2(230, 320)])    # Dining   <-> Study
	_wall_v(1180, t, GALLERY_N + t, [Vector2(100, 190)])   # Study    <-> Conservatory

	# --- south range ---------------------------------------------------------
	_wall_v(400, GALLERY_S, H - t, [Vector2(700, 780)])    # Kitchen  <-> Scullery
	_wall_v(560, GALLERY_S, H - t, [Vector2(760, 840)])    # Scullery <-> Hall (door)
	_wall_v(1030, GALLERY_S, H - t, [Vector2(560, 650)])   # Hall     <-> Drawing (door)
	_wall_v(1330, GALLERY_S, H - t, [Vector2(620, 710)])   # Drawing  <-> Billiard

	_build_furniture()

## Static pieces. None of this is possessable -- it exists to decide where the
## body is allowed to walk, which is what puts it inside the reach of the things
## that are.
func _build_furniture() -> void:
	const TABLE := 0.78             # stops books: cover
	const LOW := 0.40               # body only; books pass over
	const TALL := 1.30

	# Library -- a reading table you have to walk around, into the shelves.
	_add_furniture(Rect2(140, 150, 180, 90), TABLE, "library_table")
	# Dining Room -- the long table. The room's whole job is to deny the middle.
	_add_furniture(Rect2(520, 150, 320, 80), TABLE, "dining_table")
	# Study -- a desk, which in a room this narrow is most of the floor.
	_add_furniture(Rect2(990, 140, 140, 70), TABLE, "desk")
	# Conservatory -- planting in the centre, a walk round the outside.
	_add_furniture(Rect2(1320, 140, 160, 110), LOW, "planter")

	# Kitchen -- counter down one wall, island off-centre, a lane between them.
	_add_furniture(Rect2(24, 560, 61, 260), TABLE, "counter")
	_add_furniture(Rect2(150, 660, 170, 90), TABLE, "island")

	# Entrance Hall -- the stair fills the south wall, the centre table splits
	# what is left, so the house's crossroads is never a clear run.
	_add_furniture(Rect2(700, 762, 220, 114), TALL, "stairs")
	_add_furniture(Rect2(760, 620, 100, 70), TABLE, "hall_table")

	# Drawing Room -- seating round the edge, middle deliberately clear. The
	# sofas are low, so books cross the room even when the body cannot.
	_add_furniture(Rect2(1075, 560, 120, 40), LOW, "sofa_n")
	_add_furniture(Rect2(1075, 800, 120, 40), LOW, "sofa_s")

	# Billiard Room -- the table, centred, with a squeeze down either side.
	_add_furniture(Rect2(1400, 655, 120, 100), TABLE, "billiards")

	# The two hearths stand just proud of their walls.
	_add_furniture(Rect2(24, 240, 12, 80), TALL, "hearth")
	_add_furniture(Rect2(1318, 745, 12, 80), TALL, "hearth")
	manor.build()
	if not Settings.FANCY_LIGHT:
		manor.set_shadows(false)

func _build_objects() -> void:
	# Placed so that every route through the house passes something. The
	# Gallery is covered end to end; each room keeps at least one piece within
	# reach of the line the furniture forces the body along.
	var defs := [
		# --- the Gallery: the fastest way across, and the most watched -------
		["box", 300, 410],          # north side, narrowing the west end
		["clock", 745, 408],        # long-case clock, clear of the Dining door it
		                            # used to stand in front of; its aura covers the
		                            # Dining and Hall doorways at once
		["box", 980, 474],          # south side, opposite the Hall openings
		["box", 1270, 410],
		["shelf", 1562, 442, -90],  # east end, firing the full length west

		# --- north range -----------------------------------------------------
		["shelf", 110, 35],         # Library, against the north wall
		["shelf", 300, 35],
		["box", 395, 300],          # Library, by the Dining door
		["shelf", 520, 35],         # Dining sideboard, north lane
		["box", 790, 60],           # north lane past the table
		["box", 640, 325],          # south lane, right where the Gallery door
		                            # puts you when the table turns you aside
		["shelf", 960, 35],         # Study
		["box", 1250, 62],          # Conservatory

		# --- south range -----------------------------------------------------
		["box", 115, 700],          # Kitchen, in the lane between counter and island
		["box", 492, 640],          # Scullery -- a 3.4 m service room, so one
		                            # box covers the whole of it
		["clock", 612, 600, 90],    # Entrance Hall
		["box", 980, 720],          # Hall, in the lane east of the stair
		["shelf", 1316, 700, -90],  # Drawing Room
		["box", 1420, 575],         # Billiard Room
	]
	for d in defs:
		var kind: String = d[0]
		var pos: Vector3 = Vector3(d[1], 0.0, d[2]) * Tuning.S
		var o: Possessable = null
		match kind:
			"box":
				o = ObjBox.new()
				o.setup(self, pos)
			"shelf":
				o = ObjBookshelf.new()
				o.setup(self, pos)
			"clock":
				var c := ObjClock.new()
				c.setup(self, pos)
				_clocks.append(c)
				o = c
		o.yaw = deg_to_rad(d[3]) if d.size() > 3 else 0.0
		o.net_index = objects.size()
		_by_net_index[o.net_index] = o
		objects.append(o)
		add_child(o)

	# Doors sit in four of the doorways cut above -- the ones whose loss hurts.
	# Each fills its own opening exactly, so `span` matches the gap in the wall.
	var doors := [
		[442, 165, true, 90.0],     # Library <-> Dining, cuts the north loop
		[645, 372, false, 90.0],    # Dining off the Gallery
		[1042, 605, true, 90.0],    # Hall <-> Drawing, cuts the south-east loop
		[572, 800, true, 80.0],     # the Scullery service door
	]
	for d in doors:
		var dr := ObjDoor.new()
		dr.setup_door(self, Vector3(d[0], 0.0, d[1]) * Tuning.S, d[2], d[3])
		dr.net_index = objects.size()
		_by_net_index[dr.net_index] = dr
		objects.append(dr)
		add_child(dr)

## Set before the node enters the tree to override device detection (used by
## the headless self-test to stand up a 4-player match without gamepads).
var forced_devices: Array[int] = []

## One ghost per corner wing, so nobody starts on top of anyone else.
const SPAWNS := [
	Vector3(200, 0, 200),       # Library
	Vector3(1400, 0, 200),      # Conservatory
	Vector3(200, 0, 800),       # Kitchen
	Vector3(1480, 0, 820),      # Billiard Room
	Vector3(760, 0, 120),       # Dining Room
	Vector3(1050, 0, 200),      # Study
	Vector3(900, 0, 640),       # Entrance Hall
	Vector3(1200, 0, 800),      # Drawing Room
]

func _build_players() -> void:
	if Net.is_online:
		_build_online_players()
		return
	if Match.has_bots():
		_build_bot_match()
		return
	# Two keyboard players always, plus one per connected gamepad, capped at 4.
	var devices: Array[int] = [
		PlayerInput.Device.KEYBOARD_WASD,
		PlayerInput.Device.KEYBOARD_ARROWS,
	]
	for pad in Input.get_connected_joypads():
		if devices.size() >= 4:
			break
		devices.append(pad)
	if not forced_devices.is_empty():
		devices = forced_devices

	for i in devices.size():
		var p := Player.new()
		p.setup(self, i, PlayerInput.new(devices[i]))
		p.position = (SPAWNS[i % SPAWNS.size()] as Vector3) * Tuning.S
		players.append(p)
		add_child(p)

## One human (unless we are only watching) and the rest bots, each with a role
## pair of its own so you meet all of them over an evening.
func _build_bot_match() -> void:
	var humans := 1 if Match.style == "solo" else 0
	var names := Match.BOT_NAMES.duplicate()
	names.shuffle()
	for i in humans + Match.bots:
		var p := Player.new()
		if i < humans:
			p.setup(self, i, PlayerInput.new(PlayerInput.Device.KEYBOARD_WASD))
			p.nick = "You"
			p.body_role_id = Match.body_role
			p.ghost_role_id = Match.ghost_role
		else:
			var bot := BotInput.new(self, Match.difficulty)
			p.setup(self, i, bot)
			bot.me = p
			p.nick = names[i - humans]
			p.body_role_id = Roles.body_roles().pick_random().id
			p.ghost_role_id = Roles.ghost_roles().pick_random().id
		p.position = (SPAWNS[i % SPAWNS.size()] as Vector3) * Tuning.S
		players.append(p)
		add_child(p)

## Online: exactly one player per peer, in the lobby's order, so every peer
## agrees on who is P1 without replicating it. Only the local one reads a
## keyboard; the rest are fed from the network on the host and are inert on
## clients.
func _build_online_players() -> void:
	var ids := Net.ordered_ids()
	for i in ids.size():
		var id: int = ids[i]
		var device := PlayerInput.Device.KEYBOARD_WASD if id == Net.local_id() \
			else PlayerInput.Device.NETWORK
		var p := Player.new()
		p.setup(self, i, PlayerInput.new(device))
		p.peer_id = id
		p.body_role_id = Net.players[id].get("body_role", "")
		p.ghost_role_id = Net.players[id].get("ghost_role", "")
		p.position = (SPAWNS[i % SPAWNS.size()] as Vector3) * Tuning.S
		players.append(p)
		add_child(p)

func _build_body() -> void:
	host_body = HostBody.new()
	host_body.setup(self)
	# In the Entrance Hall, as though it had just walked in: clear of the stair
	# and the centre table, and outside the hall clock's aura.
	host_body.position = Vector3(820.0, 0.0, 575.0) * Tuning.S
	add_child(host_body)

func _build_camera() -> void:
	camera = CameraRig.new()
	add_child(camera)
	camera.setup(self, viewer() != null)
	if attract:
		camera.backdrop()
	camera.make_current()
	var me := viewer()
	if me != null:
		me.input.third_person = true
	else:
		# Looking down on everything at once needs a brighter, clearer house.
		env.ambient_light_energy = 1.0
		env.tonemap_exposure = 1.7 if attract else 1.25
		env.fog_enabled = attract

## Re-read the camera knobs. Split out of construction so the Settings panel can
## call it on every slider tick and show the change against the real room.
func apply_camera() -> void:
	if camera != null and not camera.follow and not attract:
		camera.overview()

# ---------------------------------------------------------------------------
# Memory Fragments mode
# ---------------------------------------------------------------------------
#
# ai/notes/Memory Fragment System.md, in full:
#   - every player has their own set, so nobody competes for a pickup
#   - a fragment is visible only to its owner
#   - they can only be picked up while holding the body
#   - collected fragments are permanent; ejection takes nothing back
#   - placement is random, ONE PER ROOM, up to the count set in the lobby
#
# Collecting the set unlocks the front door; touching it ends the match
# (ai/notes/Escape System.md -- there is no escape channel, the door is instant).

const FRAGMENT_PICKUP := 0.9        # metres
const FRAGMENT_INSET := 45.0        # design units in from a room's corner

func _place_fragments() -> void:
	fragment_target = clampi(fragments_each(), 1, ROOMS.size())
	for p in players:
		var pool := ROOMS.duplicate()
		pool.shuffle()
		var spots: Array = []
		for i in mini(fragment_target, pool.size()):
			# Snapped to open floor: a corner can have a sofa in it.
			spots.append(nav.nearest_open(_fragment_spot(pool[i].rect)))
		fragments[p.index] = spots

## A walkable spot in a room. The layout deliberately puts furniture in the
## middle of rooms, so the inset corners are exactly where the body can go.
func _fragment_spot(rect: Rect2) -> Vector3:
	var inset := Vector2(
		minf(FRAGMENT_INSET, rect.size.x * 0.3),
		minf(FRAGMENT_INSET, rect.size.y * 0.3))
	var x: float = rect.position.x + (inset.x if randf() < 0.5 else rect.size.x - inset.x)
	var z: float = rect.position.y + (inset.y if randf() < 0.5 else rect.size.y - inset.y)
	return Vector3(x, 0.0, z) * Tuning.S

func _tick_fragments() -> void:
	var holder := current_body_player
	if holder == null:
		return
	var mine: Array = fragments.get(holder.index, [])
	for i in range(mine.size() - 1, -1, -1):
		if World.flat_dist(host_body.global_position, mine[i]) <= FRAGMENT_PICKUP:
			mine.remove_at(i)
			holder.fragments_held += 1
			push_log("%s %s a memory, %d of %d"
				% [holder.label(), vb(holder, "recovers", "recover"), holder.fragments_held, fragment_target])
	# Set complete: the front door opens, and touching it ends the match.
	if mine.is_empty() and holder.fragments_held >= fragment_target:
		if World.flat_dist(host_body.global_position, front_door) <= 1.4:
			winner = holder
			push_log("%s %s through the front door" % [holder.label(), vb(holder, "escapes", "escape")])

## The fragments this screen may show: your own while you are the body, and the
## body's while you are a ghost, since that is where it has to go next.
func fragments_for_local() -> Array:
	if current_body_player == null:
		return []
	var me := viewer()
	if not Net.is_online or is_server:
		return fragments.get(current_body_player.index, [])
	if me == null:
		return []
	return fragments.get(me.index, []) if me == current_body_player else _body_fragments

func _build_front_door() -> void:
	front_door = Vector3(640.0, 0.0, 862.0) * Tuning.S

## Markers for the fragments this screen is allowed to see. Rebuilt each frame
## rather than tracked, because online the set arrives in snapshots.
func _refresh_fragment_markers() -> void:
	var want: Array = fragments_for_local()
	while _frag_markers.size() < want.size():
		var m := _make_fragment()
		add_child(m)
		_frag_markers.append(m)
	for i in _frag_markers.size():
		var m: Node3D = _frag_markers[i]
		m.visible = i < want.size()
		if m.visible:
			var bob: float = sin(Time.get_ticks_msec() / 320.0 + i) * 0.12
			m.position = (want[i] as Vector3) + Vector3(0.0, 0.85 + bob, 0.0)
			m.rotation.y = Time.get_ticks_msec() / 700.0 + i
	# Picked one up: everybody hears it, which is the point of it being permanent.
	var held := 0
	for p in players:
		held += p.fragments_held
	if held > _seen_held:
		Sfx.at("fragment", host_body.global_position, 3.0, 0.0)
		Fx.burst(self, host_body.global_position + Vector3(0, 1, 0), Color(1.0, 0.8, 0.35), 40, 4.0, 0.16, 1.0, 1.0)
	_seen_held = held

var _seen_held := 0

## A shard of memory: glass, lit from inside, and visible through walls to
## anyone allowed to see it at all.
func _make_fragment() -> Node3D:
	var n := Node3D.new()
	var s := Sculpt.new()
	s.lathe(Sculpt.GLOW, Vector3.ZERO, [Vector2(0, -0.26), Vector2(0.13, 0.0), Vector2(0.13, 0.0), Vector2(0, 0.26)], Color(1.0, 0.72, 0.25), 5)
	for i in 3:
		var a := TAU * i / 3.0
		s.lathe(Sculpt.GLOW, Vector3(sin(a) * 0.2, -0.08, cos(a) * 0.2), [Vector2(0, -0.1), Vector2(0.045, 0.0), Vector2(0.045, 0.0), Vector2(0, 0.1)], Color(1.0, 0.86, 0.5), 5)
	s.node(n, Vector3.ZERO, false)
	Fx.glow_through(n, true, Color(1.0, 0.75, 0.3))
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.78, 0.4)
	l.light_energy = 1.1
	l.omni_range = 3.2
	n.add_child(l)
	return n
