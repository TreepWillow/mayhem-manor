class_name World
extends Node3D

## The hub. Builds the room, owns the players and the body, and runs the
## succession rule. Everything else holds a reference to this.
##
## Third person when the screen is yours, overhead when it is shared (see
## scripts/camera_rig.gd). The simulation is 2.5D: everything moves on the floor
## of its own storey and every logic node's origin sits at that floor's height
## (0 in a house with one storey), so a distance check is a flat measurement, and
## things on different storeys are out of each other's reach. Height within a
## storey is presentation only -- meshes are lifted, origins are not.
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

## Seconds left of the look round before the match. Everybody can move, climb into
## things and change floors, but nothing can hurt, score or run down yet.
var prep := 0.0
var prep_ready := [0, 1]              # how many have asked to start, out of how many
var _ready_players := {}
const COUNTDOWN := 3.0                # never cut shorter than this

var tutorial: Tutorial = null
## Something on screen has to be clicked, though the match is still going.
var mouse_wanted := false

# Rolling feed for the HUD, so you can see what just happened.
var log_lines: Array = []

var _hud: HudLayer
var _pause: PauseMenu
var _clocks: Array[ObjClock] = []

## True on the host, and offline. Clients simulate nothing: they send input up
## and draw what comes back.
var is_server := true

const SNAPSHOT_HZ := 30.0
const INPUT_HZ := 60.0
## A guest's: plays the host's snapshots back smoothly, and corrects our own steps.
var view: NetView = null
var _input_timer := 0.0
var _input_held := 0
var _snapshot_timer := 0.0
## Dust dropped since the last snapshot, so clients can be told about it. The
## body's client is never sent ghost positions, and dust is the only thing it
## is allowed to see instead, so this cannot be left to client-side prediction.
var pending_dust: Array = []
## Shades' shadow clones: net id -> ShadowClone.
var clones := {}
var _next_clone := 1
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

var map := {}                         # the floor plan, from scripts/maps.gd
var floors: Array[FloorPlan] = []     # bottom to top; most houses have one
var stairs: Array[Stairs] = []
var rooms: Array = []                 # [{name, rect, storey}], all floors
var manors: Array[Manor] = []         # what each floor looks like
var manor: Manor                      # the first of them
var env: Environment
var nav: Nav

var _books: Array = []                # live Book nodes (server)
var _next_book_id := 1
var _client_books := {}               # net id -> MeshInstance3D (client)
var _frag_markers: Array = []

func _ready() -> void:
	Sfx.muted = attract
	is_server = (not Net.is_online) or Net.is_host
	if not is_server:
		view = NetView.new(self)
	Net.world = self
	if Net.is_online:
		Net.left.connect(_on_host_gone)
		Net.match_started.connect(_go_on.bind("res://scenes/main.tscn"))
		Net.lobby_returned.connect(_go_on.bind("res://scenes/lobby.tscn"))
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
	if not attract and not Match.tutorial and (Net.is_online or Match.style != "watch"):
		prep = Tuning.INTERMISSION
		prep_ready = [0, _who_must_be_ready()]
	if Match.tutorial and not attract and not Net.is_online:
		tutorial = Tutorial.new()
		tutorial.world = self
		add_child(tutorial)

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

# ---------------------------------------------------------------------------
# The look round before the match
# ---------------------------------------------------------------------------

func _who_must_be_ready() -> int:
	return players.filter(func(p): return not p.is_bot and not p.gone()).size() if Net.is_online else 1

func _tick_prep(delta: float) -> void:
	prep -= delta / Engine.time_scale         # real seconds, however slow the match is
	for i in _ready_players.keys():
		if players[i].gone():
			_ready_players.erase(i)
	prep_ready = [_ready_players.size(), _who_must_be_ready()]
	if prep_ready[0] >= prep_ready[1]:
		prep = minf(prep, COUNTDOWN)
	if prep <= 0.0:
		prep = 0.0
		for p in players:
			p.sanity = Tuning.SANITY_START
			p.damage_dealt = 0.0
			p.power.cd = [0.0, 0.0]

## Host: this player does not need any longer.
func ready_up(p: Player) -> void:
	if p != null and prep > 0.0:
		_ready_players[p.index] = true

func _unhandled_input(event: InputEvent) -> void:
	if prep <= COUNTDOWN or attract or menu_open():
		return
	if Binds.hit(event, "p1", "ready") or Binds.hit(event, "pad", "ready"):
		if is_server:
			ready_up(viewer() if viewer() != null else players[0])
		else:
			Net.say_ready()
		Sfx.ui("click")

var _prep_was := 0.0

## Ticks for the last three seconds, and a bell when it starts.
func _hear_countdown() -> void:
	if prep > 0.0 and prep <= COUNTDOWN and ceili(prep) != ceili(_prep_was):
		Sfx.ui("tick", -14.0)
	elif prep <= 0.0 and _prep_was > 0.0:
		Sfx.ui("toll", 0.0)
	_prep_was = prep

func menu_open() -> bool:
	return _pause != null and _pause.is_open()

func shake(amount: float, at: Vector3) -> void:
	if camera == null or viewer() == null or attract:
		return
	camera.shake(amount * clampf(1.2 - at.distance_to(camera.global_position) / 14.0, 0.0, 1.0))

var _was_won := false

