class_name BotInput
extends PlayerInput

## An NPC player.
##
## A bot is an input device, not a different kind of player: it presses the same
## buttons through the same edge detection, so every rule, cooldown and
## role applies to it without exception and nothing else in the game needs to
## know it is not a person.
##
## It plays by the information rules too (ai/notes/Vision and Information.md):
##   as a GHOST it knows where the body is, because ghosts do;
##   as the BODY it reads only what a body can see -- that an object nearby is
##   haunted (never by whom), dust trails, wind-ups and books in flight.

const SKILL := [
	# Timid: slow to notice, sprays, rarely dodges.
	{"think": 0.55, "react": 0.30, "dodge": 0.25, "aim": 0.34, "lead": 0.25,
	 "wait": Vector2(0.7, 1.7), "run": 0.35, "sight": 6.0},
	# Restless: a decent player having an ordinary evening.
	{"think": 0.32, "react": 0.17, "dodge": 0.52, "aim": 0.15, "lead": 0.75,
	 "wait": Vector2(0.25, 0.8), "run": 0.65, "sight": 9.0},
	# Vengeful: reads you, leads you, and is usually already in the furniture.
	{"think": 0.18, "react": 0.08, "dodge": 0.80, "aim": 0.05, "lead": 1.0,
	 "wait": Vector2(0.03, 0.25), "run": 0.9, "sight": 12.0},
]

var world: World
var me: Player
var skill: Dictionary

var _want := [false, false, false, false, false, false]
var _move := Vector3.ZERO
var _aim := Vector3.RIGHT
var _think := 0.0

# --- ghost ---
var target: Possessable = null
var _run := false
var _via: ObjMirror = null     # the mirror we mean to walk into, if that is quicker
var _hold_fire := 0.0          # a beat between "I could hit them" and doing it
var _useless := 0.0            # how long this furniture has had nothing to do
var _patience := 2.0
var _promise := 0.0            # how good `target` looked when we chose it
var _left: Possessable = null  # what we just climbed out of, and for how long
var _left_for := 0.0           # it stays unattractive

# --- body ---
var _goal := Vector3.INF
var _path := PackedVector3Array()
var _step := 0
var _linger := 0.0
var _seen := {}                # attack key -> whether we decided to dodge it
var _dodge_in := -1.0
var _dodge_dir := Vector3.ZERO
var _last_pos := Vector3.ZERO
var _stuck := 0.0

func _init(p_world: World, difficulty: int) -> void:
	super(Device.BOT)
	world = p_world
	skill = SKILL[clampi(difficulty, 0, SKILL.size() - 1)]
	_think = randf() * 0.4

func move_vector() -> Vector3:
	return _move

## Ghosts cut through walls, so a bot is forever brushing past mirrors by accident.
func wants_mirror(m: ObjMirror) -> bool:
	return m == _via

func aim_dir(_origin: Vector3, _cam: Camera3D) -> Vector3:
	return _aim

func poll() -> void:
	for i in A_COUNT:
		_prev[i] = _held[i]
		_want[i] = false
	var delta := world.get_process_delta_time()
	_think -= delta
	match me.state:
		Player.State.GHOST: _ghost(delta)
		Player.State.POSSESSING: _haunt(delta)
		Player.State.BODY: _body(delta)
	for i in A_COUNT:
		# Let go for a frame between presses, or there is never an edge to see.
		_held[i] = _want[i] and (i == A_RUN or not _prev[i])
	if _move.length_squared() > 0.01:
		_facing = _move.normalized()

func _deciding() -> bool:
	if _think > 0.0:
		return false
	_think = skill.think * randf_range(0.7, 1.3)
	return true

# ---------------------------------------------------------------------------
# Ghost: get into the right furniture before the body walks past it
# ---------------------------------------------------------------------------

