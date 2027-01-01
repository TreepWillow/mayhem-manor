class_name ObjPainting
extends ObjWalker

## Painting -- three objects in one frame. It climbs off the wall and walks; put
## down, it is a door nobody asked for that has to be broken; and for three
## seconds at a time it is a hole that throws the body out of some other
## painting.

const WIDE := 1.7
const TALL := 2.0

var hung := true
var _portal := 0.0
var _portal_cd := 0.0
var _hits := 0
var _seen_hits := 0
var _seen_portal := false
var _blocker: StaticBody3D
var _shape: CollisionShape3D
var _swirl: MeshInstance3D
var _legs: Array[Node3D] = []
var _light: OmniLight3D

func setup(p_world: World, pos: Vector3) -> void:
	super.setup(p_world, pos)
	display_name = "Painting"
	radius = 30.0 * Tuning.S
	walk_for = Tuning.PAINTING_WALK_TIME
	walk_cd = Tuning.PAINTING_WALK_CD
	pace = Tuning.PAINTING_SPEED
	girth = 0.42

func label_height() -> float:
	return 2.6

func verbs() -> Array:
	return ["Walk", "Open a portal"]

func about() -> Array:
	return ["Climb down and walk for 3s", "Throws the body out of another painting"]

func second_waits() -> String:
	return "Ready in %.0f" % ceilf(_portal_cd) if _portal_cd > 0.0 else ""