## The parts of the picture that depend on whose eyes these are.
func _tick_presentation(delta: float) -> void:
	_hear_countdown()
	var me := viewer()
	offered = me.nearest_possessable() if me != null and me.state == Player.State.GHOST else null
	if me != null:
		# The body has a lantern and not much else; the dead see far, and cold.
		var body := me.state == Player.State.BODY
		var dark := body and dim_left > 0.0       # a Lamp has put its eyes out
		var k := 1.0 - exp(-(9.0 if dark else 3.0) * delta)
		var high := camera.overhead()             # further from everything, so clearer air
		env.fog_density = lerpf(env.fog_density, (0.10 if high else 0.42) if dark else (0.004 if high else (0.055 if body else 0.012)), k)
		env.fog_light_energy = lerpf(env.fog_light_energy, 0.15 if dark else 1.0, k)
		env.ambient_light_energy = lerpf(env.ambient_light_energy, 0.10 if dark else (0.42 if body else 0.72) + (0.35 if high else 0.0), k)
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
	for c in clones.values():
		if c.rising > 0.0:
			out.append({"key": "c%d" % c.net_id, "eta": c.rising, "dir": flat(host_body.global_position - c.position).normalized()})
	for p in players:
		if p.power.manifest > 0.0 and flat_dist(p.global_position, host_body.global_position) < Tuning.MANIFEST_RADIUS and p.power.manifest < 1.2:
			out.append({"key": "m%d/%d" % [p.index, p.power.manifests], "eta": p.power.manifest,
				"dir": flat(host_body.global_position - p.global_position).normalized()})
	for b in _books:
		if not is_instance_valid(b):
			continue
		var to := flat(host_body.global_position - b.global_position)
		var along: float = to.dot(b.dir)
		if level(b.global_position, host_body.global_position) and along > 0.0 and along < 6.0 and (to - b.dir * along).length() < 0.7:
			out.append({"key": "b%d" % b.net_id, "eta": along / Tuning.BOOK_SPEED, "dir": b.dir})
	return out

var _route := PackedVector3Array()
var _route_at := -1.0

## Memory Fragments: the walk the body still has ahead of it. Ghosts are allowed
## to know this -- seeing the body's fragments is what lets them pre-position.
func body_route() -> PackedVector3Array:
	if mode() != "fragments" or current_body_player == null:
		return PackedVector3Array()
	if absf(_awake_for - _route_at) > 0.25:
		_route_at = _awake_for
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

## A Poltergeist within reach keeps everybody's traps from running down.
func poltergeist_near(at: Vector3) -> bool:
	return players.any(func(p): return p.ghost_role_id == "poltergeist" and p.state != Player.State.BODY \
		and flat_dist(p.global_position, at) <= Tuning.HAUNT_RADIUS)

func spawn_clone(by: Player) -> void:
	for id in clones.keys():
		if clones[id].maker == by:          # one each
			clones[id].vanish()
			clones.erase(id)
	_add_clone(_next_clone, by, by.global_position)
	_next_clone += 1

func _add_clone(id: int, by: Player, at: Vector3) -> ShadowClone:
	var c := ShadowClone.new()
	c.setup(self, by, id, at)
	clones[id] = c
	add_child(c)
	return c

func nav_changed() -> void:
	if nav != null:
		nav.rebuild()

func _exit_tree() -> void:
	Engine.time_scale = 1.0          # menus run at their own pace
	if Net.world == self:
		Net.world = null

func _process(delta: float) -> void:
	if not attract:
		Engine.time_scale = Tuning.GAME_SPEED
	_age_dust(delta)
	for m in manors:
		m.flicker(delta)
	_awake_for += delta
	_show_floors()
	_tick_presentation(delta)
	if mode() == "fragments":
		_refresh_fragment_markers()
	if Net.is_online:
		if is_server:
			_snapshot_timer -= delta / Engine.time_scale     # a slow match is not a choppy one
			if _snapshot_timer <= 0.0:
				_snapshot_timer = 1.0 / SNAPSHOT_HZ
				_broadcast()
		else:
			view.play()
			_send_local_input(delta / Engine.time_scale)
	warp_cd = maxf(0.0, warp_cd - delta)
	dim_left = maxf(0.0, dim_left - delta)
	if not is_server:
		return
	if prep > 0.0:
		_tick_prep(delta)
	elif winner == null:
		elapsed += delta
		for o in objects.duplicate():
			if is_instance_valid(o):
				o.tick_haunt(delta)
		_tick_returns(delta)
		for id in clones.keys():
			if not clones[id].step(delta):
				clones[id].vanish()
				clones.erase(id)
		if mode() == "fragments":
			_tick_fragments(delta)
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

## Distance along the floor. Something on another storey is out of reach of
## everything, so it counts as further away than any house is wide; stairs are
## near both of the floors they join.
static func flat_dist(a: Vector3, b: Vector3) -> float:
	return plan_dist(a, b) + (0.0 if level(a, b) else 100.0)

## The same with no regard for storeys.
static func plan_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

## How far that is for a ghost, which goes through floors but not for nothing.
static func ghost_dist(a: Vector3, b: Vector3) -> float:
	return plan_dist(a, b) + absf(a.y - b.y) * 0.6

static func level(a: Vector3, b: Vector3) -> bool:
	return absf(a.y - b.y) < Tuning.STOREY * 0.6

## A direction, or a difference, with the height taken out.
static func flat(v: Vector3) -> Vector3:
	return Vector3(v.x, 0.0, v.z)

static func storey_of(y: float) -> int:
	return maxi(0, floori((y + 0.8) / Tuning.STOREY))

