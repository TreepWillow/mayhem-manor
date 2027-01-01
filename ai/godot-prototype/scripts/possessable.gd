class_name Possessable
extends Node3D

## Base class for furniture a ghost can inhabit.
##
## Possession rules (ai/notes/Object System.md):
##   - one ghost per object, one object per ghost
##   - first come, first served; nobody can be pushed out
##   - contact range only
##   - cannot leave during an active attack
##
## Subclasses build their own mesh in `_build_visual()` and call
## `update_common()` from `_process` to refresh the halo and the label.

var world: World
var occupant: Player = null
## Position in the build order. Stable for the life of the match even after
## objects are destroyed, so snapshots can name one without the array index
## shifting under them.
var net_index := -1
## Client only: something is in this object, but this viewer is holding the body
## and is not allowed to know who. The "Haunted" tell from the design notes.
var net_anonymous := false

## Haunted, in the designer's sense: a Poltergeist left it armed and nobody is
## inside. When the body comes near it acts by itself, once, as that ghost's doing.
var haunter: Player = null
var haunt_left := 0.0
## It has noticed the body and is doing whatever it does.
var sprung := false
## Client: armed, whether or not we may know by whom.
var net_armed := false
var _spook: BotInput = null
var _near_for := 0.0
var _acting := 0.0
var _wisp := 0.0
var _was_armed := false
var display_name := "Object"
var radius := 26.0 * Tuning.S
## Which way it faces when nobody is swinging it. 0 is towards +Z.
var yaw := 0.0
## Whatever else the floor plan said about it, e.g. a Mirror's colour.
var extra := ""

## What the occupant's HUD shows about this object.
var status := ""

var _halo: MeshInstance3D
var _label: Label3D
var _skin: Array[MeshInstance3D] = []
var _eyes: Array[MeshInstance3D] = []
var _was_haunted := false
var _shown_haunt := Color(0, 0, 0, 0)
var _shown_charge := 0.0
var _through := false

var stirred := 0.0              # when it last had a reason to move; see World._show_floors

func setup(p_world: World, pos: Vector3) -> void:
	world = p_world
	position = pos

func _ready() -> void:
	_build_visual()
	if not _eyes.is_empty():
		_eye_height = _eyes[0].global_position.y - global_position.y
	# The "Haunted"-tier tell: a ring on the floor says something is wrong with
	# this object, and its colour says who -- but only once they act.
	_halo = Vis.ring(radius + 0.10, radius + 0.22, Color(1, 1, 1, 0.55))
	_halo.position.y = 0.03
	_halo.visible = false
	_halo.set_meta("no_glow", true)
	add_child(_halo)

	_label = Vis.label(display_name, Color(1, 1, 1, 0.45), 0.7)
	_label.position.y = label_height()
	add_child(_label)

## Overridden by subclasses to build their primitives.
func _build_visual() -> void:
	pass

## How high the name tag floats. Taller furniture pushes it up.
func label_height() -> float:
	return 0.9

func can_possess() -> bool:
	return occupant == null

func on_possessed(p: Player) -> void:
	occupant = p

func on_released() -> void:
	occupant = null

## True when the primary would fire if pressed now. Bots ask this.
func is_ready() -> bool:
	return true

## The floor this object blocks, in design units, for pathfinding. Empty means
## the body can walk through it.
func nav_footprint() -> Rect2:
	return Rect2()

## If a swing is on its way to the body right now: {key, eta, dir}. `key` is
## unique per swing, `eta` is seconds to contact. Otherwise empty. This is only
## ever what the wind-up already shows on screen.
func incoming_attack() -> Dictionary:
	return {}

static func _foot(centre: Vector3, size: Vector2) -> Rect2:
	var c := Vector2(centre.x, centre.z)
	return Rect2((c - size / 2.0) / Tuning.S, size / Tuning.S)

## False while an attack is mid-swing.
func can_release() -> bool:
	return true

## What the two buttons do in here, for the HUD. "--" is nothing.
func verbs() -> Array:
	return ["--", "--"]

## One short line for each, saying what it does.
func about() -> Array:
	return ["", ""]

## Why the second ability would do nothing just now, or "" if it would.
func second_waits() -> String:
	return ""

func primary(_aim: Vector3) -> void:
	pass

func secondary(_aim: Vector3) -> void:
	pass

## Host only, every frame: the occupant's movement keys, for furniture with legs.
func steer(_move: Vector3, _delta: float) -> void:
	pass

# --- being used up (host only) ---

## For how long it has been no use to anybody.
var used_for := 0.0

func used_up() -> bool:
	return false

## As good as new, where it stands.
func mend() -> void:
	pass

# --- haunting (host only, bar the first two) ---

func armed() -> bool:
	return haunter != null or net_armed

func can_haunt() -> bool:
	return can_possess() and not armed()

func haunt(by: Player, seconds: float) -> void:
	haunter = by
	haunt_left = seconds
	sprung = false
	_near_for = 0.0
	_acting = 0.0
	# Its instincts are a bot's: the same reading of when each thing is worth using.
	_spook = BotInput.new(world, 1)
	_spook.me = by

