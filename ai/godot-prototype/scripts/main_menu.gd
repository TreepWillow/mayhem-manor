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
	Match.end_tutorial()
	Match.load_saved()
	if DisplayServer.get_name() == "headless":
		add_child(Ui.background())
	else:
		_build_backdrop()
	Sfx.music("menu")

	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(400, 0)
	col.add_theme_constant_override("separation", 8)
	centre.add_child(col)

	col.add_child(Ui.title("Mayhem Manor"))
	var sub := Ui.label("One body.  Too many ghosts.", 17, Ui.ACCENT)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(sub)
	col.add_child(Ui.spacer(26))

	_buttons = VBoxContainer.new()
	_buttons.add_theme_constant_override("separation", 9)
	col.add_child(_buttons)

	var play := Ui.button("Play against bots")
	play.pressed.connect(_open_solo)
	_buttons.add_child(play)

	var shared := Ui.button("Share this screen")
	shared.pressed.connect(_on_shared)
	_buttons.add_child(shared)

	var online := Ui.button("Play online")
	online.pressed.connect(_open_online)
	_buttons.add_child(online)

	var learn := Ui.button("Tutorial")
	learn.pressed.connect(func():
		Match.start_tutorial()
		get_tree().change_scene_to_file(GAME_SCENE))
	_buttons.add_child(learn)

	var settings := Ui.button("Settings")
	settings.pressed.connect(_open_settings)
	_buttons.add_child(settings)

	var quit := Ui.button("Quit")
	quit.pressed.connect(func(): get_tree().quit())
	_buttons.add_child(quit)

	col.add_child(Ui.spacer(22))
	var hint := Ui.note(
		"Sharing a screen: two on the keyboard, and up to two more on gamepads. "
		+ "Everyone sees the ghosts that way, so bots or online play it properly.")
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(hint)

	_notice = Ui.label("", 13, Ui.WARN)
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.visible = not Net.last_notice.is_empty()
	_notice.text = Net.last_notice
	Net.last_notice = ""
	col.add_child(_notice)

	play.grab_focus()
	if Match.open_bots:                    # straight from the tutorial
		Match.open_bots = false
		_open_solo.call_deferred()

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

	col.add_child(Ui.heading("Play online"))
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

	# --- with Steam friends ---
	col.add_child(Ui.label("With Steam friends", 15, Ui.ACCENT))
	_steam_box = VBoxContainer.new()
	_steam_box.add_theme_constant_override("separation", 9)
	col.add_child(_steam_box)
	_steam_name = name_edit
	_steam_err = err
	SteamLink.failed.connect(_on_steam_failed)
	_online.tree_exiting.connect(func(): SteamLink.failed.disconnect(_on_steam_failed))
	_build_steam_box()
	col.add_child(Ui.rule())

	# --- by address ---
	col.add_child(Ui.label("Without Steam, by address", 15, Ui.ACCENT))
	var host_btn := Ui.button("Host a lobby")
	host_btn.pressed.connect(func():
		var e := Net.host_lobby(name_edit.text.strip_edges())
		if e.is_empty():
			get_tree().change_scene_to_file(LOBBY_SCENE)
		else:
			err.text = e)
	col.add_child(host_btn)
	var addr := LineEdit.new()
	addr.text = "127.0.0.1"
	addr.placeholder_text = "Host address"
	var join_row := _field("Join address", addr)
	col.add_child(join_row)
	var join_btn := Ui.button("Join")
	join_btn.pressed.connect(func():
		var e := Net.join_lobby(addr.text, name_edit.text.strip_edges())
		if e.is_empty():
			get_tree().change_scene_to_file(LOBBY_SCENE)
		else:
			err.text = e)
	join_row.add_child(join_btn)

	col.add_child(err)
	col.add_child(Ui.rule())

	var back := Ui.button("Back")
	back.pressed.connect(func():
		_online.queue_free()
		_on_settings_closed())
	col.add_child(back)
	(_steam_box.find_children("*", "Button", true, false)[0] as Button).grab_focus()

var _steam_box: VBoxContainer
var _steam_name: LineEdit
var _steam_list: VBoxContainer
var _steam_err: Label
var _steam_key := "?"

func _on_steam_failed(reason: String) -> void:
	_steam_err.text = reason
	_build_steam_box()

## What can be done with Steam right now: host, join a friend, or be told why not.
func _build_steam_box() -> void:
	for c in _steam_box.get_children():
		_steam_box.remove_child(c)
		c.queue_free()
	var trouble := SteamLink.start()
	if not trouble.is_empty():
		_steam_box.add_child(Ui.note(trouble))
		var again := Ui.button("Try again")
		again.pressed.connect(_build_steam_box)
		_steam_box.add_child(again)
		return
	if _steam_name.text.strip_edges() in ["", "Player"]:
		_steam_name.text = SteamLink.my_name()
	var host := Ui.button("Host for Steam friends")
	host.pressed.connect(func():
		host.text = "Opening a lobby..."
		host.disabled = true
		SteamLink.host(_steam_name.text))
	_steam_box.add_child(host)
	_steam_list = VBoxContainer.new()
	_steam_box.add_child(_steam_list)
	_steam_key = "?"
	var t := Timer.new()
	t.wait_time = 2.0
	t.autostart = true
	t.timeout.connect(_refresh_steam_list)
	_steam_box.add_child(t)
	_refresh_steam_list()