## The floor under `v`, which may be anything up to head height above it.
static func feet(v: Vector3) -> Vector3:
	return Vector3(v.x, storey_of(v.y) * Tuning.STOREY, v.z)

## The stairs somebody whose feet are at `p` is standing on, if any.
func stairs_under(p: Vector3) -> Stairs:
	for st in stairs:
		if st.covers(p) and absf(st.height(p) - p.y) < 0.9:
			return st
	return null

## `p` with its height put right for what it is standing on.
func grounded(p: Vector3) -> Vector3:
	var st := stairs_under(p)
	return feet(p) if st == null else Vector3(p.x, st.height(p), p.z)

## A place in the plan: Vector2(x, z), or Vector3(x, storey, z) in design units.
static func spot(v: Variant) -> Vector3:
	return Vector3(v.x, 0.0, v.y) * Tuning.S if v is Vector2 else Vector3(v.x * Tuning.S, v.y * Tuning.STOREY, v.z * Tuning.S)

# ---------------------------------------------------------------------------
# Which storeys are worth drawing
# ---------------------------------------------------------------------------

const SETTLES_IN := 20.0              # longer than any cooldown or timer a thing has
var _awake_for := 0.0

## The one the camera is on, and those it might see up or down the stairs into.
## Looking down from above, only the one you are on: the rest would be in the way.
func _show_floors() -> void:
	if floors.size() < 2 or camera == null or not camera.is_inside_tree():
		return
	var at := camera.global_position
	var me := viewer()
	if camera.overhead() and me != null:
		at = host_body.global_position if me.state == Player.State.BODY else me.global_position
	var here := clampi(storey_of(at.y), 0, floors.size() - 1)
	var show := [here]
	if not camera.overhead():
		if absf(at.y - here * Tuning.STOREY) > Manor.CEILING or at.y < here * Tuning.STOREY:
			show.append_array([here - 1, here + 1])            # half-way through a ceiling
		for st in stairs:
			if plan_dist(at, st.foot(-st.length / 2.0)) < 13.0:
				if st.from == here: show.append(here + 1)
				elif st.from + 1 == here: show.append(here - 1)
	for f in floors:
		manors[f.index].root.visible = f.index in show
	var trodden := storey_of(host_body.global_position.y)
	for o in objects:
		if is_instance_valid(o):
			var s := storey_of(o.position.y)
			# A ghost still sees the others glowing in there, floors or no floors.
			o.visible = s in show or (o.occupant != null and not viewer_is_body())
			# Nothing has to be kept moving where nobody is, once it has settled.
			if o.visible or s == trodden or o.occupant != null or o.haunter != null or o is ObjMirror:
				o.stirred = _awake_for
				o.set_process(true)
			elif _awake_for - o.stirred > SETTLES_IN:
				o.set_process(false)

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
	var first: Player = players[1 if Match.tutorial and players.size() > 1 else randi() % players.size()]
	if Net.is_online:          # decided in the lobby
		first = players[clampi(Net.config.get("starter", 0), 0, players.size() - 1)]
	_give_body_to(first)
	push_log("%s %s with the body" % [first.label(), vb(first, "starts", "start")])

func _give_body_to(p: Player) -> void:
	current_body_player = p
	recalling = 0.0
	p.enter_body()
	# Nobody wants to be ambushed by their own traps.
	for o in objects:
		if o.haunter == p and not o.sprung:
			o.unhaunt()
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
		if p == old or p.gone() or not may_hold_body(p):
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

## The lobby can keep NPCs as ghosts for good.
func may_hold_body(p: Player) -> bool:
	return not (Net.is_online and p.is_bot and not Net.config.get("bots_body", true))

## Host: somebody quit or lost their connection. The match goes on without them,
## and the body does not wait for a player who is not coming back.
func player_left(peer: int) -> void:
	for p in players:
		if p.peer_id != peer:
			continue
		p.input.net_move = Vector3.ZERO
		p.input.net_buttons = 0
		p.release_object()
		push_log("%s left the match" % p.lobby_name)
		if p == current_body_player:
			eject_body()

## The host has moved everybody on: another match, or back to the lobby.
func _go_on(scene: String) -> void:
	if get_tree().current_scene == self:
		get_tree().paused = false
		get_tree().change_scene_to_file(scene)

func quit_to_menu() -> void:
	get_tree().paused = false
	if Net.is_online:
		Net.leave()
	get_tree().change_scene_to_file(PauseMenu.MENU_SCENE)

## A client whose host has gone has nothing left to draw.
func _on_host_gone(reason: String) -> void:
	Net.last_notice = reason
	if get_tree().current_scene == self:
		get_tree().paused = false
		get_tree().change_scene_to_file(PauseMenu.MENU_SCENE)

## Drop a destroyed object from the world's registries. Anything that frees a
## Possessable must come through Possessable.destroy(), which calls this --
## otherwise `objects` keeps a dangling entry and the next ghost to press
## possess walks into a freed instance.
func forget_object(o: Possessable) -> void:
	_wrecked.append(o.net_index)
	if is_server:
		# Never at once: a guest has to hear that it went before it can come back.
		_returning[o.net_index] = maxf(1.5, Tuning.RESPAWN - o.used_for)
	for n in _news:
		n.erase(o.net_index)
	objects.erase(o)
	if o is ObjClock:
		_clocks.erase(o)
	nav_changed()

var _returning := {}                  # net_index -> seconds until it is built again

