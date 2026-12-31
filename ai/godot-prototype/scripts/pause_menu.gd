class_name PauseMenu
extends CanvasLayer

## In-game pause. Esc, or Start on any connected gamepad.
##
## Runs with PROCESS_MODE_ALWAYS so it keeps handling input while the tree is
## paused; everything else in the prototype uses _process / _physics_process and
## so stops dead, including the HUD's fading event log.

const MENU_SCENE := "res://scenes/menu.tscn"

var world: World

var _root: Control
var _buttons: VBoxContainer
var _settings: SettingsPanel
var _pad_start_held := false

func _ready() -> void:
	layer = 20                       # above the HUD, which sits on 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build()
	_root.visible = false

func is_open() -> bool:
	return _root.visible

func _build() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	_root.add_child(Ui.veil(0.72))

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(centre)

	var panel := Ui.panel()
	centre.add_child(panel)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(340, 0)
	col.add_theme_constant_override("separation", 9)
	panel.add_child(col)

	var heading := Ui.heading("Paused")
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(heading)
	col.add_child(Ui.spacer(8))

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 8)
	col.add_child(_buttons)

	_add_button("Resume", close)
	_add_button("Settings", _open_settings)
	if not Net.is_online:
		_add_button("Restart match", _restart)
	elif Net.is_host:
		_add_button("End match, back to the lobby", Net.return_to_lobby)
	_add_button("Quit to menu", _to_menu)
	_add_button("Quit to desktop", func(): get_tree().quit())

func _add_button(text: String, action: Callable) -> void:
	var b := Ui.button(text)
	b.pressed.connect(action)
	_buttons.add_child(b)

# ---------------------------------------------------------------------------
# Open / close
# ---------------------------------------------------------------------------

func toggle() -> void:
	if is_open():
		close()
	else:
		open()

func open() -> void:
	if is_open():
		return
	_root.visible = true
	# Online the match belongs to everyone, so the menu opens over a live game.
	get_tree().paused = not Net.is_online
	world.camera.sync_mouse()
	Sfx.ui("click")
	_focus_first()

func close() -> void:
	if _settings != null and is_instance_valid(_settings):
		return                       # the settings overlay owns Esc while it is up
	_root.visible = false
	get_tree().paused = false
	world.camera.sync_mouse()

func _focus_first() -> void:
	if _buttons.get_child_count() > 0:
		(_buttons.get_child(0) as Button).grab_focus()

func _open_settings() -> void:
	if _settings != null and is_instance_valid(_settings):
		return
	_settings = SettingsPanel.new()
	# Live preview: the camera sliders are only judgable against the real room.
	_settings.changed.connect(func(_key: String):
		if world != null:
			world.apply_camera()
			world.manor.set_shadows(Settings.FANCY_LIGHT))
	_settings.closed.connect(_focus_first)
	_root.add_child(_settings)

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _to_menu() -> void:
	world.quit_to_menu()

# ---------------------------------------------------------------------------
# Input
# ---------------------------------------------------------------------------

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		toggle()

func _process(_delta: float) -> void:
	# Start on any pad, edge-detected by hand for the same reason PlayerInput
	# polls raw devices: four pads cannot share one InputMap action cheaply.
	var held := false
	for pad in Input.get_connected_joypads():
		if Input.is_joy_button_pressed(pad, JOY_BUTTON_START):
			held = true
			break
	if held and not _pad_start_held:
		toggle()
	_pad_start_held = held
