class_name World
extends Node3D

## The hub. Builds the room, owns the players and the body, and runs the
## succession rule. Everything else holds a reference to this.
##
## 3D with a top-down camera. The simulation is strictly 2.5D: everything moves
## on the XZ plane and every logic node's origin sits at y = 0, so a distance
## check is a flat floor measurement exactly as it was in the 2D build. Height
## is presentation only -- meshes are lifted, origins are not.
##
## Screen mapping is deliberately identical to the 2D build: +X is right and
## +Z is down the screen, so WASD and the mouse read the same way they did.
##
## Deliberately NOT built (see ai/notes/Prototype Scope Proposal.md):
##   body/ghost roles, memory fragments, the escape, haunting, lobby settings,
##   networking. The prototype exists to answer one question: is the
##   body <-> ghost rotation fun once the Sanity economy actually cycles?

var players: Array[Player] = []
var objects: Array[Possessable] = []
var host_body: HostBody = null
var current_body_player: Player = null
var winner: Player = null

## The top-down camera. Ghosts aiming with a mouse raycast through it.
var camera: Camera3D = null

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
var front_door := Vector3.ZERO

## Everything solid the floor plan put down, in design units, for the bots' grid.
var solid_rects: Array[Rect2] = []
var nav: Nav

var _books: Array = []                # live Book nodes (server)
var _next_book_id := 1
var _client_books := {}               # net id -> MeshInstance3D (client)
var _frag_markers: Array = []

func _ready() -> void:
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
	_hud = HudLayer.new()
	_hud.world = self
	add_child(_hud)
	_pause = PauseMenu.new()
	_pause.world = self
	add_child(_pause)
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
					push_log("%s WINS -- %ds of body time"
						% [p.label(), int(Tuning.WIN_BODY_SECONDS)])
	if Input.is_key_pressed(KEY_R) and winner != null:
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
	push_log("%s starts with the body" % first.label())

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
		push_log("no successor -- %s keeps the body" % old.label())
		_give_body_to(old)
		return

	# Launch the outgoing player clear of the body, away from the incoming one.
	var away := flat(host_body.global_position - best.global_position)
	if away.length_squared() < 0.0001:
		var a := randf() * TAU
		away = Vector3(cos(a), 0.0, sin(a))
	old.leave_body(away)

	var how := "%.0f dmg" % best_dmg if best_dmg > 0.0 else "nearest (no damage dealt)"
	push_log("%s takes the body from %s -- %s, enters at %d sanity"
		% [best.label(), old.label(), how, int(best.sanity)])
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
	var puff := Vis.sphere(Tuning.DUST_SIZE, Color(0.85, 0.85, 0.95, 0.45), true)
	puff.position = Vector3(pos.x, 0.12, pos.z)
	add_child(puff)
	_dust.append({"node": puff, "t": Tuning.DUST_LIFETIME, "pos": flat(pos)})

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
	var viewer_is_body := current_body_player != null \
		and current_body_player.peer_id == peer

	var ps := []
	for p in players:
		var hide := viewer_is_body and p.state != Player.State.BODY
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
			occ = -2 if viewer_is_body else o.occupant.index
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
		"f": fs, "ft": fragment_target,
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
			node = Vis.box(Vector3(0.3, 0.1, 0.22), Color(0.85, 0.78, 0.62))
			add_child(node)
			_client_books[id] = node
		node.position = Vector3(e[1], Tuning.PROJECTILE_Y, e[2])
		node.rotation.y = e[3]
	for id in _client_books.keys():
		if not seen.has(id):
			var n = _client_books[id]
			if is_instance_valid(n):
				n.queue_free()
			_client_books.erase(id)

# ---------------------------------------------------------------------------
# Construction
# ---------------------------------------------------------------------------

## Ambient light plus one angled sun. The sun is the whole reason to be in 3D
## here: it puts a shadow on the floor beside every object, which is what makes
## a top-down view read as solid rather than as flat shapes.
func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.05, 0.04, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.62, 0.60, 0.78)
	env.ambient_light_energy = 0.55
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52.0, -38.0, 0.0)
	sun.light_energy = 1.15
	sun.light_color = Color(1.0, 0.96, 0.88)
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 60.0
	add_child(sun)