func _tick_returns(delta: float) -> void:
	if Tuning.RESPAWN <= 0.0:
		return
	for o in objects.duplicate():
		if is_instance_valid(o) and o.used_up():
			o.used_for += delta
			if o.used_for >= Tuning.RESPAWN:
				o.mend()
				if not o.is_queued_for_deletion():
					o.used_for = 0.0
	for i in _returning.keys():
		_returning[i] -= delta
		# Not on top of the body.
		if _returning[i] <= 0.0 and not (level(host_body.global_position, _spot_of(i)) and flat_dist(host_body.global_position, _spot_of(i)) < 2.4):
			_bring_back(i)

## Build a destroyed object again where the floor plan has it, under its old number.
func _bring_back(i: int) -> void:
	_wrecked.erase(i)
	_returning.erase(i)
	var o := _build_object(i)
	o.net_index = i
	_by_net_index[i] = o
	objects.append(o)
	add_child(o)
	nav_changed()
	welcome_back(o)

func welcome_back(o: Possessable) -> void:
	Sfx.at("release", o.global_position, -6.0)
	Fx.burst(self, o.global_position + Vector3(0, 0.9, 0), Color(0.75, 0.85, 1.0, 0.8), 24, 1.8, 0.14, 0.9, 1.2)

## Running totals for scripts/botsim.gd.
var stat_hits := 0
var stat_blocks := 0
var stat_by := {}                     # what did the damage
var stat_role := {}                   # and which Ghost Role was behind it

func room_at(pos: Vector3) -> String:
	for r in rooms:
		if r.storey == storey_of(pos.y) and (r.rect as Rect2).grow(12.0).has_point(Vector2(pos.x, pos.z) / Tuning.S):
			return r.name
	return ""

## What a hit is worth against this many ghosts. A shared screen plays as written.
func crowd() -> float:
	if not (Net.is_online or Match.has_bots()):
		return 1.0
	var ghosts := players.filter(func(p): return not p.gone()).size() - 1
	return pow(Tuning.CROWD / clampf(ghosts, 1.0, 7.0), Tuning.CROWD_EASE)

func note_hit(from: Player, amount: float, by := "") -> void:
	stat_hits += 1
	stat_by[by] = stat_by.get(by, 0.0) + amount
	if from != null:
		stat_role[from.ghost_role_id] = stat_role.get(from.ghost_role_id, 0.0) + amount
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
	puff.position = Vector3(pos.x + randf_range(-0.12, 0.12), pos.y + 0.22, pos.z + randf_range(-0.12, 0.12))
	add_child(puff)
	_dust.append({"node": puff, "t": Tuning.DUST_LIFETIME, "pos": pos})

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
		node.visible = body_may_see(d.pos)
		node.set_instance_shader_parameter("tone", Color(0.62, 0.60, 0.68, a * 0.34))

## The roof coming off must not tell the body what is going on in the next room.
## In any other view the walls are there to do this.
func body_may_see(at: Vector3, clear_of := 0.0) -> bool:
	if not viewer_is_body() or camera == null or not camera.overhead():
		return true
	var from := host_body.global_position
	var to := flat(from - at)
	if to.length() < clear_of + 0.6:
		return level(from, at)
	return open_between(from, at + to.normalized() * clear_of)

func book_landed(at: Vector3, kind := Book.BOOK) -> void:
	if kind == Book.PLATE or kind == Book.KNIFE:
		Sfx.at("dish_smash", at, -5.0, 0.15)
	else:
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

func _send_local_input(delta: float) -> void:
	var me := local_player()
	if me == null:
		return
	me.input.poll()
	var mv := me.input.move_vector()
	var aim := me.input.aim_dir(me.global_position, camera)
	if me.state == Player.State.GHOST:          # how far matters as well, to a Shade
		aim = flat(me.input.aim_spot(me.global_position, camera) - me.global_position)
	# A quick tap between two sends still has to reach the host.
	_input_held |= me.input.buttons_mask()
	_input_timer -= delta
	if _input_timer > 0.002:
		return
	_input_timer = maxf(_input_timer + 1.0 / INPUT_HZ, 0.0)
	view.sent(Net.send_input(Vector2(mv.x, mv.z), Vector2(aim.x, aim.z), _input_held, view.showing()))
	_input_held = 0

## Host: stash what a client says it is doing. Edge detection happens on the
## host when the input is polled, so a dropped packet costs a frame rather than
## sticking a button down.
func receive_input(peer: int, move: Vector2, aim: Vector2, buttons: int, n := 0, seeing := -1.0) -> void:
	for p in players:
		if p.peer_id == peer:
			p.input.net_move = Vector3(move.x, 0.0, move.y)
			if aim.length_squared() > 0.0001:
				p.input.net_aim = Vector3(aim.x, 0.0, aim.y).normalized()
			p.input.net_span = aim.length()
			p.input.net_buttons = buttons
			p.net_ack = n
			p.net_ack_at = NetView.now()
			p.net_behind = clampf((NetView.now() - seeing) / 1000.0, 0.0, 0.3) if seeing > 0.0 else 0.0
			return