func _ghost(delta: float) -> void:
	_forget_body_plans()
	_left_for -= delta
	if me.power.manifest > 0.0:              # committed: stay on top of them
		var chase := World.flat(_body_at(0.3) - me.global_position)
		_climb(world.host_body.global_position)
		_move = chase.normalized() if chase.length() > 0.4 else Vector3.ZERO
		return
	if _use_power(delta):
		return
	if _deciding() or target == null or not is_instance_valid(target) \
			or not target.can_possess():
		target = _pick_target()
		_run = randf() < skill.run
		_via = _shortcut(target) if target != null else null
	if target == null:
		_move = Vector3.ZERO
		return
	if _promise < 0.2:
		# Nothing in the body's way is worth sitting in yet. Keep up with it
		# rather than hopping between boxes it is not going to pass.
		var ahead := World.flat(_body_at(1.4) - me.global_position)
		_climb(_body_at(1.4))
		_move = ahead.normalized() if ahead.length() > 2.5 else Vector3.ZERO
		_want[A_RUN] = _run and ahead.length() > 8.0
		return
	var to := World.flat(target.global_position - me.global_position)
	var gap := to.length() - target.radius
	if _via == null or not is_instance_valid(_via) or _via.occupant != null or me.warp_cd > 0.0:
		_climb(target.global_position)
	if gap <= Tuning.POSSESS_RANGE * me.ghost_mod("possess_range") * 0.7 and absf(target.global_position.y - me.global_position.y) > 0.5:
		_move = Vector3.ZERO                 # right above it, or below
	elif gap <= Tuning.POSSESS_RANGE * me.ghost_mod("possess_range") * 0.7:
		_move = Vector3.ZERO
		_want[A_CONFIRM] = true
		_hold_fire = randf_range(skill.wait.x, skill.wait.y)
		_useless = 0.0
		_patience = randf_range(1.2, 3.0)
	else:
		_move = to.normalized()
		if _via != null and is_instance_valid(_via) and _via.occupant == null and me.warp_cd <= 0.0:
			# Round to the front of the glass, then into it.
			var front := World.flat(_via.global_position + _via.out_dir() * 0.9 - me.global_position)
			var off := World.flat(me.global_position - _via.global_position)
			var lined_up := off.dot(_via.out_dir()) > 0.0 and absf(off.dot(Vector3(_via.out_dir().z, 0, -_via.out_dir().x))) < 0.3 and off.length() < 1.3
			_move = -_via.out_dir() if lined_up else front.normalized()
		# Running gets there first but leaves dust pointing at the trap, so a
		# canny ghost walks the last stretch.
		_want[A_RUN] = _run and gap > 2.0

## Up or down through the floors, to whichever `at` is on.
func _climb(at: Vector3) -> void:
	var by := at.y - me.global_position.y
	if absf(by) > Tuning.STOREY * 0.6 and me._lift < 0:
		_want[A_RISE if by > 0.0 else A_SINK] = true

var _spot := Vector3.ZERO
var _power_think := randf()

func aim_spot(_origin: Vector3, _cam: Camera3D) -> Vector3:
	return _spot

## Its Ghost Role's abilities, when there is something to be had from them.
func _use_power(delta: float) -> bool:
	_power_think -= delta
	if _power_think > 0.0:
		return false
	_power_think = float(skill.think) * randf_range(1.0, 2.0)
	var pw := me.power
	var hb := World.flat_dist(me.global_position, world.host_body.global_position)
	var flush := me.sanity > 60.0          # it is also the Sanity it would take the body with
	match me.ghost_role_id:
		"shade":
			if pw.ready(1) and flush and hb > Tuning.SHADE_NEAR and randf() < 0.35:
				_want[A_SECONDARY] = true
				return true
			if pw.ready(0) and target != null and is_instance_valid(target) and World.level(me.global_position, target.global_position) \
					and World.flat_dist(me.global_position, target.global_position) > 5.0:
				_spot = target.global_position
				_want[A_PRIMARY] = true
				return true
		"poltergeist":
			var o := pw.haunt_target()
			if o == null:
				return false
			var near := world.objects.filter(func(q): return is_instance_valid(q) and q.can_haunt() and not q is ObjDoor \
				and World.flat_dist(q.global_position, me.global_position) <= Tuning.HAUNT_RADIUS).size()
			if pw.ready(1) and flush and near >= 3 and hb < 7.0:
				_want[A_SECONDARY] = true
				return true
			if pw.ready(0) and _usefulness(o, _body_at(1.0)) > 0.15:
				_want[A_PRIMARY] = true
				return true
		"wraith":
			if pw.ready(1) and flush and hb < 2.5:
				_want[A_SECONDARY] = true
				return true
			if pw.ready(0) and hb > 5.0 and _move != Vector3.ZERO:
				_want[A_PRIMARY] = true
	return false

