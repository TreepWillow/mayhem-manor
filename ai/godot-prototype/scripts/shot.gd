extends Node

## Dev tool: load a scene, wait, save a PNG, quit.
##
##   SHOT_OUT=/tmp/a.png SHOT_AT=3 godot --path . scenes/shot.tscn
##
## SHOT_SCENE   scene to load                  (default: the match)
## SHOT_AT      seconds before the capture, comma-separated for several
## SHOT_BOTS    play solo against this many bots (default: a shared screen)
## SHOT_MAP     "manor", "nursery" or "cellars"
## SHOT_VIEW    "first" for first person, "above" for bird's eye (SHOT_ZOOM metres up)
## SHOT_STAGE   "body", "ghost" or "trunk": what you are when the match opens

func _ready() -> void:
	var path := OS.get_environment("SHOT_SCENE")
	if path.is_empty():
		path = "res://scenes/main.tscn"
	if not OS.get_environment("SHOT_BOTS").is_empty():
		Match.style = "solo"
		Match.bots = int(OS.get_environment("SHOT_BOTS"))
		Match.mode = "fragments" if OS.get_environment("SHOT_MODE") == "fragments" else "koth"
	for v in [["SHOT_MUSIC", "music_volume"], ["SHOT_SFX", "sfx_volume"]]:   # record one part of the mix
		if not OS.get_environment(v[0]).is_empty():
			Sfx.set(v[1], float(OS.get_environment(v[0])))
	Sfx.apply_volumes()
	if not OS.get_environment("SHOT_MAP").is_empty():
		Match.map = OS.get_environment("SHOT_MAP")
	# SHOT_PREP: seconds of looking round first. SHOT_TUTORIAL: the step to show.
	Tuning.INTERMISSION = float(OS.get_environment("SHOT_PREP"))
	if OS.has_environment("SHOT_TUTORIAL"):
		Match.start_tutorial()
	if OS.has_environment("SHOT_ROLE"):
		Match.ghost_role = OS.get_environment("SHOT_ROLE")
	CameraRig.set_view(maxi(0, ["third", "first", "above"].find(OS.get_environment("SHOT_VIEW"))))
	if not OS.get_environment("SHOT_ZOOM").is_empty():
		CameraRig.ZOOM = float(OS.get_environment("SHOT_ZOOM"))
	if not OS.get_environment("SHOT_SEED").is_empty():
		seed(int(OS.get_environment("SHOT_SEED")))
	add_child(load(path).instantiate())
	_stage(get_child(0), OS.get_environment("SHOT_STAGE"))
	if OS.has_environment("SHOT_TUTORIAL"):
		for i in int(OS.get_environment("SHOT_TUTORIAL")):
			(get_child(0) as World).tutorial._next()
	if not OS.get_environment("SHOT_PUT").is_empty():      # after any stage has had its turn
		get_tree().create_timer(0.6).timeout.connect(_put.bind(get_child(0) as World))
	var out := OS.get_environment("SHOT_OUT")
	if not OS.get_environment("SHOT_CAM").is_empty():
		await get_tree().create_timer(1.0).timeout
		await _cameras(get_child(0) as World, out)
		return
	if OS.get_environment("SHOT_CLICK").length() > 0:      # press a menu button by its text
		for name_ in OS.get_environment("SHOT_CLICK").split(">"):      # "One>Then another"
			await get_tree().create_timer(0.3).timeout
			for b in find_children("*", "Button", true, false):
				if (b as Button).text == name_:
					(b as Button).pressed.emit()
	var at := 0.0
	var n := 0
	for s in OS.get_environment("SHOT_AT").split(",", false):
		await get_tree().create_timer(maxf(float(s) - at, 0.05)).timeout
		at = float(s)
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		img.save_png(out.replace(".png", "_%d.png" % n))
		n += 1
	print("sounds: ", Sfx.plays)
	print("shots: %d  fps: %d" % [n, Engine.get_frames_per_second()])
	get_tree().quit()