## Rects are in design units (the 2D build's pixel space) because the layout
## reads better that way; the conversion to metres happens here, once.
func _add_wall(r: Rect2) -> void:
	_add_block(r, Tuning.WALL_HEIGHT, Color(0.26, 0.23, 0.31), 2)

## Manor furniture: solid, but not a wall.
##
## Height is load-bearing, not decoration. Books fly at PROJECTILE_Y, so a piece
## taller than that stops them and becomes cover, while anything lower blocks
## the body and lets the books pass over. That is the whole difference between
## hiding behind the dining table and vaulting past a chaise.
func _add_furniture(r: Rect2, height: float, col: Color) -> void:
	_add_block(r, height, col, 2)

func _add_block(r: Rect2, height: float, col: Color, layer: int) -> void:
	solid_rects.append(r)
	var centre_du := r.position + r.size / 2.0
	var size := Vector3(r.size.x * Tuning.S, height, r.size.y * Tuning.S)

	var sb := StaticBody3D.new()
	sb.collision_layer = layer
	sb.collision_mask = 0
	sb.position = Vector3(centre_du.x * Tuning.S, 0.0, centre_du.y * Tuning.S)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = size.y / 2.0
	sb.add_child(cs)
	var mesh := Vis.box(size, col)
	mesh.position.y = size.y / 2.0
	sb.add_child(mesh)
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
	for run in _solid_runs(from_x, to_x, gaps):
		_add_wall(Rect2(run.x, z, run.y - run.x, Tuning.WALL_DU))

## A wall running north-south at `x`, with doorway gaps given as z spans.
func _wall_v(x: float, from_z: float, to_z: float, gaps: Array = []) -> void:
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

func _build_floor() -> void:
	var size := Vector3(Tuning.ROOM_W, 0.2, Tuning.ROOM_H)
	var base := Vis.box(size, Color(0.10, 0.09, 0.12))
	base.position = Vector3(Tuning.ROOM_W / 2.0, -size.y / 2.0, Tuning.ROOM_H / 2.0)
	add_child(base)

	# One tinted patch and one dim name per room. From directly above, a single
	# flat floor turns a floor plan into a maze; the tints are what let you say
	# "it went into the Scullery" instead of "it went left".
	for r in ROOMS:
		var rect: Rect2 = r.rect
		var patch := Vis.box(Vector3(rect.size.x * Tuning.S, 0.04, rect.size.y * Tuning.S), r.tint)
		var centre := rect.position + rect.size / 2.0
		patch.position = Vector3(centre.x * Tuning.S, 0.01, centre.y * Tuning.S)
		patch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(patch)

		var tag := Vis.label(r.name, Color(1, 1, 1, 0.16), 1.1)
		tag.position = Vector3(centre.x * Tuning.S, 0.06, centre.y * Tuning.S)
		add_child(tag)

func _build_room() -> void:
	_build_floor()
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

	const WOOD := Color(0.34, 0.24, 0.17)
	const DARK_WOOD := Color(0.29, 0.20, 0.14)
	const SOFT := Color(0.30, 0.25, 0.33)
	const GREEN := Color(0.21, 0.32, 0.23)

	# Library -- a reading table you have to walk around, into the shelves.
	_add_furniture(Rect2(140, 150, 180, 90), TABLE, WOOD)
	# Dining Room -- the long table. The room's whole job is to deny the middle.
	_add_furniture(Rect2(520, 150, 320, 80), TABLE, WOOD)
	# Study -- a desk, which in a room this narrow is most of the floor.
	_add_furniture(Rect2(990, 140, 140, 70), TABLE, DARK_WOOD)
	# Conservatory -- planting in the centre, a walk round the outside.
	_add_furniture(Rect2(1320, 140, 160, 110), LOW, GREEN)

	# Kitchen -- counter down one wall, island off-centre, a lane between them.
	_add_furniture(Rect2(30, 560, 55, 260), TABLE, DARK_WOOD)
	_add_furniture(Rect2(150, 660, 170, 90), TABLE, WOOD)

	# Entrance Hall -- the stair fills the south wall, the centre table splits
	# what is left, so the house's crossroads is never a clear run.
	_add_furniture(Rect2(700, 762, 220, 110), TALL, DARK_WOOD)
	_add_furniture(Rect2(760, 620, 100, 70), TABLE, WOOD)

	# Drawing Room -- seating round the edge, middle deliberately clear. The
	# sofas are low, so books cross the room even when the body cannot.
	_add_furniture(Rect2(1075, 560, 120, 40), LOW, SOFT)
	_add_furniture(Rect2(1075, 800, 120, 40), LOW, SOFT)

	# Billiard Room -- the table, centred, with a squeeze down either side.
	_add_furniture(Rect2(1400, 655, 120, 100), TABLE, GREEN)

