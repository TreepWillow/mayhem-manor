class_name ControlsPanel
extends Control

## Settings -> Controls. Press a button, press the key you want, done.
##
## Built from Binds.PAGES, so this file never names an action.

signal closed

var _caps := []                  # [{section, action, slot, button}]
var _waiting := {}               # the entry above that wants the next press
var _say: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Ui.veil(0.92))
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)
	var panel := Ui.panel()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(660, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	col.add_child(Ui.heading("Controls"))
	_say = Ui.label("", 13, Ui.ACCENT)
	col.add_child(_say)
	col.add_child(Ui.rule())

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 410)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus = true
	col.add_child(scroll)
	var gutter := MarginContainer.new()
	gutter.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gutter.add_theme_constant_override("margin_right", 18)
	scroll.add_child(gutter)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 7)
	gutter.add_child(list)
	for section in Binds.PAGES:
		if not _caps.is_empty():
			list.add_child(Ui.spacer(8))
		list.add_child(Ui.label(Binds.PAGES[section][0], 15, Ui.ACCENT))
		for row in Binds.PAGES[section][1]:
			_add_row(list, section, row[0], row[1])
	list.add_child(Ui.spacer(4))
	list.add_child(Ui.note("Esc and the Start button always open the menu. On a gamepad the left stick moves and the right stick looks."))

	col.add_child(Ui.rule())
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	col.add_child(actions)
	var reset := Ui.button("Reset controls")
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(func():
		Binds.reset()
		_refresh("Everything is back to how it started."))
	actions.add_child(reset)
	var back := Ui.button("Back")
	back.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back.pressed.connect(close)
	actions.add_child(back)
	_refresh()
	(_caps[0].button as Button).grab_focus()

func _add_row(list: VBoxContainer, section: String, action: String, what: String) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	list.add_child(h)
	var l := Ui.label(what, 14)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(l)
	for slot in Binds.SLOTS:
		var b := Ui.button("")
		b.custom_minimum_size = Vector2(170, 38)
		b.add_theme_font_override("font", Ui.body_font())
		b.add_theme_font_size_override("font_size", 14)
		var entry := {"section": section, "action": action, "slot": slot, "button": b}
		b.pressed.connect(func(): _ask(entry))
		b.draw.connect(func(): _draw_cap(entry))
		h.add_child(b)
		_caps.append(entry)

func _draw_cap(e: Dictionary) -> void:
	var binds := Binds.of(e.section, e.action)
	if _waiting == e or e.slot >= binds.size():
		return
	var bind: Array = binds[e.slot]
	var b: Button = e.button
	var w := Binds.width(bind)
	Binds.draw(b, Vector2((b.size.x - w) / 2.0, (b.size.y - Binds.CAP_H) / 2.0), bind)

func _refresh(words := "") -> void:
	_say.text = words if not words.is_empty() else "Pick one, then press the key or button you want. The second column is an optional spare."
	for e in _caps:
		var b: Button = e.button
		b.text = ""
		if _waiting == e:
			b.text = "Press..."
		elif e.slot >= Binds.of(e.section, e.action).size():
			b.text = "--"
		b.queue_redraw()

func _ask(e: Dictionary) -> void:
	_waiting = e
	_refresh("Press a %s for \"%s\". Esc to cancel%s." % ["gamepad button" if e.section == "pad" else "key or mouse button",
		Binds.label_of(e.section, e.action), ", Delete to empty it" if e.slot > 0 else ""])

func _input(event: InputEvent) -> void:
	if _waiting.is_empty() or event is InputEventMouseMotion:
		return
	var bind := Binds.from_event(event)
	if bind.is_empty():
		return
	get_viewport().set_input_as_handled()
	var e := _waiting
	if bind == ["key", KEY_ESCAPE] or bind == ["joy", JOY_BUTTON_START]:
		_waiting = {}
		_refresh()
		return
	if bind == ["key", KEY_DELETE] and e.slot > 0:
		Binds.clear(e.section, e.action, e.slot)
		_waiting = {}
		_refresh()
		return
	if not Binds.allowed(e.section, bind):
		_say.text = "That one is for %s. Press a %s, or Esc to cancel." % (["a keyboard or mouse", "gamepad button"] if e.section == "pad" else ["a gamepad", "key or mouse button"])
		return
	var from := Binds.assign(e.section, e.action, e.slot, bind)
	_waiting = {}
	if from.begins_with("!"):
		_refresh("\"%s\" is only on %s. Give it another one first." % [Binds.label_of(e.section, from.trim_prefix("!")), Binds.text(bind)])
	elif not from.is_empty():
		_refresh("Swapped with \"%s\"." % Binds.label_of(e.section, from))
	else:
		_refresh()

func close() -> void:
	closed.emit()
	queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and (event as InputEventKey).keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		close()