## SHOT_STAGE "use doll", "use painting 2": you are in that thing with the body
## in front of it, and press its first (or second) button half a second in.
## "face doll" is the same seen by the body.
func _use(world: World, what: String, as_body := false) -> void:
	var kind := what.get_slice(" ", 0)
	var script: Script = World.make_object(kind).get_script()
	var me := world.players[1 if as_body else 0]
	if world.current_body_player == me:
		me.leave_body(Vector3.RIGHT)
		me._launch_time = 0.0
		world._give_body_to(world.players[0 if as_body else 1])
	for p in world.players:
		if p != world.players[0]:
			p.input = PlayerInput.new(PlayerInput.Device.NETWORK)
	var o: Possessable = world.objects.filter(func(q): return q.get_script() == script)[0]
	var out := Vector3(sin(o.yaw), 0, cos(o.yaw))
	world.host_body.global_position = world.nav.nearest_open(o.global_position + out * 2.6)
	me.global_position = o.global_position
	o.on_possessed(me)
	me.possessed = o
	me.state = Player.State.POSSESSING
	var aim := World.flat(world.host_body.global_position - o.global_position).normalized()
	me.input.look_yaw = atan2(-aim.x, -aim.z)
	world.camera._process(0.0)          # it picks its own first heading; have that over with
	world.camera.yaw = atan2(aim.x, aim.z) if as_body else atan2(-aim.x, -aim.z)
	world.camera._turn_left = 0.0
	if as_body and kind == "doll":
		world.host_body.global_position = world.nav.nearest_open(o.global_position + aim * 5.0)
	await get_tree().create_timer(0.5).timeout
	if what.ends_with(" 2"):
		if o is ObjCandle:
			o.primary(aim)
		o.secondary(aim)
	else:
		o.primary(aim)

## SHOT_CAM "x,z,yaw,pitch,height;..." in design units and degrees: a free
## camera, one picture per entry, all from the same running match.
func _cameras(w: World, out: String) -> void:
	var cam := Camera3D.new()
	cam.fov = 65.0
	add_child(cam)
	cam.make_current()
	w.camera.set_process(false)          # or walls fade round a player this camera is not following
	RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO)
	var n := 0
	for spec in OS.get_environment("SHOT_CAM").split(";", false):
		var v := spec.split_floats(",")
		cam.global_position = Vector3(v[0] * Tuning.S, v[4], v[1] * Tuning.S)
		w.camera.global_position = cam.global_position      # which storeys to draw goes by that one
		cam.global_rotation = Vector3(deg_to_rad(v[3]), deg_to_rad(v[2]), 0.0)
		await get_tree().create_timer(0.3).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(out.replace(".png", "_%d.png" % n))
		n += 1
	print("sounds: ", Sfx.plays)
	print("shots: %d  fps: %d" % [n, Engine.get_frames_per_second()])
	get_tree().quit()

## SHOT_PUT "x,floor,z,yaw": stand the player there; a floor of 1.5 is half-way up
## the stairs.
func _put(w: World) -> void:
	var v := OS.get_environment("SHOT_PUT").split_floats(",")
	var me := w.viewer()
	var who: Node3D = w.host_body if me.state == Player.State.BODY else me
	who.global_position = World.spot(Vector3(v[0], v[1], v[2]))
	w.camera.yaw = deg_to_rad(v[3])

