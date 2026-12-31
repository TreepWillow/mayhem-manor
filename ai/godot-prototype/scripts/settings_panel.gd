class_name SettingsPanel
extends Control

## The Settings screen, shared by the main menu and the pause menu.
##
## Rows are built from Settings.knobs(), so this file never names a knob. Each
## row shows the value, a note on what moving it does to the match, and -- once
## you have moved it -- what it was, because a prototype's numbers are only
## worth arguing about if you can see which ones you have already changed.

signal closed
## Emitted after any knob moves. The pause menu uses it to re-aim the camera
## live, so the tilt and height sliders can be judged while you watch them.
signal changed(key: String)

var _rows: Array = []        # [{knob, value: Label, control: Control}]
var _first_control: Control

func _ready() -> void:
	# Both anchors and offsets: this panel is parented to a plain Control in the
	# main menu, which (unlike a CanvasLayer) will otherwise leave it at its own
	# minimum size in the top-left corner instead of covering the screen.
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Ui.veil(0.80))

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel := Ui.panel()
	centre.add_child(panel)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(660, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	col.add_child(Ui.heading("Settings"))
	col.add_child(Ui.note(
		"Changes apply straight away and are remembered. Below the first few, these "
		+ "are the balance numbers playtests exist to argue with."))
	var controls := Ui.button("Controls: change keys and buttons")
	controls.pressed.connect(func():
		var page := ControlsPanel.new()
		page.closed.connect(controls.grab_focus)
		add_child(page))
	col.add_child(controls)
	col.add_child(Ui.rule())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 355)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)

	# Keeps the right-aligned value readouts clear of the scrollbar.
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 18)
	scroll.add_child(gutter)

	var list := VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 14)
	gutter.add_child(list)

	for k in Settings.knobs():
		_add_row(list, k)

	col.add_child(Ui.rule())

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	col.add_child(actions)

	var reset := Ui.button("Reset to defaults")
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(_on_reset)
	actions.add_child(reset)

	var back := Ui.button("Back")
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(close)
	actions.add_child(back)

	_refresh()
	if _first_control != null:
		_first_control.grab_focus()

func _add_row(list: VBoxContainer, k: Dictionary) -> void:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 3)
	list.add_child(row)

	var head := HBoxContainer.new()
	row.add_child(head)
	var name_label := Ui.label(k.label, 15)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(name_label)
	var value_label := Ui.label("", 15, Ui.ACCENT)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	head.add_child(value_label)

	var control: Control
	if k.type == "bool":
		var t := Ui.toggle(k)
		t.toggled.connect(func(on: bool): _apply(k, on))
		control = t
	else:
		var s := Ui.slider(k)
		s.value_changed.connect(func(v: float): _apply(k, v))
		control = s
	row.add_child(control)
	if not str(k.note).is_empty():
		row.add_child(Ui.note(k.note))

	if _first_control == null and not Settings.locked(k):
		_first_control = control
	if Settings.locked(k):
		if control is Slider:
			(control as Slider).editable = false
		else:
			(control as BaseButton).disabled = true
		control.modulate.a = 0.35
		control.focus_mode = Control.FOCUS_NONE
	_rows.append({"knob": k, "value": value_label, "control": control})

func _apply(k: Dictionary, v: Variant) -> void:
	if Settings.locked(k):
		return
	k.setter.call(v)
	Net.rules_changed()
	_refresh()
	Settings.save()
	changed.emit(k.key)

func _on_reset() -> void:
	Settings.reset()
	Net.rules_changed()
	# Push the restored values back into the widgets without re-firing setters.
	for entry in _rows:
		var k: Dictionary = entry.knob
		var control := entry.control as Control
		if control is CheckButton:
			(control as CheckButton).set_pressed_no_signal(bool(k.getter.call()))
		elif control is HSlider:
			(control as HSlider).set_value_no_signal(float(k.getter.call()))
	_refresh()
	Settings.save()
	changed.emit("")

func _refresh() -> void:
	for entry in _rows:
		var k: Dictionary = entry.knob
		var l := entry.value as Label
		l.text = Settings.text_of(k)
		if Settings.locked(k):
			l.text += "   (set by the host)"
			l.add_theme_color_override("font_color", Color(1, 1, 1, 0.5))
			continue
		if Settings.is_default(k):
			l.add_theme_color_override("font_color", Ui.ACCENT)
		else:
			# Changed from what tuning.gd compiles in -- say what it was.
			var d = Settings.default_of(k.key)
			var was := ("on" if d else "off") if k.type == "bool" else ("%s" % d)
			if k.has("names"):
				was = k.names[int(d)]
			l.text = "%s   (was %s)" % [l.text, was]
			l.add_theme_color_override("font_color", Ui.WARN)

func close() -> void:
	Settings.save()
	closed.emit()
	queue_free()

func _exit_tree() -> void:
	Settings.save()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo \
			and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
