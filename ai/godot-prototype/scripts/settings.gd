class_name Settings
extends RefCounted

## The knobs the Settings menu can move, and their persistence.
##
## This is a loop prototype, so "settings" means the numbers a playtest argues
## about rather than graphics options. ai/notes/Prototype Scope Proposal.md says
## the build exists to find out how the Sanity economy feels; being able to move
## the drain rate between rounds instead of between edit-and-restart cycles is
## most of how that question gets answered.
##
## One table, and each row carries its own getter and setter, so adding a knob
## is one entry here and nothing else anywhere. They are named `getter`/`setter`
## rather than `get`/`set` because `k.get` resolves to Dictionary.get(), the
## built-in method, and would silently hand back the wrong thing.

const PATH := "user://settings.cfg"
const SfxScript := preload("res://scripts/sfx.gd")

static var FANCY_LIGHT := true

static func _volumes() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree != null and tree.root.has_node("Sfx"):
		tree.root.get_node("Sfx").apply_volumes()

## The self-test sets this before standing up a World, so saved playtest tweaks
## can never change what the design rules assert.
static var ignore_saved := false

static var _loaded := false
static var _defaults := {}

## Call from a scene entry point. Idempotent.
static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_capture_defaults()
	if not ignore_saved:
		load_saved()
		Binds.load_saved()

## Snapshot the values compiled into tuning.gd, before anything overwrites them.
## Defaults are read from that file rather than restated here, so "Reset" cannot
## drift away from what the design notes say.
static func _capture_defaults() -> void:
	if not _defaults.is_empty():
		return
	for k in knobs():
		_defaults[k.key] = k.getter.call()

static func loaded() -> bool:
	return _loaded

static func default_of(key: String) -> Variant:
	return _defaults.get(key)

static func is_default(k: Dictionary) -> bool:
	var d = _defaults.get(k.key)
	if d == null:
		return true
	if k.type == "bool":
		return bool(d) == bool(k.getter.call())
	return is_equal_approx(float(d), float(k.getter.call()))

static func reset() -> void:
	for k in knobs():
		if locked(k):
			continue
		if _defaults.has(k.key):
			k.setter.call(_defaults[k.key])

static func load_saved() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(PATH) != OK:
		return
	if cfg.get_value("settings", "first_person", false) and not cfg.has_section_key("settings", "view"):
		CameraRig.set_view(1)            # saved before there were three
	for k in knobs():
		if not cfg.has_section_key("settings", k.key):
			continue
		var v = cfg.get_value("settings", k.key)
		if k.type == "bool":
			k.setter.call(bool(v))
		else:
			k.setter.call(clampf(float(v), k.min, k.max))

static func save() -> void:
	if ignore_saved or not _loaded:      # never write over what was not read
		return
	var cfg := ConfigFile.new()
	for k in knobs():
		cfg.set_value("settings", k.key, _own.get(k.key, k.getter.call()))
	cfg.save(PATH)

# --- whose rules ---
#
# Rows marked "rule" decide the match, so online they are the host's. A guest
# plays by the host's numbers, sees them, and cannot move them. The guest's own
# are kept safe meanwhile and put back when they leave.

static var _own := {}

static func locked(k: Dictionary) -> bool:
	return k.get("rule", false) and not _own.is_empty()

static func rules() -> Dictionary:
	var out := {}
	for k in knobs():
		if k.get("rule", false):
			out[k.key] = k.getter.call()
	return out

static func borrow(from_host: Dictionary) -> void:
	if _own.is_empty():
		_own = rules()
	for k in knobs():
		if k.get("rule", false) and from_host.has(k.key):
			var v = from_host[k.key]
			k.setter.call(bool(v) if k.type == "bool" else clampf(float(v), k.min, k.max))

static func give_back() -> void:
	for k in knobs():
		if _own.has(k.key):
			k.setter.call(_own[k.key])
	_own = {}

## Formatted current value, for the row's readout.
static func text_of(k: Dictionary) -> String:
	if k.type == "bool":
		return "on" if k.getter.call() else "off"
	if k.has("names"):
		return k.names[int(k.getter.call())]
	var decimals := 0
	if k.step < 1.0:
		decimals = 1
	if k.step < 0.1:
		decimals = 2
	return ("%.*f%s" % [decimals, k.getter.call(), k.get("unit", "")])