func _stage(w: Node, what: String) -> void:
	if not w is World or what.is_empty():
		return
	var world := w as World
	var me := world.players[0]
	var other := world.players[1]
	if what.begins_with("face "):
		await _use(world, what.trim_prefix("face "), true)
		return
	if what.begins_with("use "):
		await _use(world, what.trim_prefix("use "))
		return
	if what.begins_with("power "):          # "power shade", or "power wraith seen" by the body
		var by := world.players[1 if what.ends_with("seen") else 0]
		by.ghost_role_id = what.get_slice(" ", 1)
		by.power = GhostPower.new(by)
		by._model.queue_free()
		by._model = GhostModel.new()
		by._avatar.add_child(by._model)
		by._model.build(by.color, by.ghost_role_id)
		if world.current_body_player == by:
			by.leave_body(Vector3.RIGHT)
			by._launch_time = 0.0
			world._give_body_to(world.players[0 if by != me else 1])
		for p in world.players:
			if p != me:
				p.input = PlayerInput.new(PlayerInput.Device.NETWORK)
		world.host_body.global_position = Manor.du(820, 470)
		by.global_position = Manor.du(900, 440)
		if by == me:
			by.global_position = Manor.du(700, 470)
			world.camera._process(0.0)
			world.camera.yaw = -PI / 2
		else:
			world.camera._process(0.0)
			world.camera.yaw = -PI / 2
		await get_tree().create_timer(0.6).timeout
		by.power.use(1)
		return
	if what == "memory":
		if world.current_body_player != me:
			world.current_body_player.leave_body(Vector3.RIGHT)
			world._give_body_to(me)
		world.host_body.global_position = world.fragments[0][0]
		return
	if what == "win":
		world.current_body_player.body_time = 999.0
		return
	if what == "body":
		if world.current_body_player != me:
			world.current_body_player.leave_body(Vector3.RIGHT)
			world._give_body_to(me)
		return
	if world.current_body_player == me:
		me.leave_body(Vector3.RIGHT)
		me._launch_time = 0.0
		world._give_body_to(other)
	me.global_position = Manor.du(800, 460)
	if what == "mirror":
		var glass: ObjMirror = world.objects.filter(func(o): return o is ObjMirror)[0]
		me.global_position = glass.global_position + glass.out_dir() * 1.3
		world.camera._process(0.0)
		world.camera.yaw = atan2(glass.out_dir().x, glass.out_dir().z)
	if what == "lineup":
		get_tree().create_timer(0.2).timeout.connect(func():
			for m in world.get_children():
				if m is BodyModel:
					for l in m.find_children("*", "OmniLight3D", true, false):
						l.visible = false
			world.camera.set_process(false)
			RenderingServer.global_shader_parameter_set("cut_focus", Vector4.ZERO))
		me.global_position = Manor.du(60, 60)       # keep our own cutaway clear of it
		var i := 0
		for r in Roles.body_roles():
			var b := BodyModel.new()
			world.add_child(b)
			b.position = Manor.du(655 + i * 50, 530)
			b.dress(r.id, Tuning.PLAYER_COLORS[i])
			b.animate(0.2 + i * 0.1, 3.0, -1.0, 100.0)
			i += 1
		for r in Roles.ghost_roles():
			var g := GhostModel.new()
			world.add_child(g)
			g.position = Manor.du(120 + (i - Roles.body_roles().size()) * 50, 560)
			g.build(Tuning.PLAYER_COLORS[i % 8], r.id)
			g.animate(0.1, Vector3.ZERO, 0.0)
			i += 1
	if what == "havoc":
		# Everything going off at once round a body in the Gallery.
		world.host_body.global_position = Manor.du(860, 445)
		for q in [[ObjBox, 980.0, 474.0], [ObjClock, 745.0, 408.0], [ObjBookshelf, 1562.0, 442.0], [ObjBookshelf, 520.0, 35.0]]:
			for o in world.objects:
				if is_instance_of(o, q[0]) and World.flat_dist(o.global_position, Manor.du(q[1], q[2])) < 1.0:
					o.occupant = me if q[1] > 1000.0 else other
					o.primary(Vector3.LEFT)
					if q[1] == 520.0:
						o.secondary(Vector3.LEFT)
		return
	if what == "watch":
		# From the kitchen, looking east at a body two walls away.
		me.global_position = Manor.du(260, 600)
		world.host_body.global_position = Manor.du(700, 600)
		return
	if what == "trunk":
		for o in world.objects:
			if o is ObjBox and World.flat_dist(o.global_position, Manor.du(980, 474)) < 1.0:
				me.global_position = o.global_position
		me._try_possess()