func _broadcast() -> void:
	for i in range(_books.size() - 1, -1, -1):
		if not is_instance_valid(_books[i]):
			_books.remove_at(i)
	_news_beat += 1
	_broadcasting = true
	for id in Net.players:
		if id == Net.SERVER_ID:
			continue
		Net.send_snapshot(id, _snapshot_for(id))
	_broadcasting = false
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
		var hide := peer_is_body and p.state != Player.State.BODY and p.power.manifest <= 0.0
		var x := NAN
		var y := NAN
		var z := NAN
		if not hide:
			x = p.global_position.x
			y = p.global_position.y
			z = p.global_position.z
		ps.append([p.index, int(p.state), p.sanity, x, z, p.damage_dealt, p.body_time,
			p.fragments_held, p.power.manifest, y])

	var os := _news_of_objects(peer, peer_is_body)

	var ks := []
	for b in _books:
		if is_instance_valid(b):
			ks.append([b.net_id, b.global_position.x, b.global_position.z,
				atan2(b.dir.x, b.dir.z), b.kind, b.global_position.y])

	var ds := []
	for d in pending_dust:
		ds.append([d.x, d.z, d.y])

	# The body is told about a clone only once it has risen to strike.
	var cs := []
	for c in clones.values():
		if not peer_is_body or c.rising > 0.0:
			cs.append(c.net_state(peer_is_body))
	var mine := _player_for_peer(peer)

	# A fragment goes to exactly one client: its owner's. Nobody else's packet
	# ever contains it, so nobody else's client can be made to show it.
	var fs := []
	if mode() == "fragments":
		var owner := _player_for_peer(peer)
		if owner != null:
			for f in fragments.get(owner.index, []):
				fs.append([f.x, f.z, f.y])

	# Ghosts also see the fragments the BODY is after: that is what lets them get
	# ahead of it (ai/notes/Vision and Information.md).
	var bfs := []
	if mode() == "fragments" and not peer_is_body and current_body_player != null:
		for f in fragments.get(current_body_player.index, []):
			bfs.append([f.x, f.z, f.y])

	var body_idx := -1
	if current_body_player != null:
		body_idx = current_body_player.index
	var win_idx := -1
	if winner != null:
		win_idx = winner.index

	return {
		"b": [host_body.global_position.x, host_body.global_position.z,
			body_idx, host_body.invulnerable(), host_body.dodge_cooldown(), host_body.global_position.y],
		"p": ps, "o": os, "x": _wrecked, "k": ks, "d": ds, "w": win_idx,
		"f": fs, "ft": fragment_target, "bf": bfs, "fr": recalling, "dm": dim_left, "m": Net.config.match,
		"t": NetView.now(), "ack": [mine.net_ack, NetView.now() - mine.net_ack_at] if mine != null else [0, 0.0],
		"pr": [prep, prep_ready[0], prep_ready[1]], "c": cs, "a": mine.power.net_state() if mine != null else [],
	}

## Most furniture is doing nothing most of the time, and a big house has a great
## deal of it, so a guest is told about a thing for half a second after it changes
## (long enough to outlast lost packets) and otherwise only now and then.
const NEWS_MS := 500.0
const REMIND_EVERY := 15

var _wrecked := []                    # net_index of everything destroyed so far
var _news := [{}, {}]                 # as a ghost hears it, as the body does: net_index -> [row, changed at]
var _news_beat := 0
var _news_fresh := [-1, -1]
var _hears_as := {}                   # peer -> [as the body?, since when]

func _news_of_objects(peer: int, as_body: bool) -> Array:
	var ms := NetView.now()
	var news: Dictionary = _news[int(as_body)]
	if _news_fresh[int(as_body)] != _news_beat or not _broadcasting:
		_news_fresh[int(as_body)] = _news_beat
		for o in objects:
			if not is_instance_valid(o):
				continue
			var occ := -1
			if o.occupant != null:
				# The body is told something is in there, never who.
				occ = -2 if as_body else o.occupant.index
			var row := [o.net_index, occ, o.net_state()]
			if o.haunter != null:
				row.append_array([-1 if as_body else o.haunter.index, o.sprung])
			if not news.has(o.net_index):
				news[o.net_index] = [row, ms - NEWS_MS]       # not news, just new to us
			elif news[o.net_index][0] != row:
				news[o.net_index] = [row, ms]
	if not _hears_as.has(peer) or _hears_as[peer][0] != as_body:
		_hears_as[peer] = [as_body, ms]
	var all: bool = ms - _hears_as[peer][1] < NEWS_MS
	var out := []
	for i in news:
		var row: Array = news[i][0]
		# Somebody new to all this gets it a quarter at a time, what matters first,
		# or it would not fit in one packet.
		var fresh: bool = all and (row[1] != -1 or row.size() > 3 or (i + _news_beat) % 4 == 0)
		if fresh or ms - news[i][1] < NEWS_MS or (i + _news_beat) % REMIND_EVERY == 0:
			out.append(row)
	return out

var _broadcasting := false

func _player_for_peer(peer: int) -> Player:
	for p in players:
		if p.peer_id == peer:
			return p
	return null