func unhaunt() -> void:
	haunter = null
	haunt_left = 0.0
	sprung = false
	_spook = null

func tick_haunt(delta: float) -> void:
	if haunter == null:
		return
	var d := delta * world.time_scale_at(global_position)
	if sprung:
		_acting += d
		_spook.operate(self, d)
		if not is_queued_for_deletion() and _acting > 0.6 and (_acting > 8.0 or (can_release() and not _busy())):
			unhaunt()
		return
	if not world.poltergeist_near(global_position):
		haunt_left -= d
		if haunt_left <= 0.0:
			unhaunt()
			return
	if occupant != null:
		return                      # somebody has got in; it waits until they leave
	_near_for = _near_for + d if dist_to_body() <= Tuning.HAUNT_TRIGGER else 0.0
	if _near_for >= Tuning.HAUNT_NOTICE:
		sprung = _spook.operate(self, d)

## Still in the middle of something that can_release() does not know about.
func _busy() -> bool:
	return false

## Somebody, or something, is working it.
func crewed() -> bool:
	return occupant != null or sprung

## Whose damage this is.
func credit() -> Player:
	return occupant if occupant != null else haunter

# --- how a bot uses it ---

## 0..1: how much good this would do against a body standing at `at`.
func usefulness(_at: Vector3) -> float:
	return 0.0

## Press whatever is worth pressing. True while this is a good place to be.
func bot_act(_bot: BotInput) -> bool:
	return false

## Is `at` inside a cone from here, with nothing solid in the way?
func in_cone(at: Vector3, dir: Vector3, reach_: float, half_angle: float) -> bool:
	var to := World.flat(at - global_position)
	if to.length() > reach_:
		return false
	if to.length() > 0.45 and rad_to_deg(to.angle_to(dir)) > half_angle:
		return false
	return world.open_between(global_position + dir * 0.15, at)

## The authoritative per-type state a client needs to draw this object.
## Occupancy is handled by World instead, because who is inside is filtered
## per client and the object does not know who is watching.
func net_state() -> Array:
	return []

func apply_net(_s: Array) -> void:
	pass

## Client: part-way between two of those, for things that get about.
func blend_net(_a: Array, _b: Array, _f: float) -> void:
	pass

