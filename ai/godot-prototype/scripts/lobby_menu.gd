extends Control

## The lobby. Everything configured before the match starts, per
## ai/notes/Lobby and Match Settings.md: each player locks a Body Role and a
## Ghost Role for the whole match, the host picks the mode and who starts with
## the body, and difficulty is a dial rather than a constant.

const MENU_SCENE := "res://scenes/menu.tscn"
const GAME_SCENE := "res://scenes/main.tscn"

var _list: VBoxContainer
var _status: Label
var _start: Button
var _ready_btn: Button
var _host_box: VBoxContainer
var _mode_pick: OptionButton
var _first_pick: OptionButton
var _frag_row: HBoxContainer
var _frag_pick: OptionButton
var _map_pick: OptionButton
var _frag_note: Label
var _bots_pick: OptionButton
var _skill_pick: OptionButton
var _skill_row: HBoxContainer
var _body_pick: OptionButton
var _body_row: HBoxContainer
var _guest_box: VBoxContainer
var _guest_note: Label
var _about: Label
var _invites: VBoxContainer
var _invite_box: VBoxContainer
var _invites_key := "?"
var _asked := {}                 # Steam ID -> how many times

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(Ui.background())
	Net.lobby_changed.connect(_refresh)
	Net.left.connect(_on_left)
	Net.match_started.connect(func(): get_tree().change_scene_to_file(GAME_SCENE))
	_build()
	_refresh()

func _build() -> void:
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(centre)

	var panel := Ui.panel()
	centre.add_child(panel)
	var col := VBoxContainer.new()
	col.custom_minimum_size = Vector2(1120, 0)
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)

	col.add_child(Ui.heading("Lobby"))
	_status = Ui.note("")
	col.add_child(_status)
	col.add_child(Ui.rule())

	# People on the left, the match on the right: with eight in the house there is
	# no room to stack them.
	var sides := HBoxContainer.new()
	sides.add_theme_constant_override("separation", 28)
	col.add_child(sides)
	var left := VBoxContainer.new()
	var right := VBoxContainer.new()
	for side in [left, right]:
		side.add_theme_constant_override("separation", 9)
		side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		side.custom_minimum_size = Vector2(0, 380)
		sides.add_child(side)
	left.size_flags_stretch_ratio = 1.25

	# --- who is here -------------------------------------------------------
	left.add_child(Ui.label("Players", 15, Ui.ACCENT))
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 7)
	left.add_child(_list)
	left.add_child(Ui.rule())

	if SteamLink.on_steam():
		_build_invites(left)

	# --- host-only match rules --------------------------------------------
	_host_box = VBoxContainer.new()
	_host_box.add_theme_constant_override("separation", 8)
	right.add_child(_host_box)
	_guest_box = VBoxContainer.new()
	_guest_box.add_child(Ui.label("Match", 15, Ui.ACCENT))
	_guest_note = Ui.label("", 15)
	_guest_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_guest_box.add_child(_guest_note)
	right.add_child(_guest_box)

	_host_box.add_child(Ui.label("Match", 15, Ui.ACCENT))

	_mode_pick = OptionButton.new()
	_mode_pick.add_item("King of the Hill", 0)
	_mode_pick.add_item("Memory Fragments", 1)
	_mode_pick.item_selected.connect(func(i: int):
		Net.set_config("mode", "koth" if i == 0 else "fragments"))
	_host_box.add_child(_row("Game mode", _mode_pick))

	_map_pick = OptionButton.new()
	for id in Maps.ORDER:
		_map_pick.add_item(Maps.get_map(id).name)
	_map_pick.item_selected.connect(func(i: int): Net.set_config("map", Maps.ORDER[i]))
	_host_box.add_child(_row("House", _map_pick))
	_about = Ui.note("")
	_host_box.add_child(_about)

	_bots_pick = OptionButton.new()
	_bots_pick.item_selected.connect(func(i: int): Net.set_config("bots", i))
	_host_box.add_child(_row("NPC ghosts", _bots_pick))
	_skill_pick = OptionButton.new()
	for d in Match.DIFFICULTY:
		_skill_pick.add_item(d)
	_skill_pick.item_selected.connect(func(i: int): Net.set_config("bot_skill", i))
	_skill_row = _row("Their temper", _skill_pick)
	_host_box.add_child(_skill_row)
	_body_pick = OptionButton.new()
	_body_pick.add_item("Yes, if they earn it")
	_body_pick.add_item("No, they stay ghosts")
	_body_pick.item_selected.connect(func(i: int): Net.set_config("bots_body", i == 0))
	_body_row = _row("Can they take the body?", _body_pick)
	_host_box.add_child(_body_row)

	_first_pick = OptionButton.new()
	_first_pick.item_selected.connect(_on_first_body_picked)
	_host_box.add_child(_row("Starts with the body", _first_pick))

	_frag_pick = OptionButton.new()
	# One fragment per room, so the manor's room count is the hard ceiling --
	# the note asks for this to be surfaced rather than silently clamped.
	_frag_pick.item_selected.connect(func(i: int):
		Net.set_config("fragments", _frag_pick.get_item_id(i)))
	_frag_row = _row("Fragments each", _frag_pick)
	_host_box.add_child(_frag_row)
	_frag_note = Ui.note("")
	_host_box.add_child(_frag_note)

	col.add_child(Ui.rule())

	# --- actions -----------------------------------------------------------
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 10)
	col.add_child(actions)

	var leave := Ui.button("Leave")
	leave.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leave.pressed.connect(_leave)
	actions.add_child(leave)

	_ready_btn = Ui.button("Ready")
	_ready_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_ready_btn.pressed.connect(func(): Net.set_my_ready(not _am_ready()))
	actions.add_child(_ready_btn)

	_start = Ui.button("Start match")
	_start.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_start.pressed.connect(func(): Net.start_match())
	actions.add_child(_start)

