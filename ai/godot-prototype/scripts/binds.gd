class_name Binds
extends RefCounted

## Which key, mouse button or gamepad button does what, and how to say so.
##
## Everything that reads a button asks here, and everything that names one on
## screen draws it from here, so a remapped key can never leave a hint lying.
##
## A bind is [kind, code]: ["key", KEY_W], ["mouse", 1], ["joy", 0], ["axis", 5].
## Each action holds up to two. Esc and Start always open the menu, and the
## sticks always move and look: there has to be a way back.

const PATH := "user://controls.cfg"
const SLOTS := 2

## section -> [title, [[action, label], ...]]
const PAGES := {
	"p1": ["Keyboard and mouse", [["up", "Move forward"], ["down", "Move back"], ["left", "Move left"], ["right", "Move right"],
		["confirm", "Dodge / Possess / Leave"], ["primary", "First ability"], ["secondary", "Second ability"],
		["run", "Rush, as a ghost"], ["rise", "Up a floor, as a ghost"], ["sink", "Down a floor, as a ghost"],
		["view", "Change the view"], ["ready", "Ready to start / Next step"], ["help", "Show or hide the controls"]]],
	"pad": ["Gamepad", [["confirm", "Dodge / Possess / Leave"], ["primary", "First ability"], ["secondary", "Second ability"],
		["run", "Rush, as a ghost"], ["rise", "Up a floor, as a ghost"], ["sink", "Down a floor, as a ghost"], ["view", "Change the view"],
		["ready", "Ready to start / Next step"]]],
	"p2": ["Second player, sharing the keyboard", [["up", "Move up"], ["down", "Move down"], ["left", "Move left"], ["right", "Move right"],
		["confirm", "Dodge / Possess / Leave"], ["primary", "First ability"], ["secondary", "Second ability"], ["run", "Rush, as a ghost"]]],
}

const DEFAULTS := {
	"p1": {"up": [["key", KEY_W]], "down": [["key", KEY_S]], "left": [["key", KEY_A]], "right": [["key", KEY_D]],
		"confirm": [["key", KEY_SPACE]], "primary": [["mouse", MOUSE_BUTTON_LEFT]], "secondary": [["mouse", MOUSE_BUTTON_RIGHT]],
		"run": [["key", KEY_SHIFT]], "rise": [["key", KEY_E]], "sink": [["key", KEY_Q]], "view": [["key", KEY_V]],
		"ready": [["key", KEY_ENTER], ["key", KEY_KP_ENTER]], "help": [["key", KEY_H]]},
	"pad": {"confirm": [["joy", JOY_BUTTON_A]], "primary": [["joy", JOY_BUTTON_X], ["axis", JOY_AXIS_TRIGGER_RIGHT]],
		"secondary": [["joy", JOY_BUTTON_Y], ["axis", JOY_AXIS_TRIGGER_LEFT]],
		"run": [["joy", JOY_BUTTON_LEFT_STICK], ["joy", JOY_BUTTON_RIGHT_SHOULDER]],
		"rise": [["joy", JOY_BUTTON_DPAD_UP]], "sink": [["joy", JOY_BUTTON_DPAD_DOWN]], "view": [["joy", JOY_BUTTON_RIGHT_STICK]],
		"ready": [["joy", JOY_BUTTON_BACK]]},
	"p2": {"up": [["key", KEY_UP]], "down": [["key", KEY_DOWN]], "left": [["key", KEY_LEFT]], "right": [["key", KEY_RIGHT]],
		"confirm": [["key", KEY_M]], "primary": [["key", KEY_PERIOD]], "secondary": [["key", KEY_COMMA]], "run": [["key", KEY_SLASH]]},
}

static var _now := DEFAULTS.duplicate(true)
## The last thing touched was a gamepad, so hints should name its buttons.
static var on_pad := false

# ---------------------------------------------------------------------------
# Reading
# ---------------------------------------------------------------------------

static func of(section: String, action: String) -> Array:
	return _now[section].get(action, [])

static func down(section: String, action: String, pad := -1) -> bool:
	for b in of(section, action):
		match b[0]:
			"key":
				if Input.is_key_pressed(b[1]): return true
			"mouse":
				if Input.is_mouse_button_pressed(b[1]): return true
			"joy":
				if pad >= 0 and Input.is_joy_button_pressed(pad, b[1]): return true
			"axis":
				if pad >= 0 and Input.get_joy_axis(pad, b[1]) > 0.4: return true
	return false