func apply_snapshot(s: Dictionary) -> void:
	if is_server or players.is_empty():
		return

	var b: Array = s.b
	var own := local_player()
	current_body_player = _player_at(b[2])
	host_body.controller = current_body_player
	host_body.apply_net(b)

	for e in s.p:
		var p := _player_at(e[0])
		if p == null:
			continue
		if p == own and p.state != e[1]:        # not walking ourselves any more, or only now
			view.forget()
			p.led_until = NetView.now() + (450.0 if p.state == Player.State.BODY else 0.0)
		p.state = e[1] as Player.State
		p.sanity = e[2]
		p.net_hidden = is_nan(e[3])
		if not p.net_hidden and not p.leads_itself():
			p.global_position = Vector3(e[3], e[9], e[4])
		p.damage_dealt = e[5]
		p.body_time = e[6]
		p.fragments_held = e[7]
		p.power.manifest = e[8]

	for idx in _wrecked.duplicate():
		if not idx in s.x:
			_bring_back(idx)
	for e in s.o:
		var o = _by_net_index.get(e[0])
		if o == null or not is_instance_valid(o):
			continue
		var occ: int = e[1]
		o.net_anonymous = occ == -2
		o.occupant = _player_at(occ)
		o.apply_net(e[2])
		o.net_armed = e.size() > 3
		o.haunter = _player_at(e[3]) if o.net_armed else null
		o.sprung = o.net_armed and e[4]
	for idx in s.x:
		var o = _by_net_index.get(idx)
		if o != null and is_instance_valid(o) and not o.is_queued_for_deletion():
			o.destroy()

	fragment_target = s.get("ft", 0)
	var me := local_player()
	if me != null:
		var mine: Array = []
		for e in s.get("f", []):
			mine.append(Vector3(e[0], e[2], e[1]))
		fragments[me.index] = mine
		if not s.a.is_empty():
			me.power.apply_net(s.a)
	_apply_clones(s.c)
	_body_fragments.clear()
	for e in s.get("bf", []):
		_body_fragments.append(Vector3(e[0], e[2], e[1]))

	_apply_books(s.k)
	for d in s.d:
		spawn_dust(Vector3(d[0], d[2], d[1]))
	prep = s.pr[0]
	prep_ready = [s.pr[1], s.pr[2]]
	dim_left = s.get("dm", 0.0)
	recalling = s.get("fr", 0.0)
	winner = _player_at(s.w)

## Part-way from the snapshot on screen to the next one.
func blend_snapshots(a: Dictionary, b: Dictionary, f: float) -> void:
	if not host_body.leads_itself():
		host_body.global_position = NetView.between(a.b[0], a.b[1], b.b[0], b.b[1], f, a.b[5], b.b[5])
	for i in mini(a.p.size(), b.p.size()):
		var p := _player_at(a.p[i][0])
		if p != null and not is_nan(a.p[i][3]) and not p.leads_itself():
			p.global_position = NetView.between(a.p[i][3], a.p[i][4], b.p[i][3], b.p[i][4], f, a.p[i][9], b.p[i][9])
	for r in a.o:
		var o = _by_net_index.get(r[0])
		if o != null and is_instance_valid(o) and b.rows.has(r[0]):
			o.blend_net(r[2], b.rows[r[0]][2], f)
	for e in a.k:
		var node = _client_books.get(e[0])
		if node == null or not is_instance_valid(node):
			continue
		for q in b.k:
			if q[0] == e[0]:
				node.position = NetView.between(e[1], e[2], q[1], q[2], f, e[5], q[5])
	for e in a.c:
		if clones.has(e[0]):
			for q in b.c:
				if q[0] == e[0]:
					clones[e[0]].position = NetView.between(e[1], e[2], q[1], q[2], f, e[5], q[5])

func _player_at(idx: int) -> Player:
	if idx < 0 or idx >= players.size():
		return null
	return players[idx]

func _apply_clones(list: Array) -> void:
	var seen := {}
	for e in list:
		seen[e[0]] = true
		if not clones.has(e[0]):
			_add_clone(e[0], _player_at(e[3]), Vector3(e[1], e[5], e[2]))
		clones[e[0]].apply_net(e)
	for id in clones.keys():
		if not seen.has(id):
			clones[id].vanish()
			clones.erase(id)

## Books are drawn from the snapshot rather than simulated, so a client never
## disagrees with the host about whether one connected.
func _apply_books(list: Array) -> void:
	var seen := {}
	for e in list:
		var id: int = e[0]
		seen[id] = true
		var node: Node3D = _client_books.get(id)
		if node == null or not is_instance_valid(node):
			node = Book.make_model(Vector3(sin(e[3]), 0, cos(e[3])), e[4])
			node.set_meta("kind", e[4])
			add_child(node)
			_client_books[id] = node
		node.position = Vector3(e[1], e[5], e[2])
	for id in _client_books.keys():
		if not seen.has(id):
			var n = _client_books[id]
			if is_instance_valid(n):
				book_landed(n.global_position, n.get_meta("kind", 0))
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
	_at.walls.append(r)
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
	manors[_at.index].furnish(id, r)

func _add_block(r: Rect2, height: float) -> void:
	_at.solids.append(r)
	var centre_du := r.position + r.size / 2.0
	var size := Vector3(r.size.x * Tuning.S, height, r.size.y * Tuning.S)

	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = Vector3(centre_du.x * Tuning.S, _at.base, centre_du.y * Tuning.S)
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
		_at.doorways.append({"rect": Rect2(g.x, z, g.y - g.x, Tuning.WALL_DU), "vertical": false})
	for run in _solid_runs(from_x, to_x, gaps):
		_add_wall(Rect2(run.x, z, run.y - run.x, Tuning.WALL_DU))

## A wall running north-south at `x`, with doorway gaps given as z spans.
func _wall_v(x: float, from_z: float, to_z: float, gaps: Array = []) -> void:
	for g in gaps:
		_at.doorways.append({"rect": Rect2(x, g.x, Tuning.WALL_DU, g.y - g.x), "vertical": true})
	for run in _solid_runs(from_z, to_z, gaps):
		_add_wall(Rect2(x, run.x, Tuning.WALL_DU, run.y - run.x))