## Steam friends who are online, each with a button to ask them in.
func _build_invites(into: VBoxContainer) -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	into.add_child(col)
	_invite_box = col
	col.add_child(Ui.label("Invite a Steam friend", 15, Ui.ACCENT))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 92)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	col.add_child(scroll)
	_invites = VBoxContainer.new()
	_invites.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(_invites)
	col.add_child(Ui.rule())
	var t := Timer.new()
	t.wait_time = 3.0
	t.autostart = true
	t.timeout.connect(_refresh_invites)
	add_child(t)
	_refresh_invites()

func _refresh_invites() -> void:
	var friends := SteamLink.online_friends()
	var key := str(friends) + str(_asked)
	if key == _invites_key:          # leave the buttons alone, somebody may be on one
		return
	_invites_key = key
	for c in _invites.get_children():
		c.queue_free()
	for f in friends:
		var b := Ui.button("Asked again" if _asked.get(f.id, 0) > 1 else ("Asked" if _asked.has(f.id) else "Invite"))
		b.pressed.connect(func():
			if SteamLink.invite(f.id):
				_asked[f.id] = _asked.get(f.id, 0) + 1
				_refresh_invites())
		_invites.add_child(_row(f.name + ("  (in the game)" if f.here else ""), b))
	if friends.is_empty():
		_invites.add_child(Ui.note("None of your friends are online on Steam right now."))

func _row(label: String, control: Control) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Ui.label(label, 14)
	l.custom_minimum_size = Vector2(190, 0)
	h.add_child(l)
	control.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(control)
	return h

# ---------------------------------------------------------------------------

func _am_ready() -> bool:
	var me := Net.local_id()
	return Net.players.has(me) and Net.players[me].ready

func _refresh() -> void:
	_status.text = _status_line()

	for c in _list.get_children():
		c.queue_free()
	for id in Net.ordered_ids():
		_list.add_child(_player_row(id))

	_host_box.visible = Net.is_host
	_guest_box.visible = not Net.is_host
	var room := Net.MAX_PLAYERS - Net.count()
	if _bots_pick.item_count != room + 1:
		_bots_pick.clear()
		for n in room + 1:
			_bots_pick.add_item("None" if n == 0 else str(n))
	var bots := Net.bots_seated()
	_bots_pick.select(bots)
	_skill_pick.select(Net.config.get("bot_skill", 1))
	_body_pick.select(0 if Net.config.get("bots_body", true) else 1)
	_skill_row.visible = bots > 0
	_body_row.visible = bots > 0
	_guest_note.text = _match_line(bots)
	if _invite_box != null:          # a full house needs the room; friends can still join
		_invite_box.visible = Net.count() < 5
	_frag_row.visible = Net.config.get("mode", "koth") == "fragments"
	_mode_pick.select(0 if Net.config.get("mode", "koth") == "koth" else 1)
	_rebuild_first_body()
	var map: String = Net.config.get("map", "manor")
	_map_pick.select(maxi(0, Maps.ORDER.find(map)))
	_about.text = "%s  %s" % ["Hold the body the longest." if Net.config.get("mode", "koth") == "koth" else "Collect your memories and escape.", Maps.get_map(map).blurb]
	var most := Maps.room_count(map)
	if _frag_pick.item_count != most:
		_frag_pick.clear()
		for n in range(1, most + 1):
			_frag_pick.add_item("%d" % n, n)
	_frag_note.text = "Fragments are placed one per room, so %d is the most this house can hold." % most
	_frag_note.visible = _frag_row.visible
	var frag: int = Net.config.get("fragments", 3)
	_frag_pick.select(clampi(frag - 1, 0, _frag_pick.item_count - 1))

	_ready_btn.text = "Not ready" if _am_ready() else "Ready"
	_start.visible = Net.is_host
	_start.disabled = not Net.everyone_ready() or Net.count() < 1
	_start.text = "Start match" if Net.everyone_ready() else "Waiting for ready"