# ---------------------------------------------------------------------------
# The knobs
# ---------------------------------------------------------------------------

## `note` is the sentence shown under the row. It says what moving the knob
## does to the match, and carries the GDD / GUESS marking from tuning.gd, since
## knowing whether a number was specified or invented is the whole point of
## arguing with it.
static func knobs() -> Array:
	return [
		{
			"key": "move_speed", "rule": true, "label": "Movement speed", "type": "float",
			"min": 0.4, "max": 1.5, "step": 0.05, "unit": "x",
			"note": "How fast the body, the ghosts and walking furniture move. Attacks do not change, so slower also means harder to escape. Online, only the host can change this.",
			"getter": func(): return Tuning.MOVE_SPEED,
			"setter": func(v): Tuning.MOVE_SPEED = v,
		},
		{
			"key": "game_speed", "rule": true, "label": "Game speed", "type": "float",
			"min": 0.5, "max": 1.5, "step": 0.05, "unit": "x",
			"note": "The whole match at once: movement, attacks, cooldowns and Sanity. Online, only the host can change this.",
			"getter": func(): return Tuning.GAME_SPEED,
			"setter": func(v): Tuning.GAME_SPEED = v,
		},
		{
			"key": "view", "label": "View", "type": "float", "names": CameraRig.VIEWS,
			"min": 0.0, "max": 2.0, "step": 1.0,
			"note": "From behind yourself, through your own eyes, or looking down on the house with the roof off (the mouse wheel zooms). There is a key for it too, V unless you changed it. It only changes your screen; a shared screen stays overhead.",
			"getter": func(): return CameraRig.view_now(),
			"setter": func(v): CameraRig.set_view(int(v)),
		},
		{
			"key": "music", "label": "Music", "type": "float",
			"min": 0.0, "max": 1.0, "step": 0.05, "note": "",
			"getter": func(): return SfxScript.music_volume,
			"setter": func(v): SfxScript.music_volume = v; _volumes(),
		},
		{
			"key": "sfx", "label": "Sound effects", "type": "float",
			"min": 0.0, "max": 1.0, "step": 0.05,
			"note": "Wind-ups are audible before they are dangerous, so this one matters.",
			"getter": func(): return SfxScript.sfx_volume,
			"setter": func(v): SfxScript.sfx_volume = v; _volumes(),
		},
		{
			"key": "look", "label": "Look sensitivity", "type": "float",
			"min": 0.2, "max": 3.0, "step": 0.1, "unit": "x", "note": "Mouse and right stick.",
			"getter": func(): return CameraRig.SENSITIVITY,
			"setter": func(v): CameraRig.SENSITIVITY = v,
		},
		{
			"key": "cam_distance", "label": "Camera distance", "type": "float",
			"min": 2.6, "max": 6.5, "step": 0.1, "unit": " m",
			"note": "How far behind you the third-person camera sits.",
			"getter": func(): return CameraRig.DISTANCE,
			"setter": func(v): CameraRig.DISTANCE = v,
		},
		{
			"key": "fancy", "label": "Lamp shadows", "type": "bool",
			"min": 0.0, "max": 1.0, "step": 1.0,
			"note": "Every lamp and fire casts real shadows. Turn it off first if the game runs slowly.",
			"getter": func(): return FANCY_LIGHT,
			"setter": func(v): FANCY_LIGHT = v,
		},
		{
			"key": "body_drain", "rule": true, "label": "Body sanity drain", "type": "float",
			"min": 0.5, "max": 6.0, "step": 0.1, "unit": "/sec",
			"note": "GUESS. Sets how long one possession lasts, more than anything else here.",
			"getter": func(): return Tuning.BODY_PASSIVE_DRAIN,
			"setter": func(v): Tuning.BODY_PASSIVE_DRAIN = v,
		},
		{
			"key": "ghost_regen", "rule": true, "label": "Ghost regen", "type": "float",
			"min": 0.0, "max": 5.0, "step": 0.25, "unit": "/sec",
			"note": "GDD says 1/sec. Raising it shortens the gap between a ghost's attempts.",
			"getter": func(): return Tuning.GHOST_REGEN,
			"setter": func(v): Tuning.GHOST_REGEN = v,
		},
		{
			"key": "dodge_cd_missed", "rule": true, "label": "Missed-dodge cooldown", "type": "float",
			"min": 0.5, "max": 6.0, "step": 0.5, "unit": "s",
			"note": "GDD says 5. ai/notes/Balance Concerns.md argues for about 2 -- this is the knob that argument needs.",
			"getter": func(): return Tuning.DODGE_CD_MISSED,
			"setter": func(v): Tuning.DODGE_CD_MISSED = v,
		},
		{
			"key": "clock_slow", "rule": true, "label": "Clock aura slow factor", "type": "float",
			"min": 0.2, "max": 1.0, "step": 0.05, "unit": "x",
			"note": "GUESS. How brutal the time aura feels. 1.0 turns the Clock off without removing it.",
			"getter": func(): return Tuning.CLOCK_SLOW_FACTOR,
			"setter": func(v): Tuning.CLOCK_SLOW_FACTOR = v,
		},
		{
			"key": "intermission", "rule": true, "label": "Look round before the match", "type": "float",
			"min": 0.0, "max": 120.0, "step": 5.0, "unit": "s",
			"note": "Time to learn the house and pick a spot before anything can hurt or score. Enter starts sooner, once everybody has pressed it. 0 goes straight in.",
			"getter": func(): return Tuning.INTERMISSION,
			"setter": func(v): Tuning.INTERMISSION = v,
		},
		{
			"key": "respawn", "rule": true, "label": "Used-up furniture returns after", "type": "float",
			"min": 0.0, "max": 120.0, "step": 5.0, "unit": "s",
			"note": "Candles, dishes, windows, toppled shelves, and anything the body has broken. 0 means gone for the rest of the match.",
			"getter": func(): return Tuning.RESPAWN,
			"setter": func(v): Tuning.RESPAWN = v,
		},
		{
			"key": "win_seconds", "rule": true, "label": "Body time to win", "type": "float",
			"min": 20.0, "max": 180.0, "step": 10.0, "unit": "s",
			"note": "The stand-in for memory fragments and the escape. Shorter matches, more exchanges seen per session.",
			"getter": func(): return Tuning.WIN_BODY_SECONDS,
			"setter": func(v): Tuning.WIN_BODY_SECONDS = v,
		},
		{
			"key": "fragment_time", "rule": true, "label": "Time to recover a memory", "type": "float",
			"min": 0.0, "max": 5.0, "step": 0.5, "unit": "s",
			"note": "Memory Fragments only. How long the body must stay beside each one, which is the ghosts' chance.",
			"getter": func(): return Tuning.FRAGMENT_TIME,
			"setter": func(v): Tuning.FRAGMENT_TIME = v,
		},
		{
			"key": "catchup", "rule": true, "label": "Catch-up regen", "type": "bool",
			"min": 0.0, "max": 1.0, "step": 1.0,
			"note": "GDD, deferred. +1/sec per exchange sat out. Fixes a lockout you cannot observe below ~4 players.",
			"getter": func(): return Tuning.CATCHUP_ENABLED,
			"setter": func(v): Tuning.CATCHUP_ENABLED = v,
		},
		{
			"key": "cam_tilt", "label": "Shared-screen camera tilt", "type": "float",
			"min": 0.0, "max": 45.0, "step": 1.0, "unit": " deg",
			"note": "0 is straight down. A few degrees shows object sides; aim and movement stay correct at any tilt.",
			"getter": func(): return Tuning.CAM_TILT_DEG,
			"setter": func(v): Tuning.CAM_TILT_DEG = v,
		},
		{
			"key": "cam_height", "label": "Shared-screen camera height", "type": "float",
			"min": 20.0, "max": 44.0, "step": 0.5, "unit": " m",
			"note": "How much of the manor is in frame. Below about 26 the end rooms start leaving the screen; higher flattens the walls out of the way.",
			"getter": func(): return Tuning.CAM_HEIGHT,
			"setter": func(v): Tuning.CAM_HEIGHT = v,
		},
		{
			"key": "fullscreen", "label": "Fullscreen", "type": "bool",
			"min": 0.0, "max": 1.0, "step": 1.0,
			"note": "",
			"getter": func(): return DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN,
			"setter": func(v): DisplayServer.window_set_mode(
				DisplayServer.WINDOW_MODE_FULLSCREEN if v else DisplayServer.WINDOW_MODE_WINDOWED),
		},
	]