# ---------------------------------------------------------------------------
# The manor: whichever plan scripts/maps.gd has under this match's map
# ---------------------------------------------------------------------------

func map_id() -> String:
	if Net.is_online:
		return Net.config.get("map", "manor")
	return "manor" if attract else Match.map

func _build_room() -> void:
	map = Maps.get_map(map_id())
	for q in map.get("stairs", []):
		stairs.append(Stairs.new(q))
	for q in Maps.storeys(map):
		var f := FloorPlan.new()
		f.index = floors.size()
		f.base = f.index * Tuning.STOREY
		f.plan = q
		for r in q.rooms:
			var room: Dictionary = r.duplicate()
			room["storey"] = f.index
			f.rooms.append(room)
		for st in stairs:
			if st.from == f.index: f.open_above.append(st.rect)
			elif st.from + 1 == f.index: f.holes.append(st.rect)
		f.solids.append_array(f.holes + f.open_above)
		floors.append(f)
		rooms.append_array(f.rooms)
		manors.append(Manor.new(self, f))
	manor = manors[0]
	for f in floors:
		_build_floor(f)
	for st in stairs:
		st.build(self)
	if not Settings.FANCY_LIGHT:
		set_shadows(false)

func set_shadows(on: bool) -> void:
	for m in manors:
		m.set_shadows(on)

var _at: FloorPlan                    # the storey being built

func _build_floor(f: FloorPlan) -> void:
	_at = f
	var W := Tuning.ROOM_W_DU
	var H := Tuning.ROOM_H_DU
	var t := Tuning.WALL_DU
	_add_wall(Rect2(0, 0, W, t))
	_add_wall(Rect2(0, H - t, W, t))
	_add_wall(Rect2(0, 0, t, H))
	_add_wall(Rect2(W - t, 0, t, H))
	for q in f.plan.walls_h:
		_wall_h(q[0], q[1], q[2], q[3])
	for q in f.plan.walls_v:
		_wall_v(q[0], q[1], q[2], q[3])
	# Static pieces decide where the body is allowed to walk, which is what puts
	# it inside the reach of the things that are possessable.
	for q in f.plan.furniture:
		_add_furniture(q[0], q[1], q[2])
	manors[f.index].build()
	if f.index > 0:
		_slab(f)

## The floor of an upper storey, which is the ceiling of the one below. Nobody
## walks on it, but cameras and attacks stop at it.
func _slab(f: FloorPlan) -> void:
	var thick := Tuning.STOREY - Tuning.WALL_HEIGHT
	for r in FloorPlan.minus(Rect2(0, 0, Tuning.ROOM_W_DU, Tuning.ROOM_H_DU), f.holes):
		var sb := StaticBody3D.new()
		sb.collision_layer = Stairs.SLAB
		sb.collision_mask = 0
		var c: Vector2 = r.get_center() * Tuning.S
		sb.position = Vector3(c.x, f.base - thick / 2.0, c.y)
		var cs := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(r.size.x * Tuning.S, thick, r.size.y * Tuning.S)
		cs.shape = box
		sb.add_child(cs)
		add_child(sb)

static func make_object(kind: String) -> Possessable:
	match kind:
		"box": return ObjBox.new()
		"chair": return ObjChair.new()
		"barrel": return ObjBarrel.new()
		"rug": return ObjRug.new()
		"shelf": return ObjBookshelf.new()
		"dresser": return ObjDresser.new()
		"dishes": return ObjDishes.new()
		"window": return ObjWindow.new()
		"doll": return ObjDoll.new()
		"candle": return ObjCandle.new()
		"painting": return ObjPainting.new()
		"mirror": return ObjMirror.new()
		"clock": return ObjClock.new()
		"lamp": return ObjLamp.new()
		"piano": return ObjPiano.new()
	push_error("no such object: " + kind)
	return null

func _build_objects() -> void:
	for f in floors:
		for d in f.plan.objects:
			_orders.append([d, spot(Vector3(d[1], f.index, d[2])), false])
			_enlist(_build_object(_orders.size() - 1))
		for d in f.plan.doors:
			_orders.append([d, spot(Vector3(d[0], f.index, d[1])), true])
			_enlist(_build_object(_orders.size() - 1))

var _orders := []                     # net_index -> [its line in the floor plan, where, a door?]

func _spot_of(i: int) -> Vector3:
	return _orders[i][1]

func _build_object(i: int) -> Possessable:
	var d: Array = _orders[i][0]
	if _orders[i][2]:
		var dr := ObjDoor.new()
		dr.setup_door(self, _spot_of(i), d[2], d[3])
		return dr
	var o := make_object(d[0])
	o.yaw = deg_to_rad(d[3]) if d.size() > 3 else 0.0
	o.extra = d[4] if d.size() > 4 else ""
	o.setup(self, _spot_of(i))
	if o is ObjClock:
		_clocks.append(o)
	return o

func _enlist(o: Possessable) -> void:
	o.net_index = objects.size()
	_by_net_index[o.net_index] = o
	objects.append(o)
	add_child(o)

# ---------------------------------------------------------------------------
# What moving furniture needs to know about the house
# ---------------------------------------------------------------------------