func _build_visual() -> void:
	_model = Node3D.new()
	_model.rotation.y = yaw
	add_child(_model)
	var s := Sculpt.new()
	var gilt := Manor.BRASS * 1.05
	var y := TALL / 2 + 0.22
	s.box(Sculpt.PAINT, Vector3(0, y, 0.05), Vector3(WIDE - 0.1, TALL - 0.1, 0.03), Color(0.10, 0.07, 0.10), 0.004)
	s.box(Sculpt.WOOD, Vector3(0, y, 0.02), Vector3(WIDE, TALL, 0.03), Manor.WALNUT * 0.7, 0.004)
	for k in [-1.0, 1.0]:
		s.box(Sculpt.METAL, Vector3(k * (WIDE / 2 - 0.05), y, 0.07), Vector3(0.17, TALL + 0.08, 0.13), gilt, 0.045)
		s.box(Sculpt.METAL, Vector3(0, y + k * (TALL / 2 - 0.05), 0.07), Vector3(WIDE + 0.08, 0.17, 0.13), gilt, 0.045)
		for j in [-1.0, 1.0]:
			s.ball(Sculpt.METAL, Vector3(k * (WIDE / 2 - 0.05), y + j * (TALL / 2 - 0.05), 0.12), Vector3(0.14, 0.14, 0.06), gilt * 1.1, 12)
			s.ball(Sculpt.METAL, Vector3(k * (WIDE / 2 - 0.05), y + j * 0.45, 0.13), Vector3(0.07, 0.12, 0.04), gilt * 1.1, 10)
	# An ancestor, full length, who has seen you.
	var coat := Color.from_hsv(fmod(0.62 + net_index * 0.21, 1.0), 0.5, 0.20)
	var face := Color(0.70, 0.66, 0.58)
	s.lathe(Sculpt.PAINT, Vector3(0, y - 0.88, 0.06), [Vector2(0.42, 0), Vector2(0.36, 0.45), Vector2(0.26, 0.85), Vector2(0.30, 1.05), Vector2(0.10, 1.2)], coat, 16, Basis.IDENTITY, Vector3(1, 1, 0.12))
	s.ball(Sculpt.PAINT, Vector3(0, y + 0.50, 0.075), Vector3(0.17, 0.22, 0.035), face, 16)
	s.ball(Sculpt.PAINT, Vector3(0, y + 0.66, 0.072), Vector3(0.20, 0.13, 0.034), Color(0.16, 0.12, 0.10), 14)
	s.ball(Sculpt.PAINT, Vector3(0, y + 0.38, 0.105), Vector3(0.11, 0.04, 0.015), Color(0.22, 0.17, 0.13), 10)
	s.box(Sculpt.PAINT, Vector3(0, y + 0.26, 0.10), Vector3(0.22, 0.10, 0.02), Manor.CREAM, 0.02)
	s.ball(Sculpt.PAINT, Vector3(0, y + 0.47, 0.108), Vector3(0.028, 0.055, 0.02), face * 0.82, 10)
	for k in [-1.0, 1.0]:
		s.ball(Sculpt.PAINT, Vector3(k * 0.068, y + 0.53, 0.104), Vector3(0.036, 0.024, 0.010), Color(0.88, 0.86, 0.80), 10)
		s.ball(Sculpt.PAINT, Vector3(k * 0.068, y + 0.53, 0.112), Vector3(0.015, 0.018, 0.007), Color(0.03, 0.03, 0.04), 8)
		s.box(Sculpt.PAINT, Vector3(k * 0.07, y + 0.578, 0.106), Vector3(0.085, 0.016, 0.012), Color(0.16, 0.12, 0.10), 0.005, Basis(Vector3.BACK, -k * 0.22))
		s.ball(Sculpt.PAINT, Vector3(k * 0.155, y + 0.52, 0.085), Vector3(0.035, 0.12, 0.02), Color(0.16, 0.12, 0.10), 8)
		s.ball(Sculpt.PAINT, Vector3(k * 0.27, y - 0.05, 0.085), Vector3(0.10, 0.36, 0.03), coat * 1.25, 12, Basis(Vector3.BACK, k * 0.12))
		s.ball(Sculpt.PAINT, Vector3(k * 0.10, y - 0.28, 0.11), Vector3(0.09, 0.055, 0.02), face, 10)
	for i in 4:
		s.ball(Sculpt.METAL, Vector3(0, y + 0.12 - i * 0.15, 0.112), Vector3(0.02, 0.02, 0.01), gilt, 8)
	_skin.append(s.node(_model))
	for k in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(k * 0.5, 0.26, 0.06)
		_model.add_child(leg)
		var l := Sculpt.new()
		l.turned(Sculpt.WOOD, Vector3(0, -0.26, 0), 0.28, 0.05, Manor.WALNUT, 8)
		_skin.append(l.node(leg))
		_legs.append(leg)
	_add_eyes(_model, Vector3(0, y + 0.53, 0.112), 0.068, 0.042)
	_swirl = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(WIDE - 0.24, TALL - 0.24)
	_swirl.mesh = qm
	_swirl.material_override = Manor.shader_mat("portal", {"tone": Color(0.62, 0.25, 1.0), "both": true})
	_swirl.position = Vector3(0, y, 0.115)
	_swirl.visible = false
	_swirl.set_meta("no_glow", true)
	_model.add_child(_swirl)
	_light = OmniLight3D.new()
	_light.light_color = Color(0.7, 0.35, 1.0)
	_light.omni_range = 5.0
	_light.light_energy = 0.0
	_light.position = Vector3(0, 1.4, 0.8)
	_model.add_child(_light)

	_blocker = StaticBody3D.new()
	_blocker.collision_layer = 4
	_blocker.collision_mask = 0
	_shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(WIDE, 2.2, 0.35)
	_shape.shape = box
	_shape.position.y = 1.1
	_shape.disabled = true
	_blocker.add_child(_shape)
	_blocker.set_meta("owner_obj", self)
	_blocker.set_script(preload("res://scripts/breakable_proxy.gd"))
	add_child(_blocker)

func primary(aim: Vector3) -> void:
	if not is_ready():
		return
	super.primary(aim)
	hung = false

func secondary(_aim: Vector3) -> void:
	if _portal_cd > 0.0 or _portal > 0.0 or others().is_empty():
		return
	_portal = Tuning.PAINTING_PORTAL_TIME
	_portal_cd = Tuning.PAINTING_PORTAL_CD

func others() -> Array:
	return world.objects.filter(func(o): return is_instance_valid(o) and o is ObjPainting and o != self)

func out_dir() -> Vector3:
	return Vector3(sin(_face), 0, cos(_face))

func usefulness(at: Vector3) -> float:
	return clampf(0.62 - World.flat_dist(global_position, at) / 12.0, 0.0, 0.5)

