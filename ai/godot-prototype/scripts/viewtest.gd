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