## Work a haunted thing with nobody in it: press what a bot inside would have
## pressed. True once it has actually done something.
func operate(o: Possessable, delta: float) -> bool:
	_want = [false, false, false, false, false, false]
	_move = Vector3.ZERO
	_work(o, delta)
	var did := false
	if _want[A_PRIMARY]:
		o.primary(_aim)
		did = true
	if _want[A_SECONDARY] and is_instance_valid(o):
		o.secondary(_aim)
		did = true
	if is_instance_valid(o) and not o.is_queued_for_deletion():
		o.steer(_move, delta)
	return did

## The mirror that gets a ghost to `o` sooner than drifting straight there, if any.
func _shortcut(o: Possessable) -> ObjMirror:
	var best: ObjMirror = null
	var least := World.ghost_dist(me.global_position, o.global_position) * 0.75 - 2.0
	for m in world.objects:
		if not (is_instance_valid(m) and m is ObjMirror) or m.occupant != null or m == o:
			continue
		for n in (m as ObjMirror)._mirrors(true):
			if not World.level(me.global_position, m.global_position):
				continue
			var d := World.ghost_dist(me.global_position, m.global_position) + World.ghost_dist(n.global_position, o.global_position)
			if d < least:
				least = d
				best = m
	return best

func _body_velocity() -> Vector3:
	return World.flat(world.host_body.velocity)

func _pick_target() -> Possessable:
	var speed := Tuning.GHOST_RUN_SPEED * Tuning.MOVE_SPEED * me.ghost_mod("move")
	var best: Possessable = null
	var best_score := -INF
	for o in world.objects:
		if not is_instance_valid(o) or not o.can_possess():
			continue
		var travel := World.ghost_dist(me.global_position, o.global_position) / speed
		var good := _prospects(o, travel + 0.3)
		if o == _left and _left_for > 0.0:
			good *= 0.4
		var score := good * 10.0 - travel * 1.6 + randf() * 1.2
		for p in world.players:
			if p != me and p.input is BotInput and p.state == Player.State.GHOST \
					and (p.input as BotInput).target == o:
				score -= 4.0          # someone is already on the way
		if o == target:
			score += 1.0              # do not dither between two equal boxes
		if score > best_score:
			best_score = score
			best = o
			_promise = good
	return best

## How useful this object will be over the couple of seconds after `from` --
## which is when we would be in it, not now.
func _prospects(o: Possessable, from: float) -> float:
	var sum := 0.0
	for dt in [0.0, 0.7, 1.5]:
		sum = maxf(sum, _usefulness(o, _body_at((from + dt) * float(skill.lead))) - dt * 0.12)
	return sum

## Where the body will be in `t` seconds. With fragments in play this follows
## its actual route, because ghosts can see the fragments it is heading for.
func _body_at(t: float) -> Vector3:
	var route := world.body_route()
	if route.size() < 2:
		return world.host_body.global_position + _body_velocity() * minf(t, 1.2)
	var left := Tuning.BODY_SPEED * Tuning.MOVE_SPEED * t
	for i in range(1, route.size()):
		var leg := World.flat_dist(route[i - 1], route[i])
		if leg >= left:
			return route[i - 1].lerp(route[i], left / maxf(leg, 0.001))
		left -= leg
	return route[-1]

## 0..1: how much good this object would do against a body standing at `at`.
func _usefulness(o: Possessable, at: Vector3) -> float:
	var d := World.flat_dist(o.global_position, at)
	if o is ObjBox:
		return clampf(1.25 - d / 7.0, 0.0, 1.0)
	if o is ObjBookshelf:
		if (o as ObjBookshelf).books <= 0:
			return 0.5 if d < Tuning.SHELF_FALL_RADIUS else 0.0
		return clampf(1.15 - d / 12.0, 0.0, 0.9) * (1.0 if _clear_shot(o, at) else 0.35)
	if o is ObjClock:
		return 0.6 if d < Tuning.CLOCK_AURA_RADIUS * 0.9 else 0.0
	if o is ObjDoor:
		return 0.3 if d < 3.0 else 0.0
	return o.usefulness(at)

func _clear_shot(o: Possessable, at: Vector3) -> bool:
	if not World.level(o.global_position, at):
		return false
	var up := Vector3(0, Tuning.PROJECTILE_Y, 0)
	var a := o.global_position + up
	var b := at + up
	var dir := (b - a).normalized()
	var q := PhysicsRayQueryParameters3D.create(a + dir * (o.radius + 0.3), b, 2 | 4 | Stairs.SLAB)
	return world.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _haunt(delta: float) -> void:
	_move = Vector3.ZERO
	var o := me.possessed
	if o == null or not is_instance_valid(o):
		return
	target = null
	_settle(o, _work(o, delta), delta)