## The host's choices in words, for everybody who cannot change them.
func _match_line(bots: int) -> String:
	var c := Net.config
	var out := "%s in %s." % ["King of the Hill" if c.get("mode", "koth") == "koth" else "Memory Fragments, %d each," % c.get("fragments", 3),
		Maps.get_map(c.get("map", "manor")).name]
	if bots > 0:
		out += "\n\n%d NPC ghost%s, %s. They %s." % [bots, "" if bots == 1 else "s", str(Match.DIFFICULTY[c.get("bot_skill", 1)]).to_lower(),
			"can take the body" if c.get("bots_body", true) else "never take the body"]
	return out + "\n\nThe host chooses these."

func _status_line() -> String:
	if not Net.is_online:
		return "Offline."
	if Net.is_host and SteamLink.on_steam():
		return "Open to your Steam friends. They can join from Play online, or from an invite."
	if Net.is_host:
		return "Hosting on port %d. %s" % [Net.PORT, _addresses()]
	if Net.count() == 0:
		return "Connecting to the host..."
	return "Connected to the host. Waiting for them to start."

func _addresses() -> String:
	var out: Array = []
	for a in IP.get_local_addresses():
		if a.contains(":") or a.begins_with("127."):
			continue
		out.append(a)
	if out.is_empty():
		return "No LAN address found."
	return "Others on your network join at: %s." % ", ".join(out)

func _player_row(id: int) -> Control:
	var info: Dictionary = Net.players[id]
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)

	var swatch := ColorRect.new()
	swatch.color = Tuning.PLAYER_COLORS[Net.index_of(id) % Tuning.PLAYER_COLORS.size()]
	swatch.custom_minimum_size = Vector2(12, 12)
	swatch.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(swatch)

	var is_me := id == Net.local_id()
	var tag: String = "%s%s%s" % [info.name, "  (you)" if is_me else "",
		"  [host]" if id == Net.SERVER_ID else ""]
	var name_label := Ui.label(tag, 14, Ui.TEXT if is_me else Ui.DIM)
	name_label.custom_minimum_size = Vector2(170, 0)
	row.add_child(name_label)

	if is_me:
		# Only your own pair is yours to change; everyone else's is visible, by
		# design -- the whole point is that opponents can plan against it.
		row.add_child(_role_pick(Roles.body_roles(), info.body_role, func(rid: String):
			Net.set_my_roles(rid, Net.players[Net.local_id()].ghost_role)))
		row.add_child(_role_pick(Roles.ghost_roles(), info.ghost_role, func(rid: String):
			Net.set_my_roles(Net.players[Net.local_id()].body_role, rid)))
	else:
		var b := Roles.body_role(info.body_role)
		var g := Roles.ghost_role(info.ghost_role)
		var text := Ui.label("%s / %s" % [b.name, g.name], 13, Ui.DIM)
		text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(text)

	var state := Ui.label("ready" if info.ready else "...", 13,
		Color(0.6, 1.0, 0.7) if info.ready else Ui.DIM)
	state.custom_minimum_size = Vector2(54, 0)
	state.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(state)
	return row

func _role_pick(catalog: Array, current: String, on_pick: Callable) -> OptionButton:
	var ob := OptionButton.new()
	ob.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in catalog.size():
		var r: Dictionary = catalog[i]
		# The catalogs have known holes; say so rather than quietly offering them.
		ob.add_item(r.name + ("  (!)" if r.has("warn") else ""), i)
		ob.set_item_tooltip(i, r.blurb + ("\n\n" + r.warn if r.has("warn") else ""))
		if r.id == current:
			ob.select(i)
	ob.item_selected.connect(func(i: int): on_pick.call(catalog[i].id))
	return ob

func _rebuild_first_body() -> void:
	var want: int = Net.config.get("first_body", 0)
	_first_pick.clear()
	_first_pick.add_item("Random", 0)
	for id in Net.ordered_ids():
		_first_pick.add_item(Net.players[id].name, id)
	for i in _first_pick.item_count:
		if _first_pick.get_item_id(i) == want:
			_first_pick.select(i)

func _on_first_body_picked(i: int) -> void:
	Net.set_config("first_body", _first_pick.get_item_id(i))

func _leave() -> void:
	Net.leave()
	get_tree().change_scene_to_file(MENU_SCENE)

func _on_left(reason: String) -> void:
	Net.last_notice = reason
	get_tree().change_scene_to_file(MENU_SCENE)