func _build_objects() -> void:
	# Placed so that every route through the house passes something. The
	# Gallery is covered end to end; each room keeps at least one piece within
	# reach of the line the furniture forces the body along.
	var defs := [
		# --- the Gallery: the fastest way across, and the most watched -------
		["box", 300, 410],          # north side, narrowing the west end
		["clock", 640, 408],        # long-case clock; its aura covers the
		                            # Dining and Hall doorways at once
		["box", 980, 474],          # south side, opposite the Hall openings
		["box", 1270, 410],
		["shelf", 1540, 442],       # east end, firing the full length west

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
		["clock", 620, 600],        # Entrance Hall
		["box", 980, 720],          # Hall, in the lane east of the stair
		["shelf", 1300, 700],       # Drawing Room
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

## Straight down over the middle of the room, framing all 40 x 22.5 m of it.
## Perspective rather than orthographic on purpose: the slight lean on objects
## near the screen edge is what tells you they have height.
func _build_camera() -> void:
	camera = Camera3D.new()
	camera.far = 200.0
	add_child(camera)
	apply_camera()

## Re-read the camera knobs. Split out of construction so the Settings panel can
## call it on every slider tick and show the change against the real room.
func apply_camera() -> void:
	if camera == null:
		return
	var centre := Vector3(Tuning.ROOM_W / 2.0, 0.0, Tuning.ROOM_H / 2.0)
	var tilt := deg_to_rad(Tuning.CAM_TILT_DEG)
	camera.fov = Tuning.CAM_FOV
	# Pivot back around the room centre, so any tilt keeps the room framed.
	camera.position = centre + Vector3(0.0, cos(tilt), sin(tilt)) * Tuning.CAM_HEIGHT
	camera.rotation = Vector3(-PI / 2.0 + tilt, 0.0, 0.0)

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
			push_log("%s recovers a memory -- %d of %d"
				% [holder.label(), holder.fragments_held, fragment_target])
	# Set complete: the front door opens, and touching it ends the match.
	if mine.is_empty() and holder.fragments_held >= fragment_target:
		if World.flat_dist(host_body.global_position, front_door) <= 1.4:
			winner = holder
			push_log("%s ESCAPES through the front door" % holder.label())

func fragments_for_local() -> Array:
	# Online a client is only ever sent its own; offline, where one screen shows
	# everything anyway, the useful set is whoever currently holds the body.
	var me := viewer()
	if Net.is_online or me != null:
		return fragments.get(me.index, []) if me != null else []
	if current_body_player == null:
		return []
	return fragments.get(current_body_player.index, [])

func _build_front_door() -> void:
	front_door = Vector3(640.0, 0.0, 862.0) * Tuning.S
	var frame := Vis.box(Vector3(2.6, 2.0, 0.35), Color(0.55, 0.40, 0.20))
	frame.position = front_door + Vector3(0.0, 1.0, 0.25)
	add_child(frame)
	var tag := Vis.label("Front Door", Color(1.0, 0.85, 0.55, 0.55), 0.85)
	tag.position = front_door + Vector3(0.0, 2.4, 0.0)
	add_child(tag)

## Markers for the fragments this screen is allowed to see. Rebuilt each frame
## rather than tracked, because online the set arrives in snapshots.
func _refresh_fragment_markers() -> void:
	var want: Array = fragments_for_local()
	while _frag_markers.size() < want.size():
		var m := Vis.sphere(0.22, Color(1.0, 0.88, 0.45, 0.85), true)
		add_child(m)
		_frag_markers.append(m)
	for i in _frag_markers.size():
		var m: Node3D = _frag_markers[i]
		m.visible = i < want.size()
		if m.visible:
			var bob: float = sin(Time.get_ticks_msec() / 320.0 + i) * 0.12
			m.position = (want[i] as Vector3) + Vector3(0.0, 0.85 + bob, 0.0)
