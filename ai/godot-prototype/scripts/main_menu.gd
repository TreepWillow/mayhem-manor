extends Control

## The main menu, and the prototype's entry scene.
##
## Settings are loaded here rather than in World, so the headless self-test --
## which builds a World directly -- can never pick up a playtester's saved
## tweaks and start disagreeing with the design rules it is supposed to assert.

const GAME_SCENE := "res://scenes/main.tscn"

var _buttons: VBoxContainer
var _settings: SettingsPanel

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

	var play := Ui.button("Play")
	play.pressed.connect(_on_play)
	_buttons.add_child(play)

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

	play.grab_focus()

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