static func move(section: String) -> Vector2:
	return Vector2(float(down(section, "right")) - float(down(section, "left")),
		float(down(section, "down")) - float(down(section, "up")))

## Is this event the moment one of this action's buttons goes down?
static func hit(event: InputEvent, section: String, action: String) -> bool:
	var b := from_event(event)
	return not b.is_empty() and of(section, action).has(b)

## The bind an event would make, or [] if it is not a press of something bindable.
static func from_event(event: InputEvent) -> Array:
	if event is InputEventKey and event.pressed and not event.echo:
		return ["key", int((event as InputEventKey).keycode)]
	if event is InputEventMouseButton and event.pressed:
		var i := int((event as InputEventMouseButton).button_index)
		return [] if i >= MOUSE_BUTTON_WHEEL_UP and i <= MOUSE_BUTTON_WHEEL_RIGHT else ["mouse", i]      # a wheel cannot be held
	if event is InputEventJoypadButton and event.pressed:
		return ["joy", int((event as InputEventJoypadButton).button_index)]
	if event is InputEventJoypadMotion and event.axis in [JOY_AXIS_TRIGGER_LEFT, JOY_AXIS_TRIGGER_RIGHT] and event.axis_value > 0.6:
		return ["axis", int(event.axis)]
	return []

static func note_device(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		on_pad = true
	elif event is InputEventKey or event is InputEventMouse:
		on_pad = false

# ---------------------------------------------------------------------------
# Changing
# ---------------------------------------------------------------------------

static func allowed(section: String, bind: Array) -> bool:
	if bind.is_empty() or bind == ["key", KEY_ESCAPE] or bind == ["joy", JOY_BUTTON_START]:
		return false
	var pad: bool = bind[0] in ["joy", "axis"]
	return pad == (section == "pad")

## Put `bind` in a slot. If another action on the same page had it, that action
## gets what was here instead, so nothing is ever doubled up or left without.
## Returns the action it was taken from, or "".
static func assign(section: String, action: String, slot: int, bind: Array) -> String:
	var mine: Array = _now[section][action]
	var old: Array = mine[slot] if slot < mine.size() else []
	var robbed := ""
	for other in _now[section]:
		var at: int = _now[section][other].find(bind)
		if at < 0:
			continue
		if other == action:
			if at == slot:
				return ""
			mine.remove_at(at)
			slot = mini(slot, mine.size())
			break
		robbed = other
		if old.is_empty():
			if _now[section][other].size() == 1:
				return "!" + other          # it would be left with nothing: refuse
			_now[section][other].remove_at(at)
		else:
			_now[section][other][at] = old
	if slot < mine.size():
		mine[slot] = bind
	else:
		mine.append(bind)
	save()
	return robbed

## Empty a slot, unless it is the only one the action has.
static func clear(section: String, action: String, slot: int) -> void:
	var mine: Array = _now[section][action]
	if slot < mine.size() and mine.size() > 1:
		mine.remove_at(slot)
		save()

static func reset() -> void:
	_now = DEFAULTS.duplicate(true)
	save()

static func label_of(section: String, action: String) -> String:
	for row in PAGES[section][1]:
		if row[0] == action:
			return row[1]
	return action

static func save() -> void:
	if Settings.ignore_saved or not Settings.loaded():
		return
	var c := ConfigFile.new()
	for s in _now:
		for a in _now[s]:
			c.set_value(s, a, _now[s][a])
	c.save(PATH)

static func load_saved() -> void:
	var c := ConfigFile.new()
	if c.load(PATH) != OK:
		return
	for s in DEFAULTS:
		for a in DEFAULTS[s]:
			var got = c.get_value(s, a, null)
			if not got is Array:
				continue
			var good := []
			for b in got:
				if b is Array and b.size() == 2 and b[0] in ["key", "mouse", "joy", "axis"] and b[1] is int and allowed(s, b):
					good.append(b)
			if not good.is_empty():
				_now[s][a] = good.slice(0, SLOTS)
		# An action newer than the saved file must not double up on a key already taken.
		for a in DEFAULTS[s]:
			if c.has_section_key(s, a):
				continue
			for other in _now[s]:
				if other != a and _now[s][a].any(func(b): return _now[s][other].has(b)):
					_now[s][a] = []
					break

# ---------------------------------------------------------------------------
# Naming and drawing
# ---------------------------------------------------------------------------

const JOY_NAMES := {JOY_BUTTON_A: "A", JOY_BUTTON_B: "B", JOY_BUTTON_X: "X", JOY_BUTTON_Y: "Y", JOY_BUTTON_BACK: "Back",
	JOY_BUTTON_LEFT_STICK: "L stick click", JOY_BUTTON_RIGHT_STICK: "R stick click", JOY_BUTTON_LEFT_SHOULDER: "LB",
	JOY_BUTTON_RIGHT_SHOULDER: "RB", JOY_BUTTON_DPAD_UP: "D-pad up", JOY_BUTTON_DPAD_DOWN: "D-pad down",
	JOY_BUTTON_DPAD_LEFT: "D-pad left", JOY_BUTTON_DPAD_RIGHT: "D-pad right"}
const KEY_NAMES := {KEY_UP: "Up", KEY_DOWN: "Down", KEY_LEFT: "Left", KEY_RIGHT: "Right", KEY_PERIOD: ".", KEY_COMMA: ",", KEY_SLASH: "/",
	KEY_SEMICOLON: ";", KEY_APOSTROPHE: "'", KEY_MINUS: "-", KEY_EQUAL: "=", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_BACKSLASH: "\\", KEY_QUOTELEFT: "`"}

static func text(b: Array) -> String:
	match b[0]:
		"key": return KEY_NAMES.get(b[1], OS.get_keycode_string(b[1]))
		"mouse": return {1: "Left mouse button", 2: "Right mouse button", 3: "Middle mouse button"}.get(b[1], "Mouse button %d" % b[1])
		"joy": return JOY_NAMES.get(b[1], "Button %d" % b[1])
		"axis": return "RT" if b[1] == JOY_AXIS_TRIGGER_RIGHT else "LT"
	return str(b)

## What to show for an action on this player's screen: a bind to draw.
static func prompt(action: String) -> Variant:
	var s := "pad" if on_pad and _now.pad.has(action) else "p1"
	var b := of(s, action)
	return b[0] if not b.is_empty() else "not set"

## The four movement keys as one cap: "WASD", "Arrows", or "I/J/K/L".
static func move_name(section: String) -> String:
	if on_pad and section == "p1":
		return "L stick"
	var names := []
	for a in ["up", "left", "down", "right"]:
		names.append(text(of(section, a)[0]))
	if names == ["Up", "Left", "Down", "Right"]:
		return "Arrows"
	return "".join(names) if names.all(func(n): return n.length() == 1) else "/".join(names)

const CAP_H := 25.0

static func is_picture(b: Variant) -> bool:
	return b is Array and b[0] == "mouse" and b[1] <= 3

static func width(b: Variant) -> float:
	if is_picture(b):
		return 21.0
	var s: String = text(b) if b is Array else b
	return maxf(Ui.body_font().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x + 14.0, 26.0)

## Draw a key cap, or a mouse with the button to press lit up. `b` is a bind or
## plain words.
static func draw(on: CanvasItem, at: Vector2, b: Variant, a := 1.0) -> void:
	var paper := Color(0.93, 0.87, 0.75, 0.92 * a)
	var ink := Color(0.35, 0.22, 0.12, a)
	if not is_picture(b):
		var w := width(b)
		on.draw_style_box(Ui.flat(paper, ink, 2, 5, 0), Rect2(at, Vector2(w, CAP_H)))
		on.draw_string(Ui.body_font(), at + Vector2(0, 18), text(b) if b is Array else b, HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color(0.12, 0.07, 0.05, a))
		return
	var r := Rect2(at + Vector2(0, -3), Vector2(21, 31))
	var body := Ui.flat(paper, ink, 2, 10, 0)
	body.corner_detail = 10
	body.anti_aliasing = true
	on.draw_style_box(body, r)
	var lit := Color(0.86, 0.16, 0.12, a)
	var c := r.get_center().x
	var split := r.position.y + 13.0
	if b[1] == 3:
		on.draw_style_box(Ui.flat(lit, ink, 1, 3, 0), Rect2(Vector2(c - 3.5, r.position.y + 3), Vector2(7, 10)))
	else:
		var half := Ui.flat(lit, Color(0, 0, 0, 0), 0, 0, 0)
		var left: bool = b[1] == 1
		half.corner_radius_top_left = 8 if left else 0
		half.corner_radius_top_right = 0 if left else 8
		on.draw_style_box(half, Rect2(Vector2(r.position.x + 2 if left else c, r.position.y + 2), Vector2(8.5, 11)))
	on.draw_line(Vector2(r.position.x + 1, split), Vector2(r.end.x - 1, split), ink, 1.5)
	if b[1] != 3:
		on.draw_line(Vector2(c, r.position.y + 1), Vector2(c, split), ink, 1.5)