## Use the thing we are in, if there is any call to. True while there might be.
func _work(o: Possessable, delta: float) -> bool:
	var hb := world.host_body
	var d := o.dist_to_body()
	_hold_fire -= delta
	var in_play := false

	if o is ObjBox:
		in_play = d <= (o as ObjBox).reach + Tuning.BOX_HIT_RADIUS * 0.6
		if in_play and o.is_ready() and _hold_fire <= 0.0:
			_shoot(o, (o as ObjBox).windup + Tuning.BOX_LUNGE_TIME * d / (o as ObjBox).reach)
	elif o is ObjBookshelf:
		var shelf := o as ObjBookshelf
		in_play = d < 11.0 and shelf.books > 0 and _clear_shot(o, hb.global_position)
		if d <= Tuning.SHELF_FALL_RADIUS * 0.9 and _hold_fire <= 0.0 \
				and (shelf.books <= 2 or me.damage_dealt > 20.0):
			_want[A_SECONDARY] = true
			_rest()
		elif in_play and o.is_ready() and _hold_fire <= 0.0:
			_shoot(o, Tuning.SHELF_WINDUP + d / Tuning.BOOK_SPEED)
	elif o is ObjClock:
		in_play = d <= Tuning.CLOCK_AURA_RADIUS
		if in_play and _hold_fire <= 0.0:
			_want[A_SECONDARY if (o as ObjClock).aura_active() else A_PRIMARY] = true
			_hold_fire = 0.3
	elif o is ObjDoor:
		var door := o as ObjDoor
		in_play = d < 3.0
		if in_play and _hold_fire <= 0.0:
			if door.open:
				# Shutting it on somebody standing in the frame just shoves them.
				if d > 1.2:
					_want[A_PRIMARY] = true
			elif not door.locked:
				_want[A_SECONDARY] = true
			_hold_fire = 0.6
	else:
		in_play = o.bot_act(self)
	return in_play

## Stay put while the body is coming this way; otherwise go and find it.
func _settle(o: Possessable, in_play: bool, delta: float) -> void:
	if in_play:
		_useless = 0.0
	else:
		_useless += delta
	if _useless > _patience and o.can_release():
		# Only worth the trip if somewhere else is clearly better than here.
		var here := _prospects(o, 0.4)
		_pick_target()
		if here < 0.1 or _promise > here + 0.2:
			_want[A_CONFIRM] = true
			_left = o
			_left_for = 4.0
		_useless = _patience * 0.5

# What the furniture itself calls, in Possessable.bot_act().

func may_fire(o: Possessable) -> bool:
	return o.is_ready() and _hold_fire <= 0.0

func press(action: int) -> void:
	_want[action] = true

func _shoot(o: Possessable, flight: float) -> void:
	aim_at(o, flight)
	press(A_PRIMARY)
	_rest()

## Aim where the body will be when it lands, give or take this bot's nerves.
func aim_at(o: Possessable, flight: float) -> void:
	var at := world.host_body.global_position + _body_velocity() * flight * float(skill.lead)
	var to := World.flat(at - o.global_position)
	if to.length_squared() < 0.001:
		to = Vector3.RIGHT
	_aim = to.normalized().rotated(Vector3.UP, randfn(0.0, skill.aim))

func _rest() -> void:
	_hold_fire = randf_range(skill.wait.x, skill.wait.y)

# ---------------------------------------------------------------------------
# Body: stay moving, stay away from anything that looks wrong, dodge late
# ---------------------------------------------------------------------------

func _forget_body_plans() -> void:
	_goal = Vector3.INF
	_path.clear()
	_seen.clear()
	_dodge_in = -1.0

func _body(delta: float) -> void:
	target = null
	_watch_for_attacks(delta)
	var here := world.host_body.global_position

	# Wedged on something the grid did not know about: pick somewhere else.
	_stuck = _stuck + delta if _move != Vector3.ZERO \
		and World.flat_dist(here, _last_pos) < 0.4 * delta else 0.0
	_last_pos = here
	if _stuck > 1.6:
		_stuck = 0.0
		_goal = Vector3.INF

	if _deciding() or _goal == Vector3.INF:
		_plan(here)

	if _step >= _path.size():
		_move = Vector3.ZERO
		_linger -= delta
		if _linger <= 0.0:
			_goal = Vector3.INF
		return
	while _step < _path.size() and World.flat_dist(here, _path[_step]) < 0.32:
		_step += 1
	if _step < _path.size():
		_move = World.flat(_path[_step] - here).normalized()

