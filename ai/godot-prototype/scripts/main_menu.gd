extends Control

## The main menu, and the prototype's entry scene.
##
## Settings are loaded here rather than in World, so the headless self-test --
## which builds a World directly -- can never pick up a playtester's saved
## tweaks and start disagreeing with the design rules it is supposed to assert.

const GAME_SCENE := "res://scenes/main.tscn"
const LOBBY_SCENE := "res://scenes/lobby.tscn"

var _buttons: VBoxContainer
var _settings: SettingsPanel
var _online: Control
var _notice: Label

func _ready() -> void:
	Settings.ensure_loaded()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Ui.background())

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(400, 0)
	col.add_theme_constant_override("separation", 8)
	centre.add_child(col)

	col.add_child(Ui.title("MAYHEM MANOR"))
	var sub := Ui.label("loop prototype  --  body / ghost rotation", 14, Ui.DIM)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(Ui.spacer(26))

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 9)
	col.add_child(_buttons)

	var play := Ui.button("Play on this screen")
	play.pressed.connect(_on_play)
	_buttons.add_child(play)

	var online := Ui.button("Play online")
	online.pressed.connect(_open_online)
	_buttons.add_child(online)

	var settings := Ui.button("Settings")
	settings.pressed.connect(_open_settings)
	_buttons.add_child(settings)

	var quit := Ui.button("Quit")
	quit.pressed.connect(func(): get_tree().quit())
	_buttons.add_child(quit)

	col.add_child(Ui.spacer(22))
	var hint := Ui.note(
		"Two keyboard players always; a third and fourth join automatically if "
		+ "gamepads are connected. Esc pauses in game.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	_notice = Ui.label("", 13, Ui.WARN)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.visible = not Net.last_notice.is_empty()
	_notice.text = Net.last_notice
	Net.last_notice = ""
	col.add_child(_notice)

	play.grab_focus()

## Host or join. Kept behind one button so the offline path stays the obvious
## one while the networked build is still finding its feet.
func _open_online() -> void:
	if _online != null and is_instance_valid(_online):
		return
	_online = Control.new()
	_online.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_online)
	_online.add_child(Ui.veil(0.8))

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_online.add_child(centre)
	var panel := Ui.panel()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(500, 0)
	col.add_theme_constant_override("separation", 9)
	panel.add_child(col)

	col.add_child(Ui.label("PLAY ONLINE", 24))
	col.add_child(Ui.note(
		"Up to %d players. The host runs the match and is the only one who sees "
		% Net.MAX_PLAYERS
		+ "the whole manor -- whoever holds the body is never sent the ghosts' positions."))
	col.add_child(Ui.rule())

	var name_edit := LineEdit.new()
	name_edit.text = Net.local_name
	name_edit.placeholder_text = "Your name"
	col.add_child(_field("Name", name_edit))

	var err := Ui.label("", 13, Ui.WARN)
	err.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var host_btn := Ui.button("Host a lobby")
	host_btn.pressed.connect(func():
		var e := Net.host_lobby(name_edit.text.strip_edges())
		if e.is_empty():
			get_tree().change_scene_to_file(LOBBY_SCENE)
		else:
			err.text = e)
	col.add_child(host_btn)

	col.add_child(Ui.rule())
	var addr := LineEdit.new()
	addr.text = "127.0.0.1"
	addr.placeholder_text = "Host address"
	col.add_child(_field("Join address", addr))

	var join_btn := Ui.button("Join")
	join_btn.pressed.connect(func():
		var e := Net.join_lobby(addr.text, name_edit.text.strip_edges())
		if e.is_empty():
			get_tree().change_scene_to_file(LOBBY_SCENE)
		else:
			err.text = e)
	col.add_child(join_btn)

	col.add_child(err)
	col.add_child(Ui.note(
		"Steam friend invites are not wired up: they need the GodotSteam "
		+ "extension, which is not in this project. The seam for it is one "
		+ "function in scripts/net.gd -- see the README."))
	col.add_child(Ui.rule())

	var back := Ui.button("Back")
	back.pressed.connect(func():
		_online.queue_free()
		_on_settings_closed())
	col.add_child(back)
	host_btn.grab_focus()

func _field(label: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Ui.label(label, 14)
	l.custom_minimum_size = Vector2(130, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	return h

func _on_play() -> void:
	get_tree().change_scene_to_file(GAME_SCENE)

func _open_settings() -> void:
	if _settings != null and is_instance_valid(_settings):
		return
	_settings = SettingsPanel.new()
	_settings.closed.connect(_on_settings_closed)
	add_child(_settings)

func _on_settings_closed() -> void:
	# Hand focus back, or keyboard and gamepad players are stranded.
	if _buttons != null and _buttons.get_child_count() > 0:
		(_buttons.get_child(0) as Button).grab_focus()