## Slide a circle of radius `r` back out of anything solid it has got into.
func push_out(p: Vector3, r: float) -> Vector3:
	var q := Vector2(p.x, p.z) / Tuning.S
	var rad := r / Tuning.S
	var storey := clampi(storey_of(p.y), 0, floors.size() - 1)
	var blocks: Array = floors[storey].solids.duplicate()
	for o in objects:
		if is_instance_valid(o) and o is ObjDoor and storey_of(o.position.y) == storey and not (o as ObjDoor).open:
			blocks.append((o as ObjDoor).leaf_rect())
	for pass_ in 2:
		for b in blocks:
			var near := q.clamp(b.position, b.end)
			var gap := q - near
			if near != q:
				if gap.length() < rad:
					q = near + gap.normalized() * rad
			else:
				# Right inside it: out through the nearest side.
				var out := [q.x - b.position.x, b.end.x - q.x, q.y - b.position.y, b.end.y - q.y]
				match out.find(out.min()):
					0: q.x = b.position.x - rad
					1: q.x = b.end.x + rad
					2: q.y = b.position.y - rad
					3: q.y = b.end.y + rad
	return Vector3(q.x * Tuning.S, p.y, q.y * Tuning.S)

## Nothing solid between two spots at chest height. Glass, flame and shockwaves
## do not go through walls.
func open_between(a: Vector3, b: Vector3) -> bool:
	# Just above a metre: at exactly one, the ray skims the top of the piano it
	# starts from and never gets out.
	if not level(a, b):
		return false
	var up := Vector3(0, 1.15, 0)
	var q := PhysicsRayQueryParameters3D.create(a + up, b + up, 2 | Stairs.SLAB)
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

## Seconds before a mirror or painting will take the body again, so it is not
## bounced straight back.
var warp_cd := 0.0

func warp_body(to: Vector3) -> void:
	warp_cd = 1.6
	host_body.global_position = nav.nearest_open(feet(to))
	host_body.velocity = Vector3.ZERO

## The Lamp's doing: how long the body can barely see for.
var dim_left := 0.0

## Set before the node enters the tree to override device detection (used by
## the headless self-test to stand up a 4-player match without gamepads).
var forced_devices: Array[int] = []

## One ghost per corner of the house, so nobody starts on top of anyone else.
func _spawn(i: int) -> Vector3:
	return spot(map.spawns[i % map.spawns.size()])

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
		p.position = _spawn(i)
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
			if Match.tutorial:                # it stands still and does as it is told
				p.setup(self, i, PlayerInput.new(PlayerInput.Device.NETWORK))
			else:
				var bot := BotInput.new(self, Match.difficulty)
				p.setup(self, i, bot)
				bot.me = p
			p.nick = names[i - humans]
			p.is_bot = true
			p.body_role_id = Roles.body_roles().pick_random().id
			p.ghost_role_id = Roles.ghost_roles().pick_random().id
		p.position = _spawn(i)
		players.append(p)
		add_child(p)

## Online: one player per peer, in the lobby's order, then any NPCs, so every peer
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
		p.lobby_name = Net.players[id].name
		p.nick = "You" if id == Net.local_id() else p.lobby_name
		p.position = _spawn(i)
		players.append(p)
		add_child(p)
	# NPCs sit after the people. The host plays them; to a client they are one
	# more ghost that the network moves.
	for b in Net.config.get("bot_list", []):
		var p := Player.new()
		var bot := BotInput.new(self, Net.config.get("bot_skill", 1)) if is_server else null
		p.setup(self, players.size(), bot if bot != null else PlayerInput.new(PlayerInput.Device.NETWORK))
		if bot != null:
			bot.me = p
		p.is_bot = true
		p.nick = b.name
		p.body_role_id = b.body_role
		p.ghost_role_id = b.ghost_role
		p.position = _spawn(players.size())
		players.append(p)
		add_child(p)

func _build_body() -> void:
	host_body = HostBody.new()
	host_body.setup(self)
	host_body.position = spot(map.body)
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
	fragment_target = clampi(fragments_each(), 1, rooms.size())
	for p in players:
		var pool := rooms.duplicate()
		pool.shuffle()
		var spots: Array = []
		for i in mini(fragment_target, pool.size()):
			# Snapped to open floor: a corner can have a sofa in it.
			spots.append(nav.nearest_open(_fragment_spot(pool[i].rect) + Vector3(0, pool[i].storey * Tuning.STOREY, 0)))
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

## Seconds spent beside the memory the body is recovering. Everyone may see this:
## it is happening in front of them.
var recalling := 0.0

func _tick_fragments(delta: float) -> void:
	var holder := current_body_player
	if holder == null:
		return
	var beside := false
	var mine: Array = fragments.get(holder.index, [])
	for i in range(mine.size() - 1, -1, -1):
		if World.flat_dist(host_body.global_position, mine[i]) <= FRAGMENT_PICKUP:
			beside = true
			recalling += delta * time_scale_at(host_body.global_position)
			if recalling < Tuning.FRAGMENT_TIME:
				break
			recalling = 0.0
			mine.remove_at(i)
			holder.fragments_held += 1
			push_log("%s %s a memory, %d of %d"
				% [holder.label(), vb(holder, "recovers", "recover"), holder.fragments_held, fragment_target])
	if not beside:                    # stepping out of the way of something is not starting again
		recalling = maxf(0.0, recalling - delta)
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
	for f in floors:
		if f.plan.has("front"):
			var d: Array = f.plan.front
			front_door = manors[f.index].on_wall(d[0], d[1], d[2]) * Vector3(0, 0, 0.35) + Vector3(0, f.base, 0)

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