## How far this bot can see as the body: not far, once a Lamp has gone out.
func _sight() -> float:
	return float(skill.sight) * (0.3 if world.dim_left > 0.0 else 1.0)

## What a body can actually see from here.
func _threats(here: Vector3) -> Array:
	var out: Array = []
	for o in world.objects:
		if not is_instance_valid(o) or not (o.is_haunted() or o.armed()):
			continue
		if World.flat_dist(here, o.global_position) > _sight():
			continue
		var r := 4.5
		if o is ObjClock: r = Tuning.CLOCK_AURA_RADIUS
		elif o is ObjBookshelf: r = 5.0
		elif o is ObjDoor: r = 1.0
		out.append({"pos": o.global_position, "radius": r, "cost": 5.0})
	for p in world.players:                  # one that has let itself be seen
		if p.power.manifest > 0.0 and World.flat_dist(here, p.global_position) <= _sight():
			out.append({"pos": p.global_position, "radius": Tuning.MANIFEST_RADIUS + 1.0, "cost": 8.0})
	for d in world.recent_dust():
		if World.flat_dist(here, d) <= _sight():
			out.append({"pos": d, "radius": 1.2, "cost": 2.0})
	return out

func _plan(here: Vector3) -> void:
	var threats := _threats(here)
	var objective: Variant = _objective(here)
	if objective != null:
		_goal = objective
	else:
		# King of the Hill: nothing to fetch, so go wherever looks safest, and
		# leave early if that stops being true.
		var exposed := _danger(here, threats) > 0.8
		if _goal == Vector3.INF or (exposed and _step >= _path.size()) \
				or _danger(_goal, threats) > 1.2:
			_goal = _safest(here, threats)
			_linger = randf_range(0.0, 0.5)
	_path = world.nav.path(here, _goal, threats)
	_step = mini(1, _path.size())

## Memory Fragments: the nearest one of ours, or the front door once we have the set.
func _objective(here: Vector3) -> Variant:
	if world.mode() != "fragments":
		return null
	var mine: Array = world.fragments.get(me.index, [])
	if mine.is_empty():
		return world.front_door
	var best: Vector3 = mine[0]
	for f in mine:
		if World.flat_dist(here, f) < World.flat_dist(here, best):
			best = f
	return best

func _danger(at: Vector3, threats: Array) -> float:
	var sum := 0.0
	for t in threats:
		var d := World.flat_dist(at, t.pos)
		sum += maxf(0.0, 1.0 - d / (float(t.radius) * 1.3)) * float(t.cost) / 3.0
	# Furniture nobody is in yet is still furniture somebody can get into.
	for o in world.objects:
		if is_instance_valid(o) and not o is ObjDoor:
			sum += maxf(0.0, 1.0 - World.flat_dist(at, o.global_position) / 3.0) * 0.3
	return sum

func _safest(here: Vector3, threats: Array) -> Vector3:
	var best := here
	var best_score := -INF
	for i in 14:
		var spot := world.nav.random_spot(World.storey_of(here.y))
		# A floor away is a walk, but never being found on the same one is worth it.
		var d := World.plan_dist(here, spot) + (0.0 if World.level(here, spot) else 6.0)
		var score := -_danger(spot, threats) * 3.0 - absf(d - 7.0) * 0.12 + randf()
		if score > best_score:
			best_score = score
			best = spot
	return best

## Decide once per attack whether we read it, then time the dodge so the
## i-frames cover the hit. Better bots simply read more of them.
func _watch_for_attacks(delta: float) -> void:
	var hb := world.host_body
	if _dodge_in >= 0.0:
		_dodge_in -= delta
		if _dodge_in < 0.0 and hb.dodge_ready():
			_want[A_CONFIRM] = true
			_move = _dodge_dir
		return
	if not hb.dodge_ready():
		return
	for a in world.incoming_attacks():
		if _seen.has(a.key):
			continue
		_seen[a.key] = true
		if randf() > skill.dodge * (0.5 if world.dim_left > 0.0 else 1.0):
			continue
		_dodge_in = maxf(skill.react, float(a.eta) - Tuning.DODGE_IFRAMES * 0.5)
		# Roll across the attack, towards whichever side is open.
		var side := Vector3(-a.dir.z, 0.0, a.dir.x)
		if not world.nav.is_open(hb.global_position + side * 1.8):
			side = -side
		_dodge_dir = side
		return
