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

func _ready() -> void:
	randomize()
	_build_environment()
	_build_room()
	_build_objects()
	_build_players()
	_build_body()
	_build_camera()
	_hud = HudLayer.new()
	_hud.world = self
	add_child(_hud)
	_pause = PauseMenu.new()
	_pause.world = self
	add_child(_pause)
	# Nobody starts as the body; the first possession is won, not given.
	_start_first_possession()

func _process(delta: float) -> void:
	if winner == null:
		elapsed += delta
		for p in players:
			if p.state == Player.State.BODY and p.body_time >= Tuning.WIN_BODY_SECONDS:
				winner = p
				push_log("%s WINS -- %ds of body time" % [p.label(), int(Tuning.WIN_BODY_SECONDS)])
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

func note_hit(from: Player, amount: float) -> void:
	if from != null:
		push_log("%s hits for %.0f" % [from.label(), amount], true)

func note_block(from: Player) -> void:
	var who := from.label() if from != null else "an object"
	push_log("%s BLOCKED %s" % [current_body_player.label(), who], true)

func push_log(line: String, quiet := false) -> void:
	log_lines.push_front({"text": line, "t": 4.0, "quiet": quiet})
	if log_lines.size() > 8:
		log_lines.resize(8)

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
		objects.append(dr)
		add_child(dr)

## Set before the node enters the tree to override device detection (used by
## the headless self-test to stand up a 4-player match without gamepads).
var forced_devices: Array[int] = []

func _build_players() -> void:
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

	# One ghost per corner wing, so nobody starts on top of anyone else.
	var spawns := [
		Vector3(200, 0, 200),       # Library
		Vector3(1400, 0, 200),      # Conservatory
		Vector3(200, 0, 800),       # Kitchen
		Vector3(1480, 0, 820),      # Billiard Room
	]
	for i in devices.size():
		var p := Player.new()
		p.setup(self, i, PlayerInput.new(devices[i]))
		p.position = (spawns[i % spawns.size()] as Vector3) * Tuning.S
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
