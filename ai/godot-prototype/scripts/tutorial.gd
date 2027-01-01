class_name Tutorial
extends CanvasLayer

## The tutorial: a real match in the Old Manor with one other player in it, who
## does only what the lesson needs. Each step says one thing, points at it, and
## waits until it has been done. Enter moves on regardless, so nobody gets stuck.

const CARD := Vector2(560, 138)

var world: World
var step := -1

var _me: Player
var _them: Player                 # stands still as the body, then haunts you
var _trunk: ObjBox                # what both of you take turns in
var _stand := Vector3.ZERO        # and where the body stands to be hit by it
var _steps: Array = []
var _card: Control
var _t := 0.0                     # since this step began
var _praise := 0.0                # a moment to see that it worked
var _swing := 0.0
var _mark: Variant = null         # whatever the step is counting from
var _count := 0.0
var _done: Control

func _ready() -> void:
	layer = 11
	_me = world.players[0]
	_them = world.players[1]
	_choose_trunk()
	_card = Control.new()
	_card.set_anchors_preset(Control.PRESET_FULL_RECT)
	_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_card.draw.connect(_draw_card)
	add_child(_card)
	world.host_body.global_position = _stand
	_write()
	_next()

## A trunk with room beside it for somebody to stand and be lunged at.
func _choose_trunk() -> void:
	var least := INF
	for o in world.objects:
		if not (o is ObjBox) or o is ObjChair:
			continue
		for i in 8:
			var at: Vector3 = o.position + Vector3.FORWARD.rotated(Vector3.UP, i * TAU / 8.0) * 2.0
			var d := World.plan_dist(at, _me.position)
			if d > 5.0 and d < least and world.nav.is_open(at) and world.open_between(o.position, at) \
					and world.room_at(at) == world.room_at(o.position):
				least = d
				_trunk = o
				_stand = at

## {title, text, keys: [[key, what]], at: where to point, begin, tick, done}
func _write() -> void:
	var trunk := func(): return _trunk.global_position + Vector3(0, 1.5, 0) if is_instance_valid(_trunk) else null
	_steps = [
		{"title": "You are a ghost", "text": "Everybody in this house is, except one. Drift about, and look round.",
			"keys": [[Binds.move_name("p1"), "Move"], ["Right stick" if Binds.on_pad else "Mouse", "Look round"]],
			"done": func(): return _count > 4.0,
			"tick": func(d): _count += _me.pace() * d},
		{"title": "Walls do not stop you", "text": "Drift straight through one, into another room.",
			"begin": func(): _mark = world.room_at(_me.global_position),
			"done": func():
				var room := world.room_at(_me.global_position)
				return not room.is_empty() and room != _mark},
		{"title": "Rush", "text": "Hold it to go faster. Most ghosts leave a trail of dust when they do, and that the living can see.",
			"keys": [[Binds.prompt("run"), "Hold to rush"]],
			"done": func(): return _count > 1.0,
			"tick": func(d): _count += d if _me.input.pressed(PlayerInput.A_RUN) and _me.pace() > 1.0 else 0.0},
		{"title": "Your own ability", "text": "Each kind of ghost has its own. You are a Shade: point at the floor somewhere, and be there.",
			"keys": [[Binds.prompt("primary"), "Teleport"]],
			"begin": func(): _me.power.cd = [0.0, 0.0],
			"done": func(): return _me.power.cd[0] > 0.0},
		{"title": "Get into the furniture", "text": "Whoever is standing by that trunk has the body. There is only one, and every ghost wants it. Go to the trunk and climb in.",
			"keys": [[Binds.prompt("confirm"), "Possess the trunk"]], "at": trunk,
			"done": func(): return _in_trunk(_me)},
		{"title": "Strike", "text": "Point at them and lunge. Every piece of furniture attacks in its own way: the buttons below always say how.",
			"keys": [[Binds.prompt("primary"), "Lunge"]], "at": trunk,
			"begin": func(): _me.damage_dealt = 0.0,
			"done": func(): return _me.damage_dealt > 0.0},
		{"title": "Take the body", "text": "When the body's Sanity runs out its owner is thrown out, and whoever hurt it most gets it. They are nearly done: hit them again.",
			"keys": [[Binds.prompt("primary"), "Lunge"]], "at": trunk,
			"begin": func(): _them.sanity = 10.0,
			"done": func(): return _me.state == Player.State.BODY},
		{"title": "Now you have the body", "text": "And now they are after you. You cannot see ghosts, only what they do: glowing eyes, shaking furniture, dust. Your Sanity, at the top, runs down all the time.",
			"info": true},
		{"title": "Dodge", "text": "Something has got into the trunk. Stand near it. It rears back before it strikes: roll just as it does.",
			"keys": [[Binds.prompt("confirm"), "Dodge"]], "at": trunk,
			"begin": func():
				_mark = world.stat_blocks
				_haunt_trunk()
				_swing = 3.0,
			"tick": _attack,
			"done": func(): return world.stat_blocks > _mark},
		{"title": "See it your way", "text": "From behind, through your own eyes, or from above. The map in the corner shows where you are and, to a ghost, where the body is.",
			"keys": [[Binds.prompt("view"), "Change the view"]], "info": true,
			"begin": func(): _mark = CameraRig.view_now(),
			"done": func(): return CameraRig.view_now() != _mark},
		{"title": "How to win", "text": "King of the Hill: hold the body longest, counted top left. Memory Fragments: as the body, collect your golden memories, then leave by the front door. Big houses have stairs; ghosts float between floors.",
			"info": true},
	]

func _in_trunk(p: Player) -> bool:
	return p.state == Player.State.POSSESSING and p.possessed == _trunk

