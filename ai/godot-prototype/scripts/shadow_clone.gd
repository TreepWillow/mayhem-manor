class_name ShadowClone
extends Node3D

## What a Shade leaves wandering about. It drifts through walls like a ghost,
## sometimes at a run, so that the body sees its dust and cannot tell it from the
## real thing. If it finds the body it rises up, strikes once and is gone.
##
## The body can see it only while it is rising: that is the warning.

var world: World
var maker: Player
var net_id := 0
var rising := 0.0              # counts down to the strike
var _life := Tuning.CLONE_LIFE
var _goal := Vector3.INF
var _run := false
var _dust := 0.0
var _model: GhostModel
var _was := Vector3.ZERO
var _seen_rising := false

func setup(p_world: World, p_maker: Player, id: int, at: Vector3) -> void:
	world = p_world
	maker = p_maker
	net_id = id
	position = at
	_was = position

func _ready() -> void:
	_model = GhostModel.new()
	add_child(_model)
	var col := maker.color if maker != null else Color(0.55, 0.5, 0.7)
	_model.build(col.lerp(Color(0.10, 0.06, 0.16), 0.72), "shade")

## Host: one step of its short life. False once it is over.
func step(delta: float) -> bool:
	var d := delta * world.time_scale_at(position)
	var hb := world.host_body.global_position
	var gap := World.flat_dist(position, hb)
	if rising > 0.0:
		rising -= d
		if rising > 0.0:
			return true
		if gap <= Tuning.CLONE_REACH and world.open_between(position, hb):
			world.host_body.take_damage(Tuning.CLONE_DAMAGE, maker, "clone")
		return false
	_life -= d
	if _life <= 0.0:
		return false
	if gap < Tuning.CLONE_REACH * 0.65 and world.open_between(position, hb):
		rising = Tuning.CLONE_WINDUP
		return true
	if gap < Tuning.CLONE_SIGHT:
		_goal = hb
		_run = true
	elif _goal == Vector3.INF or position.distance_to(_goal) < 0.4:
		# Wandering, but towards where the trouble is as often as not.
		_goal = world.nav.random_spot(World.storey_of(hb.y))
		for i in 2:
			var other := world.nav.random_spot(World.storey_of(hb.y))
			if World.flat_dist(other, hb) < World.flat_dist(_goal, hb):
				_goal = other
		_run = randf() < 0.5
	var pace := (Tuning.CLONE_RUN_SPEED if _run else Tuning.GHOST_WALK_SPEED * Tuning.CLONE_PACE) * Tuning.MOVE_SPEED
	position = position.move_toward(_goal, pace * d)
	if _run:
		_dust -= d
		if _dust <= 0.0:
			_dust = Tuning.DUST_INTERVAL
			world.spawn_dust(position)
			world.pending_dust.append(position)
	return true

func net_state(for_body: bool) -> Array:
	return [net_id, position.x, position.z, -1 if for_body or maker == null else maker.index, rising, position.y]

func apply_net(s: Array) -> void:
	position = Vector3(s[1], s[5], s[2])
	rising = s[4]

func _process(delta: float) -> void:
	var vel := (position - _was) / maxf(delta, 0.001)
	_was = position
	var up := rising > 0.0
	if up and not _seen_rising:
		Sfx.at("clone_rise", position, 0.0)
		Fx.burst(world, position + Vector3(0, 0.6, 0), Color(0.35, 0.2, 0.55), 30, 3.0, 0.3, 0.7, 1.5, true)
	_seen_rising = up
	visible = up or not world.viewer_is_body()
	if not visible:
		return
	var k := 1.0 - rising / Tuning.CLONE_WINDUP if up else 0.0
	_model.scale = Vector3.ONE * (1.0 + 0.45 * k)
	var heading := atan2(vel.x, vel.z) if vel.length() > 0.6 else _model.rotation.y
	if up:
		var to := world.host_body.smooth_position() - position
		heading = atan2(to.x, to.z)
	_model.animate(delta, vel, heading)

## Gone: in a slash if it had struck, in a puff if it only ran out.
func vanish() -> void:
	if _seen_rising:
		Sfx.at("doll_slash", position, 1.0, 0.0)
		Fx.ring(world, position, Color(0.55, 0.3, 0.9), Tuning.CLONE_REACH, 0.3)
	if visible:
		Fx.burst(world, position + Vector3(0, 0.8, 0), Color(0.3, 0.2, 0.45), 30, 3.0, 0.3, 0.8, 1.0, true)
	queue_free()