## A static collider matching a mesh of `size` centred at `height / 2`.
##
## Objects that never move can be solid; the Box deliberately is not, because it
## lunges by moving its own transform and a static body teleporting into the
## host body would shove it somewhere unpredictable.
func _static_box(size: Vector3, centre_y: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2          # same layer as the walls
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	cs.position.y = centre_y
	sb.add_child(cs)
	return sb

func _static_cylinder(r: float, height: float) -> StaticBody3D:
	var sb := StaticBody3D.new()
	sb.collision_layer = 2
	sb.collision_mask = 0
	var cs := CollisionShape3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = r
	shape.height = height
	cs.shape = shape
	cs.position.y = height / 2.0
	sb.add_child(cs)
	return sb

## Remove this object from the match. The World builds it again after Tuning.RESPAWN.
##
## The only sanctioned way for a Possessable to leave play: it evicts its
## occupant, deregisters from the World, and only then frees the node. Calling
## queue_free() directly leaves `World.objects` holding a freed instance.
func destroy() -> void:
	if occupant != null:
		occupant.release_object()
	if world != null:
		world.forget_object(self)
	queue_free()

## Convenience: the body, or null if there isn't one right now.
func body() -> HostBody:
	return world.host_body

func hit_body(amount: float) -> void:
	# A client draws the swing but the host decides whether it landed.
	if world.host_body == null or not world.is_server:
		return
	var scaled := amount
	var by := credit()
	if occupant == null:
		scaled *= Tuning.HAUNT_BITE
	if by != null:
		scaled *= by.ghost_mod("damage")
	world.host_body.take_damage(scaled, by, display_name if occupant != null else "haunted " + display_name)

## Flat distance from this object to the body, or INF if there isn't one.
func dist_to_body() -> float:
	var b := body()
	if b == null:
		return INF
	return World.flat_dist(global_position, b.global_position)

## Somebody is in here. Everyone can tell.
func is_haunted() -> bool:
	return occupant != null or net_anonymous or sprung

## ...but only ghosts can tell who.
func occupant_known() -> bool:
	return occupant != null and not world.viewer_is_body()

## What the camera stands behind while you are in here.
func view_point() -> Vector3:
	return anchor()

## In first person you look out of its painted eyes, from however high up they
## are when it is at rest. `eye_out` brings that clear of a wall it hangs on.
var eye_out := 0.0
var _eye_height := -1.0

func eye_point() -> Vector3:
	return World.feet(anchor()) + faces() * eye_out + Vector3(0, maxf(_eye_height, 0.4), 0)

func faces() -> Vector3:
	return Vector3(sin(yaw), 0, cos(yaw))

## What would be in your way if you were looking out of it: all of it but the
## rings and fields that say what an ability is doing.
func own_meshes() -> Array:
	return find_children("*", "MeshInstance3D", true, false).filter(func(m): return not m.has_meta("no_glow")) + _eyes

## A big flat thing is all you would see from behind it, so its own ghost sees
## through it. `out` is the way it faces.
func _see_through(out: Vector3, flat: Array) -> void:
	var cam := get_viewport().get_camera_3d()
	var behind := occupant != null and occupant == world.viewer() and cam != null \
		and (cam.global_position - global_position).dot(out) < 0.0
	for g in flat:
		(g as GeometryInstance3D).transparency = 0.78 if behind else 0.0

## The middle of the thing as drawn, for a camera to hang behind.
func anchor() -> Vector3:
	return global_position

## Refresh everything that says what is going on in here. `note` carries what
## the occupant needs to read -- ammo, cooldowns -- and `charge` is how far
## through a wind-up it is, 0..1.
func update_common(note := "", charge := 0.0) -> void:
	status = note
	var haunted := is_haunted()
	var col := Color(0.72, 0.80, 0.95)        # somebody; the body never learns who
	if occupant_known():
		col = occupant.color
	if haunted != _was_haunted:
		_was_haunted = haunted
		if haunted:
			Sfx.at("creak", global_position, -4.0)
			Fx.burst(world, global_position + Vector3(0, 0.9, 0), col, 18, 2.0, 0.16, 0.7, 1.5)
	var seen := haunted and world.body_may_see(global_position, radius + 0.5)
	_halo.visible = seen
	if haunted:
		Vis.set_color(_halo, Color(col.r, col.g, col.b, 0.5))
	# Offered: the thing you would climb into if you pressed the button now.
	var me := world.viewer()
	var offered: bool = me != null and world.offered == self
	var want := Color(col.r, col.g, col.b, 0.75 if occupant_known() else 0.45) if seen \
		else (Color(1.0, 0.92, 0.7, 0.55) if offered else Color(0, 0, 0, 0))
	if want != _shown_haunt or absf(charge - _shown_charge) > 0.01:
		_shown_haunt = want
		_shown_charge = charge
		for m in _skin:
			if is_instance_valid(m):
				m.set_instance_shader_parameter("haunt", want)
				m.set_instance_shader_parameter("charge", charge)
	# Ghosts can see each other anywhere, furniture or no.
	var through: bool = occupant_known() and me != null and occupant != me
	if through != _through:
		_through = through
		Fx.glow_through(self, through, col)
	# Armed and waiting: wisps coming off it, which everybody can see.
	var set_ := armed()
	if set_ and not _was_armed and not world.viewer_is_body():
		Sfx.at("haunt", global_position, -3.0)
	_was_armed = set_
	if set_ and world.body_may_see(global_position, radius + 0.5):
		_wisp -= get_process_delta_time()
		if _wisp <= 0.0:
			_wisp = 0.12
			var tone := haunter.color.lerp(Color(0.6, 1.0, 0.7), 0.35) if haunter != null and not world.viewer_is_body() else Color(0.55, 1.0, 0.65)
			var a := randf() * TAU
			Fx.burst(world, anchor() + Vector3(cos(a) * radius, randf_range(0.2, 1.1), sin(a) * radius), Color(tone.r, tone.g, tone.b, 0.8), 2, 0.5, 0.15, 1.1, 0.9)
	for e in _eyes:
		e.visible = seen
		if haunted:
			var m := e.material_override as StandardMaterial3D
			m.albedo_color = col.lerp(Color.WHITE, 0.45) * (2.2 + charge * 3.0)
			# A slow blink, out of step with every other object in the room.
			var t := fmod(Time.get_ticks_msec() / 1000.0 + float(net_index) * 1.7, 4.3)
			e.scale.y = 0.12 if t < 0.13 else 1.0 + charge * 0.5
	_label.visible = world.viewer() == null and not world.attract
	if _label.visible:
		_label.text = display_name if note.is_empty() else "%s  %s" % [display_name, note]
		_label.modulate = Color(1, 1, 1, 0.75) if occupant_known() else Color(1, 1, 1, 0.45)

## A pair of slanted, glowing eyes that open when something moves in.
func _add_eyes(parent: Node3D, at: Vector3, apart: float, size: float, turn := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var s := Sculpt.new()
	for k in [-1.0, 1.0]:
		s.ball(Sculpt.PAINT, Vector3(k * apart, 0, 0), Vector3(size, size * 0.62, size * 0.35), Color.WHITE, 12, Basis(Vector3.BACK, k * 0.42))
	mi.mesh = s.mesh()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mi.material_override = m
	mi.position = at
	mi.rotation.y = turn
	mi.visible = false
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.set_meta("no_glow", true)
	parent.add_child(mi)
	_eyes.append(mi)

## Furniture trembles a little when it is not alone. Applied to a model node.
func _tremble(strength: float) -> Vector3:
	var t := Time.get_ticks_msec() / 1000.0 + net_index * 3.1
	return Vector3(sin(t * 39.0), 0, sin(t * 43.0 + 2.0)) * strength