func _refresh_steam_list() -> void:
	var friends := SteamLink.hosting_friends()
	if str(friends) == _steam_key:
		return
	_steam_key = str(friends)
	for c in _steam_list.get_children():
		c.queue_free()
	for f in friends:
		var b := Ui.button("Join %s" % f.name if f.note.is_empty() else "%s  (%s)" % [f.name, f.note])
		b.disabled = not f.note.is_empty()
		b.pressed.connect(func():
			b.text = "Joining %s..." % f.name
			b.disabled = true
			SteamLink.join(f.lobby, _steam_name.text))
		_steam_list.add_child(b)
	if friends.is_empty():
		_steam_list.add_child(Ui.note("When a friend is hosting, they show up here. You can also accept an invite in Steam."))

func _field(label: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Ui.label(label, 14)
	l.custom_minimum_size = Vector2(130, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	return h

func _on_shared() -> void:
	Match.style = "local"
	if Maps.storeys(Maps.get_map(Match.map)).size() > 1:      # one camera cannot look down on four floors
		Match.map = "manor"
	get_tree().change_scene_to_file(GAME_SCENE)

## A match nobody is playing, drifting by behind the title.
func _build_backdrop() -> void:
	Match.style = "watch"
	var saved := [Match.bots, Match.mode]
	Match.bots = 4
	Match.mode = "koth"
	var w := World.new()
	w.attract = true
	add_child(w)
	Match.bots = saved[0]
	Match.mode = saved[1]
	add_child(Ui.veil(0.18))

## Everything about a match against bots, on one card.
func _open_solo() -> void:
	if _online != null and is_instance_valid(_online):
		return
	_online = Control.new()
	_online.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_online)
	_online.add_child(Ui.veil(0.7))
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_online.add_child(centre)
	var panel := Ui.panel()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(560, 0)
	col.add_theme_constant_override("separation", 11)
	panel.add_child(col)
	col.add_child(Ui.heading("Play against bots"))
	col.add_child(Ui.note("Bots follow the rules you do: as the body they cannot see ghosts, and they have the same cooldowns."))
	col.add_child(Ui.rule())

	var bots := OptionButton.new()
	for n in range(1, Match.MAX_BOTS + 1):
		bots.add_item("%d" % n, n)
	bots.select(Match.bots - 1)
	bots.item_selected.connect(func(i: int): Match.bots = i + 1)
	col.add_child(_field("Opponents", bots))

	var skill := OptionButton.new()
	for d in Match.DIFFICULTY:
		skill.add_item(d)
	skill.select(Match.difficulty)
	skill.item_selected.connect(func(i: int): Match.difficulty = i)
	col.add_child(_field("Temper", skill))

	var frag := OptionButton.new()
	# One memory to a room, so how many there can be depends on the house.
	var fill := func():
		frag.clear()
		for n in range(1, Maps.room_count(Match.map) + 1):
			frag.add_item("%d" % n, n)
		Match.fragments = mini(Match.fragments, Maps.room_count(Match.map))
		frag.select(Match.fragments - 1)
	fill.call()
	frag.item_selected.connect(func(i: int): Match.fragments = i + 1)

	var where := OptionButton.new()
	var about := Ui.note("")
	for id in Maps.ORDER:
		where.add_item(Maps.get_map(id).name)
	where.select(Maps.ORDER.find(Match.map))
	about.text = Maps.get_map(Match.map).blurb
	where.item_selected.connect(func(i: int):
		Match.map = Maps.ORDER[i]
		about.text = Maps.get_map(Match.map).blurb
		fill.call())
	col.add_child(_field("House", where))
	col.add_child(about)
	var frag_row := _field("Memories each", frag)
	frag_row.visible = Match.mode == "fragments"

	var mode := OptionButton.new()
	mode.add_item("King of the Hill: hold the body longest")
	mode.add_item("Memory Fragments: collect your set and escape")
	mode.select(1 if Match.mode == "fragments" else 0)
	mode.item_selected.connect(func(i: int):
		Match.mode = "fragments" if i == 1 else "koth"
		frag_row.visible = i == 1)
	col.add_child(_field("Game", mode))
	col.add_child(frag_row)
	col.add_child(Ui.rule())

	for q in [["As the body", Roles.body_roles(), "body_role"], ["As a ghost", Roles.ghost_roles(), "ghost_role"]]:
		var pick := OptionButton.new()
		var catalog: Array = q[1]
		var body: bool = q[2] == "body_role"
		var blurb := Ui.note("")
		for i in catalog.size():
			pick.add_item(catalog[i].name)
			if catalog[i].id == (Match.body_role if body else Match.ghost_role):
				pick.select(i)
				blurb.text = catalog[i].blurb
		pick.item_selected.connect(func(i: int):
			blurb.text = catalog[i].blurb
			if body: Match.body_role = catalog[i].id
			else: Match.ghost_role = catalog[i].id)
		col.add_child(_field(q[0], pick))
		col.add_child(blurb)
	col.add_child(Ui.rule())

	var go := Ui.button("Enter the manor")
	go.pressed.connect(func():
		Match.save()
		Match.style = "solo"
		get_tree().change_scene_to_file(GAME_SCENE))
	col.add_child(go)
	var back := Ui.button("Back")
	back.pressed.connect(func():
		Match.save()
		_online.queue_free()
		_on_settings_closed())
	col.add_child(back)
	go.grab_focus()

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
