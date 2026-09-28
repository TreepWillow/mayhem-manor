class_name World
extends Node2D

## The hub. Builds the room, owns the players and the body, and runs the
## succession rule. Everything else holds a reference to this.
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

var exchanges := 0
var elapsed := 0.0

# Rolling feed for the HUD, so you can see what just happened.
var log_lines: Array = []

var _hud: HudLayer
var _clocks: Array[ObjClock] = []

func _ready() -> void:
	randomize()
	_build_room()
	_build_objects()
	_build_players()
	_build_body()
	_build_camera()
	_hud = HudLayer.new()
	_hud.world = self
	add_child(_hud)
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
	if Input.is_key_pressed(KEY_ESCAPE):
		get_tree().quit()

# ---------------------------------------------------------------------------
# Time scaling -- the Clock's aura slows everything inside it
# ---------------------------------------------------------------------------

func time_scale_at(pos: Vector2) -> float:
	for c in _clocks:
		if not is_instance_valid(c):
			continue
		if c.aura_active() and pos.distance_to(c.global_position) <= c.aura_radius():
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
		var dist := p.global_position.distance_to(host_body.global_position)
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
	var away := (host_body.global_position - best.global_position)
	if away.length_squared() < 1.0:
		away = Vector2.RIGHT.rotated(randf() * TAU)
	old.leave_body(away)

	var how := "%.0f dmg" % best_dmg if best_dmg > 0.0 else "nearest (no damage dealt)"
	push_log("%s takes the body from %s -- %s, enters at %d sanity"
		% [best.label(), old.label(), how, int(best.sanity)])
	_give_body_to(best)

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

func _add_wall(r: Rect2) -> void:
	var sb := StaticBody2D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	sb.position = r.position + r.size / 2.0
	var cs := CollisionShape2D.new()
	var shape := RectangleShape2D.new()
	shape.size = r.size
	cs.shape = shape
	sb.add_child(cs)
	add_child(sb)

	var vis := ColorRect.new()
	vis.color = Color(0.17, 0.15, 0.20)
	vis.position = r.position
	vis.size = r.size
	vis.z_index = 1
	vis.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(vis)

func _build_room() -> void:
	var w := Tuning.WALL
	var W := Tuning.ROOM_W
	var H := Tuning.ROOM_H
	# Outer shell
	_add_wall(Rect2(0, 0, W, w))
	_add_wall(Rect2(0, H - w, W, w))
	_add_wall(Rect2(0, 0, w, H))
	_add_wall(Rect2(W - w, 0, w, H))
	# A partition all the way across the middle, broken only by two doorways.
	# It has to reach both side walls or the doors control nothing.
	#   solid 24..404 | DOORWAY 404..524 | solid 524..824 | DOORWAY 824..944 | solid 944..1576
	var mid := H / 2.0 - w / 2.0
	_add_wall(Rect2(w, mid, 380, w))
	_add_wall(Rect2(524, mid, 300, w))
	_add_wall(Rect2(944, mid, W - w - 944, w))
	# Two pillars to break sightlines and give the box lunges something to miss.
	_add_wall(Rect2(420, 150, 70, 70))
	_add_wall(Rect2(1080, 660, 70, 70))

func _build_objects() -> void:
	# Three objects each side of the partition, so neither half is the safe half.
	var defs := [
		# north of the partition
		["box", Vector2(230, 200)],
		["shelf", Vector2(620, 150)],
		["box", Vector2(1330, 240)],
		# south of the partition
		["clock", Vector2(430, 640)],
		["box", Vector2(760, 700)],
		["shelf", Vector2(1180, 740)],
	]
	for d in defs:
		var kind: String = d[0]
		var pos: Vector2 = d[1]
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

	# Doors sit in the two gaps in the partition wall.
	var mid := Tuning.ROOM_H / 2.0
	for x in [Tuning.WALL + 440.0, Tuning.WALL + 860.0]:
		var dr := ObjDoor.new()
		dr.setup_door(self, Vector2(x, mid), false)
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

	var spawns := [
		Vector2(180, 180), Vector2(1420, 180),
		Vector2(180, 720), Vector2(1420, 720),
	]
	for i in devices.size():
		var p := Player.new()
		p.setup(self, i, PlayerInput.new(devices[i]))
		p.position = spawns[i % spawns.size()]
		players.append(p)
		add_child(p)

func _build_body() -> void:
	host_body = HostBody.new()
	host_body.setup(self)
	# Clear of every object -- notably outside the Clock's aura radius.
	host_body.position = Vector2(1000.0, 380.0)
	add_child(host_body)

func _build_camera() -> void:
	var cam := Camera2D.new()
	cam.position = Vector2(Tuning.ROOM_W / 2.0, Tuning.ROOM_H / 2.0)
	# Fit the whole room in a 1280x720 viewport.
	cam.zoom = Vector2(0.78, 0.78)
	cam.enabled = true
	add_child(cam)