func bot_act(bot: BotInput) -> bool:
	var d := dist_to_body()
	if d < 2.4 and _portal_cd <= 0.0 and bot._hold_fire <= 0.0:
		bot.press(PlayerInput.A_SECONDARY)
		bot._rest()
	if walking():
		_chase(bot, 1.0)            # not at the body: across its path
		return true
	if d < 7.0 and d > 2.0 and bot.may_fire(self):
		bot.press(PlayerInput.A_PRIMARY)
	return d < 6.0

func _net_extra() -> Array:
	return [hung, _portal, _portal_cd, _hits]

func _apply_extra(s: Array) -> void:
	hung = s[0]
	_portal = s[1]
	_portal_cd = s[2]
	_hits = s[3]

func _process(delta: float) -> void:
	var d := _tick_walk(delta)
	var b := body()
	var to := World.flat(b.global_position - global_position)
	var fwd := out_dir()
	var off := to.dot(fwd)
	var side := absf(to.dot(Vector3(fwd.z, 0, -fwd.x)))
	if world.is_server:
		_portal_cd = maxf(0.0, _portal_cd - d)
		if _portal > 0.0:
			_portal -= d
			if World.level(b.global_position, global_position) and side < WIDE / 2 and absf(off) < 0.75 and world.warp_cd <= 0.0 and not b.invulnerable():
				var there: Array = others()
				if not there.is_empty():
					var o: ObjPainting = there.pick_random()
					world.warp_body(o.global_position + o.out_dir() * 1.3)
					hit_body(Tuning.PAINTING_FRIGHT)
	# Solid only once it has been put down, and never on top of the body.
	var clear := side > WIDE / 2 + 0.45 or absf(off) > 0.65
	var solid := not hung and not walking() and _portal <= 0.0
	if solid and _shape.disabled and clear:
		_shape.set_deferred("disabled", false)
	elif not solid and not _shape.disabled:
		_shape.set_deferred("disabled", true)
	_blocker.rotation.y = _face
	_animate(delta)
	var note := _walk_status()
	if not hung and not walking() and occupant_known():
		note += "   %d shoves to break" % (Tuning.PAINTING_BREAK_HITS - _hits)
	update_common(note)

func _animate(delta: float) -> void:
	if walking() and not _was_walking:
		Sfx.at("chair_scrape", global_position, 0.0)
	_was_walking = walking()
	if _hits > _seen_hits:
		Sfx.at("wood_hit", global_position, 1.0)
		world.shake(0.2, global_position)
	_seen_hits = _hits
	var open := _portal > 0.0
	if open and not _seen_portal:
		Sfx.at("portal_open", global_position, 0.0, 0.0)
	_seen_portal = open
	_swirl.visible = open
	_light.light_energy = move_toward(_light.light_energy, 2.6 if open else 0.0, delta * 9.0)
	_model.rotation.y = lerp_angle(_model.rotation.y, _face, 1.0 - exp(-10.0 * delta))
	var run := clampf(_speed / 3.0, 0.0, 1.0)
	for i in 2:
		_legs[i].visible = not hung
		_legs[i].rotation.x = sin(_stride * 1.2 + PI * i) * 0.8 * run
	_model.position = Vector3(0, (0.45 if hung else 0.0) + absf(cos(_stride * 1.2)) * 0.06 * run, 0.0) + _tremble(0.004 if is_haunted() else 0.0)
	_model.rotation.z = sin(_stride * 1.2) * 0.06 * run
	eye_out = 0.25 if hung else 0.0
	_see_through(out_dir(), _skin + [_swirl])

func on_bumped() -> void:
	if hung or _shape.disabled:
		return
	_hits += 1
	if _hits >= Tuning.PAINTING_BREAK_HITS:
		destroy()

func destroy() -> void:
	Sfx.at("wood_break", global_position, 2.0)
	Fx.burst(world, global_position + Vector3(0, 1.1, 0), Color(0.75, 0.58, 0.28, 0.7), 36, 4.5, 0.2, 0.9, -8.0, true)
	super()

func faces() -> Vector3:
	return out_dir()

## It is flat against a wall, so from behind there would only be bricks. Watch
## the floor in front of it instead: the wall fades and you look out of it.
func view_point() -> Vector3:
	return global_position + out_dir() * 1.1 if hung else anchor()
