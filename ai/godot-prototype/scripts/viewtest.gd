extends Node

## Headless test of what each player is allowed to see and hear.
##
##   godot --headless --path . scenes/viewtest.tscn
##
## The whole game rests on ghosts knowing where the body is and the body not
## knowing where the ghosts are, and in solo both sides are on this machine, so
## nothing but the presentation code stops one leaking to the other.

var failures := 0
var checks := 0

func check(cond: bool, what: String) -> void:
	checks += 1
	failures += 0 if cond else 1
	print("  %s  %s" % ["ok  " if cond else "FAIL", what])

func _glows(root: Node) -> bool:
	for m in root.find_children("*", "MeshInstance3D", true, false):
		if (m as MeshInstance3D).material_overlay != null and (m as MeshInstance3D).is_visible_in_tree():
			return true
	return false

func _frames(n: int) -> void:
	for i in n:
		await get_tree().process_frame

func _ready() -> void:
	await get_tree().process_frame
	Settings.ignore_saved = true
	Tuning.INTERMISSION = 0.0
	Match.style = "solo"
	Match.bots = 3
	Match.mode = "koth"
	var w := World.new()
	add_child(w)
	await _frames(3)
	var me := w.players[0]
	var bots: Array = w.players.slice(1)
	# Freeze the bots: this is about what is shown, not what they do.
	for p in bots:
		p.set_process(false)
		p.set_physics_process(false)
		p.input._think = 999.0

	print("\n--- camera ---")
	check(w.viewer() == me, "solo: the screen belongs to the one human")
	check(w.camera.follow, "so the camera follows them in third person")
	check(me.input.third_person, "and their controls are camera-relative")

	print("\n--- as a ghost ---")
	if w.current_body_player == me:
		me.leave_body(Vector3.RIGHT)
		w._give_body_to(bots[0])
	var body: Player = w.current_body_player
	me.global_position = Manor.du(200, 700)
	w.host_body.global_position = Manor.du(1500, 200)
	var ghost: Player = bots[1] if bots[1] != body else bots[2]
	for p in w.players:
		p.set_process(true)
	await _frames(3)
	check(not w.viewer_is_body(), "we are not the body")
	check(_glows(w.host_body), "the body glows through walls from the far end of the house")
	check(ghost._avatar.visible and _glows(ghost._avatar), "another ghost glows through walls")
	check(not _glows(me._avatar), "our own ghost does not")

	print("\n--- as the body ---")
	var heard: int = Sfx.plays.get("possess", 0)
	body.leave_body(Vector3.RIGHT)
	w._give_body_to(me)
	await _frames(3)
	check(w.viewer_is_body(), "we are the body")
	check(not _glows(w.host_body), "our own body does not glow")
	var seen := 0
	for p in bots:
		seen += int(p._avatar.visible)
	check(seen == 0, "no ghost is drawn")
	var box: Possessable = null
	for o in w.objects:
		if o is ObjBox and o.occupant == null:
			box = o
			break
	var hider: Player = bots[2]
	if hider.state == Player.State.POSSESSING:
		hider._release()
	await _frames(2)
	heard = Sfx.plays.get("possess", 0)
	var creaks: int = Sfx.plays.get("creak", 0)
	hider.global_position = box.global_position
	hider._try_possess()
	await _frames(3)
	check(hider.possessed != null, "a ghost hides in a %s" % box.display_name.to_lower())
	check(not _glows(hider.possessed), "which does not glow for the body")
	check(not hider.possessed.occupant_known(), "nor say who is inside")
	check(Sfx.plays.get("possess", 0) == heard, "the body does not hear the ghost go in")
	check(Sfx.plays.get("creak", 0) > creaks, "but does hear the furniture creak")

	print("\n--- first person ---")
	var cam := w.camera
	var drawn := func(root: Node) -> int:         # how much of it this camera draws
		var n := 0
		for m in root.find_children("*", "MeshInstance3D", true, false):
			if not m.has_meta("no_glow") and m.is_visible_in_tree() and (m.layers & cam.cull_mask) != 0:
				n += 1
		return n
	check(not cam.first_person() and drawn.call(w.host_body.model()) > 0, "it is off unless asked for")
	var key := InputEventKey.new()
	key.keycode = KEY_V
	key.pressed = true
	cam._unhandled_input(key)
	check(CameraRig.FIRST_PERSON, "V switches to it")
	await get_tree().create_timer(0.6).timeout
	var eye := w.host_body.smooth_position() + Vector3(0, CameraRig.EYE_BODY, 0)
	check(cam.first_person() and cam.global_position.distance_to(eye) < 0.15, "the camera is at the body's eyes")
	check(drawn.call(w.host_body.model()) == 0, "which do not see their own head")
	check(cam._hand.visible, "but do see the hand with the lantern")
	seen = 0
	for p in bots:
		seen += int(p._avatar.visible)
	check(seen == 0 and not _glows(hider.possessed), "and still no ghosts")
	me.input.look_yaw = 0.0
	cam.yaw = 1.1
	cam.pitch = 0.6
	await _frames(2)
	var ahead := Basis(Vector3.UP, 1.1) * Vector3.FORWARD
	check(me.input.aim_dir(me.global_position, cam).angle_to(ahead) < 0.03, "looking up still aims straight ahead")
	var glass: ObjMirror = null
	for o in w.objects:
		if o is ObjMirror and World.flat_dist(o.global_position, w.host_body.global_position) > 6.0:
			glass = o
	cam.yaw = atan2(glass.out_dir().x, glass.out_dir().z)          # nose to the wall
	w.warp_body(glass.global_position + glass.out_dir() * 1.25)
	await _frames(4)
	check((Basis(Vector3.UP, cam.yaw) * Vector3.FORWARD).dot(glass.out_dir()) > 0.98, "out of a mirror, we face the room and not the wall")
	me.leave_body(Vector3.RIGHT)
	me._launch_time = 0.0
	w._give_body_to(body)
	await get_tree().create_timer(0.6).timeout
	check(drawn.call(w.host_body.model()) > 0 and _glows(w.host_body), "thrown out, we see the body again, glowing")
	check(drawn.call(me._avatar) == 0 and not cam._hand.visible, "and not our own ghost, nor the hand")
	var bad := []
	var tried := {}
	for o in w.objects.duplicate():
		if not is_instance_valid(o) or tried.has(o.display_name):
			continue
		if o.occupant != null:
			o.occupant.release_object()
		tried[o.display_name] = true
		me.release_object()
		me.global_position = o.global_position
		o.on_possessed(me)
		me.possessed = o
		me.state = Player.State.POSSESSING
		await get_tree().create_timer(0.35).timeout
		var off := World.flat_dist(cam.global_position, o.anchor())
		if drawn.call(o) > 0 or off > 0.5 or cam.global_position.y < 0.05 or cam.global_position.y > Manor.CEILING:
			bad.append("%s (%d drawn, %.1f m off, %.1f m up)" % [o.display_name, drawn.call(o), off, cam.global_position.y])
	var kinds := {}
	for o in w.objects:
		kinds[o.display_name] = true
	check(tried.size() == kinds.size() and bad.is_empty(), "we can look out of all %d kinds of furniture here %s" % [kinds.size(), bad if not bad.is_empty() else ""])
	print("        ", ", ".join(tried.keys()))
	var last := me.possessed
	cam._unhandled_input(key)
	await get_tree().create_timer(0.6).timeout
	check(cam.overhead() and not cam.first_person() and drawn.call(last) > 0, "V again: looking down on the house")
	check(not w.manor.upper.visible and cam.global_position.y > 8.0 and -cam.global_basis.z.y < -0.9, "with the roof off")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	var was_up := cam.global_position.y
	for i in 12:
		cam._unhandled_input(wheel)
	await get_tree().create_timer(0.8).timeout
	check(cam.global_position.y > was_up + 4.0, "the wheel zooms out")
	var shown := func(p: Vector3) -> bool:
		return cam.is_position_in_frustum(p)
	check(shown.call(Vector3(0.5, 0, 0.5)) and shown.call(Vector3(Tuning.ROOM_W - 0.5, 0, Tuning.ROOM_H - 0.5)), "until the whole floor is in sight")
	CameraRig.ZOOM = 17.0
	me.release_object()
	if DisplayServer.get_name() != "headless":
		check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "and the mouse is there to point with")
	body.leave_body(Vector3.RIGHT)
	w._give_body_to(me)
	# A haunting in the next room, and one in this one.
	var tells := {}
	for o in w.objects:
		if not is_instance_valid(o) or o is ObjDoor or o is ObjMirror or o.occupant != null:
			continue
		var clear: bool = World.flat_dist(o.global_position, w.host_body.global_position) < 9.0 and w.body_may_see(o.global_position, o.radius + 0.5)
		if tells.has(clear) or (not clear and w.body_may_see(o.global_position, o.radius + 0.5)):
			continue
		o.occupant = hider
		o.on_possessed(hider)
		await _frames(2)
		tells[clear] = o._halo.visible
		o.occupant = null
		await _frames(2)
	check(tells.get(false, true) == false, "it does not tell the body what is haunted in another room")
	check(tells.get(true, false) == true, "only what they could see for themselves")
	me.leave_body(Vector3.RIGHT)
	me._launch_time = 0.0
	w._give_body_to(body)
	last = null
	for o in w.objects:
		if is_instance_valid(o) and o is ObjBookshelf:
			last = o
	me.global_position = last.global_position
	last.on_possessed(me)
	me.possessed = last
	me.state = Player.State.POSSESSING
	cam._unhandled_input(key)
	await get_tree().create_timer(0.8).timeout
	check(not cam.overhead() and not cam.first_person() and w.manor.upper.visible and drawn.call(last) > 0, "V a third time: back behind it, roof on")
	check(cam.global_position.distance_to(last.global_position) > 1.0, "with the camera standing off")
	me.release_object()

	if DisplayServer.get_name() != "headless":       # which has no mouse to show
		print("\n--- the mouse ---")
		process_mode = Node.PROCESS_MODE_ALWAYS
		w.process_mode = Node.PROCESS_MODE_PAUSABLE
		await _frames(2)
		check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "playing, the mouse turns the camera")
		w._pause.open()
		await _frames(3)
		check(get_tree().paused and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "paused, there is a pointer to click with")
		w._pause._open_settings()
		await _frames(3)
		check(Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "in Settings too")
		w._pause._settings.close()
		await _frames(3)
		w._pause.close()
		await _frames(3)
		check(Input.mouse_mode == Input.MOUSE_MODE_CAPTURED, "and resuming takes it back")

	print("\n--- sounds ---")
	var missing: Array = []
	var asked := {}
	var re := RegEx.create_from_string("Sfx\\.(?:at|ui|loop_on)\\(\"([a-z_]+)\"|\"([a-z_]+)\" if [a-z ]+ else \"([a-z_]+)\", global")
	for f in DirAccess.get_files_at("res://scripts"):
		if not f.ends_with(".gd") or f == "viewtest.gd":
			continue
		for m in re.search_all(FileAccess.get_file_as_string("res://scripts/" + f)):
			for i in range(1, 4):
				if not m.get_string(i).is_empty():
					asked[m.get_string(i)] = true
	for id in ["step1", "step2", "step3", "step4", "win", "lose", "rain", "music_menu", "music_game", "music_game_heat"]:
		asked[id] = true
	for id in asked:
		if Sfx.stream(id) == null:
			missing.append(id)
	check(asked.size() > 30, "%d sounds are asked for" % asked.size())
	check(missing.is_empty(), "every one of them exists%s" % ("" if missing.is_empty() else ": missing %s" % str(missing)))

	print("\n  %d checks, %d failures\n" % [checks, failures])
	get_tree().quit(1 if failures > 0 else 0)