## The corner boxes with everybody's scores, once they mean something.
func scores() -> bool:
	return step >= _steps.size() - 1

## Where the marker points, or null.
func target() -> Variant:
	if step < 0 or step >= _steps.size() or _praise > 0.0 or not _steps[step].has("at") or _in_trunk(_me):
		return null
	return _steps[step].at.call()

func _next() -> void:
	step += 1
	_t = 0.0
	_count = 0.0
	_praise = 0.0
	if step >= _steps.size():
		_finish()
		return
	_catch_up()
	if _steps[step].has("begin"):
		_steps[step].begin.call()

## Somebody who skips ahead still needs to be who the step is about.
func _catch_up() -> void:
	var body_steps := step >= 7
	if body_steps and _me.state != Player.State.BODY:
		_me.damage_dealt = 50.0
		world.eject_body()

func _process(delta: float) -> void:
	var d := delta / Engine.time_scale
	_t += d
	for p in world.players:            # nobody wins this one
		p.body_time = 0.0
	# Neither of you can be thrown out of the body except by the lesson.
	if world.current_body_player == _me:
		_me.sanity = maxf(_me.sanity, 30.0)
	elif step < 6:
		_them.sanity = maxf(_them.sanity, 60.0)
	else:
		_them.sanity = maxf(_them.sanity, 8.0)
	if step < _steps.size():
		var s: Dictionary = _steps[step]
		if _praise > 0.0:
			_praise -= d
			if _praise <= 0.0:
				_next()
		else:
			if s.has("tick"):
				s.tick.call(d)
			if _t > 0.4 and s.has("done") and s.done.call():
				_praise = 1.0
				Sfx.ui("fragment", -6.0)
	_card.queue_redraw()

func _haunt_trunk() -> void:
	if not is_instance_valid(_trunk):
		return
	_them.release_object()
	_them._launch_time = 0.0
	_them.global_position = _trunk.global_position
	_them.possessed = _trunk
	_them.state = Player.State.POSSESSING
	_trunk.on_possessed(_them)

## It lunges whenever you are near enough to be taught something by it.
func _attack(d: float) -> void:
	_swing -= d
	if not is_instance_valid(_trunk) or _trunk.occupant != _them:
		_haunt_trunk()
	elif _swing <= 0.0 and _trunk.is_ready() and _trunk.dist_to_body() < 3.6:
		_swing = 1.2
		_trunk.primary(World.flat(world.host_body.global_position - _trunk.global_position))

func _unhandled_input(event: InputEvent) -> void:
	if _done != null or world.menu_open():
		return
	if Binds.hit(event, "p1", "ready") or Binds.hit(event, "pad", "ready"):
		get_viewport().set_input_as_handled()
		Sfx.ui("click")
		_next()

# ---------------------------------------------------------------------------

func _draw_card() -> void:
	if step < 0 or step >= _steps.size():
		return
	var s: Dictionary = _steps[step]
	var r := Rect2(Vector2((_card.size.x - CARD.x) / 2.0, 84.0), CARD)
	var good := _praise > 0.0
	_card.draw_style_box(Ui.flat(Color(0.07, 0.04, 0.07, 0.93), Color(0.45, 0.85, 0.5) if good else HudLayer.GILT, 2, 9, 0), r)
	var at := r.position + Vector2(20, 0)
	_card.draw_string(Ui.head_font(), at + Vector2(0, 32), "Well done" if good else s.title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22,
		Color(0.65, 0.95, 0.65) if good else HudLayer.GILT)
	_card.draw_string(Ui.body_font(), at + Vector2(0, 30), "%d of %d" % [step + 1, _steps.size()], HORIZONTAL_ALIGNMENT_RIGHT, CARD.x - 40, 13, Color(1, 1, 1, 0.5))
	_card.draw_multiline_string(Ui.body_font(), at + Vector2(0, 55), s.text, HORIZONTAL_ALIGNMENT_LEFT, CARD.x - 40, 15, 3, HudLayer.PAPER)
	var x := at.x
	var y := r.end.y - 36.0
	for k in s.get("keys", []):
		Binds.draw(_card, Vector2(x, y), k[0])
		x += Binds.width(k[0]) + 8.0
		_card.draw_string(Ui.head_font(), Vector2(x, y + 18), k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16, HudLayer.PAPER)
		x += Ui.head_font().get_string_size(k[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x + 22.0
	var key: Variant = Binds.prompt("ready")
	var info: bool = s.get("info", false)
	var word := "Next" if info else "Skip"
	var w := Ui.body_font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	Binds.draw(_card, Vector2(r.end.x - 28 - w - Binds.width(key), y), key, 1.0 if info else 0.5)
	_card.draw_string(Ui.body_font(), Vector2(r.end.x - 20 - w, y + 18), word, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(1, 1, 1, 0.95 if info else 0.5))

func _finish() -> void:
	world.mouse_wanted = true
	world.camera.sync_mouse()
	_done = Control.new()
	_done.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_done)
	_done.add_child(Ui.veil(0.55))
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_done.add_child(centre)
	var panel := Ui.panel()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(420, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(Ui.heading("That is all there is to it"))
	var rest := Ui.label("There are sixteen kinds of furniture and four kinds of ghost to try. Each match starts with time to look around.", 15)
	rest.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(rest)
	col.add_child(Ui.spacer(6))
	var bots := Ui.button("Play against bots")
	bots.pressed.connect(func():
		Match.open_bots = true
		world.quit_to_menu())
	col.add_child(bots)
	var again := Ui.button("Do it again")
	again.pressed.connect(func(): get_tree().reload_current_scene())
	col.add_child(again)
	var back := Ui.button("Main menu")
	back.pressed.connect(func(): world.quit_to_menu())
	col.add_child(back)
	bots.grab_focus()
