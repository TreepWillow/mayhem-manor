class_name HudLayer
extends CanvasLayer

## The HUD exists mainly to make the damage race visible.
##
## ai/notes/Controls and HUD.md: succession is decided by per-ghost Sanity
## damage, and if players cannot see the standings they cannot play the race --
## they just spam. So the standings readout is prototype-critical, not polish.
##
## It also stands in for what the overhead camera used to give away for free:
## where you are (the plan, bottom right) and where the body is (the marker at
## the screen edge, ghosts only).

const PAPER := Color(0.95, 0.90, 0.80)
const GILT := Color(0.86, 0.66, 0.34)
const INK := Color(0.055, 0.035, 0.06, 0.80)
const HELP_TIME := 14.0

var world: World
var _panel: Control
var _vignette: ColorRect
var _help := HELP_TIME
var _bar := 1.0              # the body's Sanity as drawn, chasing the real one
var _ghost_bar := 1.0        # and a slower one behind it, so a hit leaves a scar
var _h_held := false

func _ready() -> void:
	layer = 10
	_vignette = ColorRect.new()
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.material = Manor.shader_mat("vignette")
	add_child(_vignette)
	_panel = Control.new()
	_panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.draw.connect(_draw_hud)
	add_child(_panel)

func _process(delta: float) -> void:
	for i in range(world.log_lines.size() - 1, -1, -1):
		world.log_lines[i].t -= delta
		if world.log_lines[i].t <= 0.0:
			world.log_lines.remove_at(i)
	if world.prep <= 0.0 and world.tutorial == null:      # not while there is time to read them
		_help -= delta
	_begun -= delta
	if _was_prep and world.prep <= 0.0:
		_begun = 1.4
	_was_prep = world.prep > 0.0
	var h := Binds.down("p1", "help")
	if h and not _h_held:
		_help = 0.0 if _help > 0.0 else 600.0
	_h_held = h
	var bp := world.current_body_player
	if bp != null:
		var f := clampf(bp.sanity / Tuning.SANITY_MAX, 0.0, 1.0)
		_bar = lerpf(_bar, f, 1.0 - exp(-18.0 * delta))
		_ghost_bar = maxf(_bar, move_toward(_ghost_bar, _bar, delta * 0.22))
		var me := world.viewer()
		var danger := clampf(1.0 - bp.sanity / 40.0, 0.0, 1.0) if me == bp else 0.0
		(_vignette.material as ShaderMaterial).set_shader_parameter("danger", danger)
		(_vignette.material as ShaderMaterial).set_shader_parameter("spectral",
			1.0 if me != null and me != bp else 0.0)
	_panel.queue_redraw()

# ---------------------------------------------------------------------------
# Drawing helpers
# ---------------------------------------------------------------------------

func _text(at: Vector2, s: String, size: int, col: Color, font := Ui.body_font(),
		align := HORIZONTAL_ALIGNMENT_LEFT, width := -1.0) -> void:
	_panel.draw_string(font, at + Vector2(1.5, 1.5), s, align, width, size, Color(0, 0, 0, col.a * 0.8))
	_panel.draw_string(font, at, s, align, width, size, col)

func _width(s: String, size: int, font := Ui.body_font()) -> float:
	return font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x

func _card(r: Rect2, edge := Color(0.86, 0.66, 0.34, 0.35)) -> void:
	_panel.draw_style_box(Ui.flat(INK, edge, 1, 5, 0), r)

func _meter(r: Rect2, f: float, col: Color, scar := 0.0) -> void:
	_panel.draw_style_box(Ui.flat(Color(0.02, 0.01, 0.03, 0.9), Color(0, 0, 0, 0), 0, 3, 0), r)
	if scar > f:
		_panel.draw_style_box(Ui.flat(Color(1.0, 0.85, 0.7, 0.8), Color(0, 0, 0, 0), 0, 3, 0),
			Rect2(r.position, Vector2(r.size.x * scar, r.size.y)))
	if f > 0.005:
		_panel.draw_style_box(Ui.flat(col, Color(0, 0, 0, 0), 0, 3, 0),
			Rect2(r.position, Vector2(maxf(r.size.x * f, 4.0), r.size.y)))
		_panel.draw_rect(Rect2(r.position + Vector2(2, 1.5), Vector2(maxf(r.size.x * f - 4.0, 0.0), r.size.y * 0.3)),
			Color(1, 1, 1, 0.20))

const TILE := Vector2(226, 66)

## What you can do, always in the same places: Space, first ability, second
## ability. Each is {key, name, about, live, got}: `got` is how far a cooldown has
## run, and a key of "" means it works by itself.
func _tiles(items: Array) -> void:
	var gap := 9.0
	var x := (_panel.size.x - items.size() * (TILE.x + gap) + gap) / 2.0
	var y := _panel.size.y - TILE.y - 14.0
	for t in items:
		_tile(Rect2(Vector2(x, y), TILE), t)
		x += TILE.x + gap

## How much of a tile the words get, next to this key.
static func words_room(key: Variant) -> float:
	return TILE.x - 30.0 - maxf(Binds.width(key), 26.0)

func _tile(r: Rect2, t: Dictionary) -> void:
	var live: bool = t.live
	var held: bool = live and t.has("action") and Binds.down("p1", t.action)
	_panel.draw_style_box(Ui.flat(Color(0.26, 0.15, 0.12, 0.95) if held else Color(INK.r, INK.g, INK.b, 0.88 if live else 0.62),
		Color(GILT.r, GILT.g, GILT.b, 0.9 if live else 0.18), 2 if live else 1, 7, 0), r)
	var a := 1.0 if live else 0.45
	var left := 12.0
	if not (t.key is String and t.key.is_empty()):
		var w := Binds.width(t.key)
		Binds.draw(_panel, r.position + Vector2(11, (r.size.y - Binds.CAP_H) / 2.0), t.key, a)
		left = 11.0 + maxf(w, 26.0) + 11.0
	var room := r.size.x - left - 8.0
	var size := 17
	while _width(t.name, size, Ui.head_font()) > room and size > 12:
		size -= 1
	_text(r.position + Vector2(left, 23), t.name, size, Color(PAPER.r, PAPER.g, PAPER.b, 1.0 if live else 0.55), Ui.head_font())
	_panel.draw_multiline_string(Ui.body_font(), r.position + Vector2(left, 40), t.about, HORIZONTAL_ALIGNMENT_LEFT, room, 12, 2,
		Color(1, 1, 1, 0.72 if live else 0.6))
	var got: float = t.get("got", 1.0)
	if got < 1.0:
		_panel.draw_rect(Rect2(r.position + Vector2(5, r.size.y - 6), Vector2((r.size.x - 10) * got, 3)), GILT)

func _do(action: String, name_: String, about: String, live := true, got := 1.0) -> Dictionary:
	return {"action": action, "key": Binds.prompt(action), "name": name_, "about": about, "live": live, "got": got}

## Getting about, in the corner and out of the way: the same for everybody, and
## once known not needed.
func _draw_controls(rows: Array, bottom: float) -> void:
	if _help <= 0.0:
		rows = [[Binds.prompt("help"), "Controls"]]
	else:
		rows = rows + [[Binds.prompt("view"), "View: %s" % CameraRig.VIEWS[CameraRig.view_now()].to_lower()], [Binds.prompt("help"), "Hide these"]]
	var y := bottom - rows.size() * 30.0
	var wide := 0.0
	for r in rows:
		wide = maxf(wide, Binds.width(r[0]))
	for r in rows:
		var a := 0.9 if _help > 0.0 else 0.45
		Binds.draw(_panel, Vector2(18 + (wide - Binds.width(r[0])) / 2.0, y), r[0], a)
		_text(Vector2(18 + wide + 9, y + 18), r[1], 13, Color(PAPER.r, PAPER.g, PAPER.b, a))
		y += 30.0

# ---------------------------------------------------------------------------

func _draw_hud() -> void:
	var me := world.viewer()
	if world.prep > 0.0:
		_draw_prep(me)
	else:
		_draw_body_bar(me)
		if world.tutorial == null or world.tutorial.scores():
			_draw_race(me)
			_draw_progress(me)
	_draw_log()
	if _begun > 0.0 and world.winner == null:
		_text(Vector2(0, _panel.size.y / 2 - 70), "Begin!", 78, Color(PAPER.r, PAPER.g, PAPER.b, minf(_begun * 1.6, 1.0)), Ui.title_font(), HORIZONTAL_ALIGNMENT_CENTER, _panel.size.x)
	if me != null:
		_draw_markers(me)
		_draw_plan(me)
		_draw_verbs(me)
	else:
		_draw_shared_strip()
	if world.winner != null:
		_draw_win(me)
		_offer_again()

var _begun := 0.0            # since the look round ended, counting down
var _was_prep := false

## Before the match: how long there is to look round, and what to do with it.
func _draw_prep(me: Player) -> void:
	var w := 470.0
	var x := (_panel.size.x - w) / 2.0
	_card(Rect2(x, 10, w, 104), Color(GILT.r, GILT.g, GILT.b, 0.7))
	_text(Vector2(x + 18, 40), "Look around", 22, GILT, Ui.head_font())
	var clock := "%d:%02d" % [int(ceilf(world.prep)) / 60, int(ceilf(world.prep)) % 60]
	_text(Vector2(x + w - 18 - _width(clock, 26, Ui.head_font()), 42), clock, 26, PAPER, Ui.head_font())
	var say := "Nobody can be hurt yet. Learn the rooms and find a good spot."
	if me != null:
		say = "You have the body first. Learn the rooms and the ways out." if me.state == Player.State.BODY \
			else "You are a ghost. Find furniture the body will have to pass."
	_text(Vector2(x + 18, 64), say, 14, PAPER)
	var key: Variant = Binds.prompt("ready")
	if world.prep > World.COUNTDOWN:
		Binds.draw(_panel, Vector2(x + 18, 77), key)
		var start := "Start now" if not Net.is_online else "Ready to start:  %d of %d" % world.prep_ready
		_text(Vector2(x + 28 + Binds.width(key), 95), start, 14, PAPER)
	else:
		_text(Vector2(x + 18, 95), "Get ready...", 14, PAPER)
		_text(Vector2(0, _panel.size.y / 2 - 60), "%d" % ceili(world.prep), 96, PAPER, Ui.title_font(), HORIZONTAL_ALIGNMENT_CENTER, _panel.size.x)

## The single most important number on screen.
func _draw_body_bar(me: Player) -> void:
	var bp := world.current_body_player
	if bp == null:
		return
	var w := 440.0
	var x := (_panel.size.x - w) / 2.0
	_card(Rect2(x - 14, 10, w + 28, 62), Color(bp.color.r, bp.color.g, bp.color.b, 0.55))
	var title := "%s the body" % world.vb(bp, "holds", "hold")
	_text(Vector2(x, 34), "%s %s" % [bp.label(), title], 17, bp.color.lerp(Color.WHITE, 0.25), Ui.head_font())
	var n := "%d" % ceili(bp.sanity)
	_text(Vector2(x + w - _width(n, 22, Ui.head_font()), 35), n, 22, PAPER, Ui.head_font())
	var col := Color(0.90, 0.24, 0.22).lerp(Color(0.52, 0.80, 0.46), smoothstep(0.1, 0.75, _bar))
	_meter(Rect2(x, 44, w, 16), _bar, col, _ghost_bar)
	if me != null and me != bp and world.tutorial == null:
		_text(Vector2(x, 90), "Sanity left before they are thrown out", 12, Color(1, 1, 1, 0.5))

func _draw_race(me: Player) -> void:
	var ghosts: Array = world.players.filter(func(p): return p.state != Player.State.BODY)
	ghosts.sort_custom(func(a, b): return a.damage_dealt > b.damage_dealt)
	var x := _panel.size.x - 252.0
	var rows := mini(ghosts.size(), 4)
	_card(Rect2(x - 12, 10, 252, 38.0 + rows * 27.0))
	_text(Vector2(x, 32), "Next in line", 16, GILT, Ui.head_font())
	_text(Vector2(x + 120, 31), "by damage dealt", 11, Color(1, 1, 1, 0.45))
	var top := maxf(ghosts[0].damage_dealt if rows > 0 else 0.0, 30.0)
	var y := 42.0
	for i in rows:
		var p: Player = ghosts[i]
		var lead: bool = i == 0 and p.damage_dealt > 0.0
		if p == me:
			_panel.draw_rect(Rect2(x - 8, y - 1, 244, 25), Color(1, 1, 1, 0.07))
		_meter(Rect2(x, y + 16, 228, 5), p.damage_dealt / top, p.color)
		_text(Vector2(x, y + 13), p.label(), 14, p.color.lerp(Color.WHITE, 0.3) if lead or p == me else Color(1, 1, 1, 0.65))
		var t := "%d" % roundi(p.damage_dealt)
		_text(Vector2(x + 228 - _width(t, 14), y + 13), t, 14, PAPER if lead else Color(1, 1, 1, 0.65))
		y += 27.0

## How close each player is to winning outright.
func _draw_progress(me: Player) -> void:
	var frag := world.mode() == "fragments"
	var order := world.players.filter(func(p): return not p.gone() and world.may_hold_body(p))
	var score := func(p: Player) -> float:
		return float(p.fragments_held) / maxf(world.fragment_target, 1.0) if frag \
			else p.body_time / Tuning.WIN_BODY_SECONDS
	order.sort_custom(func(a, b): return score.call(a) > score.call(b))
	var rows := mini(order.size(), 8)
	_card(Rect2(14, 10, 250, 38.0 + rows * 21.0))
	_text(Vector2(26, 32), "Recover your memories" if frag else "Hold the body for %ds" % int(Tuning.WIN_BODY_SECONDS), 16, GILT, Ui.head_font())
	var y := 44.0
	for i in rows:
		var p: Player = order[i]
		if p == me:
			_panel.draw_rect(Rect2(18, y - 1, 242, 19), Color(1, 1, 1, 0.07))
		_text(Vector2(26, y + 13), p.label(), 13, p.color.lerp(Color.WHITE, 0.35))
		if frag:
			var gap := minf(130.0 / maxf(world.fragment_target, 1), 15.0)
			for k in world.fragment_target:
				var c := Vector2(122 + k * gap, y + 8)
				var d := PackedVector2Array([c + Vector2(0, -6), c + Vector2(4.5, 0), c + Vector2(0, 6), c + Vector2(-4.5, 0)])
				_panel.draw_colored_polygon(d, GILT if k < p.fragments_held else Color(1, 1, 1, 0.13))
		else:
			_meter(Rect2(118, y + 5, 100, 8), clampf(score.call(p), 0.0, 1.0), p.color)
			_text(Vector2(224, y + 13), "%d" % int(p.body_time), 13, Color(1, 1, 1, 0.75))
		y += 21.0

func _draw_log() -> void:
	var y := 74.0 + mini(world.players.size(), 8) * 21.0 if world.prep <= 0.0 else 30.0
	for e in world.log_lines:
		if e.quiet:
			continue
		var a := clampf(e.t / 1.5, 0.0, 1.0)
		_text(Vector2(18, y), e.text, 13, Color(PAPER.r, PAPER.g, PAPER.b, 0.9 * a))
		y += 18.0

# ---------------------------------------------------------------------------
# One player's screen
# ---------------------------------------------------------------------------

func _draw_verbs(me: Player) -> void:
	var c := _panel.size / 2.0
	if world.camera.overhead() and not Binds.on_pad:
		c = _panel.get_local_mouse_position()
	var low := _panel.size.y - 14.0
	var move := [[Binds.move_name("p1"), "Move"]]
	match me.state:
		Player.State.BODY:
			var hb := world.host_body
			var cd := hb.dodge_cooldown()
			var full := maxf(Tuning.DODGE_CD_MISSED * me.body_mod("dodge_cd"), 0.1)
			_tiles([_do("confirm", "Dodge", "Roll through a hit. Miss, and you wait" if cd <= 0.0 else "Ready in %.1f" % cd, cd <= 0.0, 1.0 - clampf(cd / full, 0.0, 1.0))])
			if hb.invulnerable() and world.camera.first_person():      # the bubble is round you, so you cannot see it
				_panel.draw_arc(c, 24.0, 0, TAU, 48, Color(0.65, 0.88, 1.0, 0.8), 3.0, true)
			if cd > 0.0:
				_panel.draw_arc(c, 17.0, -PI / 2, -PI / 2 + TAU * (1.0 - cd / maxf(Tuning.DODGE_CD_MISSED, cd)), 40, Color(1, 0.7, 0.6, 0.7), 3.0, true)
			if world.recalling > 0.05:
				_panel.draw_arc(c, 34.0, -PI / 2, -PI / 2 + TAU * clampf(world.recalling / maxf(Tuning.FRAGMENT_TIME, 0.1), 0.0, 1.0), 48, GILT, 5.0, true)
				_text(c + Vector2(-150, 62), "Remembering...", 15, GILT, Ui.head_font(), HORIZONTAL_ALIGNMENT_CENTER, 300)
			_help_line("You are the body. Ghosts are invisible to you: watch for dust, glowing eyes and rattling furniture.")
		Player.State.POSSESSING:
			_reticle(c, me.color)
			low -= 50.0
			var o := me.possessed_view()
			if o != null:
				var v := o.verbs()
				var about := o.about()
				var soon := "When the match begins"
				var tiles := [_do("confirm", "Leave", "Drift out again" if o.can_release() else "Not in the middle of an attack", o.can_release())]
				if o is ObjMirror:
					tiles.append({"key": "", "name": v[0], "about": about[0], "live": true})
				elif v[0] != "--":
					var first := o.is_ready() and world.prep <= 0.0
					tiles.append(_do("primary", v[0], soon if world.prep > 0.0 else (about[0] if first or o.status in ["", "READY"] else o.status.left(1).to_upper() + o.status.substr(1)), first))
				if v[1] != "--":
					var why := o.second_waits() if world.prep <= 0.0 else soon
					tiles.append(_do("secondary", v[1], about[1] if why.is_empty() else why, why.is_empty()))
				_tiles(tiles)
				if not (o is ObjWalker and (o as ObjWalker).walking()):
					move = []
			_help_line("Whoever hurts the body most takes it over when its Sanity runs out.")
		_:
			_panel.draw_circle(c, 2.0, Color(1, 1, 1, 0.5))
			low -= 50.0
			move.append([Binds.prompt("run"), "Rush, leaving dust" if me.ghost_role_id != "shade" or me.haunting_too_close() else "Rush"])
			var near := world.offered
			var tiles := [_do("confirm", "Possess",
				"Get close to some furniture" if near == null else ("The mirror. Or drift into the glass to travel" if near is ObjMirror else "Climb into the %s" % near.display_name.to_lower()), near != null)]
			for slot in 2:
				if me.power.has(slot):
					tiles.append(_do(["primary", "secondary"][slot], me.power.names()[slot], me.power.hint(slot), me.power.ready(slot), me.power.recovered(slot)))
			if me.power.manifest > 0.0:
				tiles = [{"key": "", "name": "Get close!", "about": "You go off in %.1f" % me.power.manifest, "live": true, "got": me.power.manifest / Tuning.MANIFEST_TIME}]
			if me.power.stung:
				_text(c + Vector2(-200, 130), "Blocked! Your next hit is stronger", 15, Color(1.0, 0.6, 0.45), Ui.body_font(), HORIZONTAL_ALIGNMENT_CENTER, 400)
			elif me.haunting_too_close() and world.prep <= 0.0:
				_text(c + Vector2(-200, 130), "Too close to the body: losing Sanity", 15, Color(1.0, 0.6, 0.45), Ui.body_font(), HORIZONTAL_ALIGNMENT_CENTER, 400)
			_tiles(tiles)
			if world.floors.size() > 1:
				_draw_lift_keys(me)
			_help_line("You are a ghost. Pass through walls, find the glowing body, and climb into furniture on its path.")
	_draw_controls(move, low)
	if me.state != Player.State.BODY:
		var r := Rect2(18, _panel.size.y - 56, 220, 42)
		_card(r)
		_text(r.position + Vector2(10, 17), "Your Sanity", 13, me.color.lerp(Color.WHITE, 0.3))
		var n := "%d" % int(me.sanity)
		_text(r.position + Vector2(208 - _width(n, 14), 17), n, 14, PAPER)
		_meter(Rect2(r.position + Vector2(10, 24), Vector2(200, 9)), me.sanity / Tuning.SANITY_MAX, me.color)

## Beside the picture of the floors on the corner map, where they mean something.
func _draw_lift_keys(me: Player) -> void:
	var on := World.storey_of(me.global_position.y)
	var right := _panel.size.x - Tuning.ROOM_W_DU * 0.150 - 24.0
	var y := _panel.size.y - Tuning.ROOM_H_DU * 0.150 - 42.0
	for q in [["sink", "Down", on > 0], ["rise", "Up", on + 1 < world.floors.size()]]:      # from the bottom
		var key: Variant = Binds.prompt(q[0])
		var a := 0.95 if q[2] else 0.3
		Binds.draw(_panel, Vector2(right - 8 - Binds.width(key), y), key, a)
		_text(Vector2(right - 16 - Binds.width(key) - _width(q[1], 13), y + 18), q[1], 13, Color(PAPER.r, PAPER.g, PAPER.b, a))
		y -= 29.0

func _help_line(s: String) -> void:
	if _help <= 0.0 or world.tutorial != null or world.prep > 0.0:
		return
	_text(Vector2(0, _panel.size.y - TILE.y - 28), s, 14, Color(PAPER.r, PAPER.g, PAPER.b, 0.85 * clampf(_help, 0.0, 1.0)),
		Ui.body_font(), HORIZONTAL_ALIGNMENT_CENTER, _panel.size.x)

func _reticle(c: Vector2, col: Color) -> void:
	_panel.draw_arc(c, 13.0, 0, TAU, 40, Color(0, 0, 0, 0.5), 4.0, true)
	_panel.draw_arc(c, 13.0, 0, TAU, 40, col.lerp(Color.WHITE, 0.3), 2.0, true)
	_panel.draw_circle(c, 2.5, Color.WHITE)

## Things worth walking towards, pinned to the screen edge when out of view.
func _draw_markers(me: Player) -> void:
	if me.state != Player.State.BODY and world.current_body_player != null:
		var hb := world.host_body
		_pin(hb.smooth_position() + Vector3(0, 2.3, 0), world.current_body_player.color,
			"%dm%s" % [int(World.plan_dist(me.global_position, hb.global_position)), _way_up(hb.global_position, me)], false)
	if world.tutorial != null and world.tutorial.target() != null:
		_pin(world.tutorial.target(), GILT, "Here", false)
	if world.mode() == "fragments":
		for f in world.fragments_for_local():
			_pin((f as Vector3) + Vector3(0, 1.5, 0), GILT, _way_up(f, me).trim_prefix(", "), me.state != Player.State.BODY)
		if world.fragments_for_local().is_empty() and me.state == Player.State.BODY:
			_pin(world.front_door + Vector3(0, 2.0, 0), Color(1.0, 0.9, 0.6), "Front door" + _way_up(world.front_door, me), false)

## Which floor something is on, if it is not this one.
func _way_up(at: Vector3, me: Player) -> String:
	var by := World.storey_of(at.y) - World.storey_of(me.global_position.y)
	return "" if by == 0 else (", upstairs" if by > 0 else ", downstairs")

func _pin(at: Vector3, col: Color, text: String, faint: bool) -> void:
	var cam := world.camera
	var size := _panel.size
	var p := cam.unproject_position(at) * (size / Vector2(cam.get_viewport().get_visible_rect().size))
	var behind := cam.is_position_behind(at)
	if behind:
		p = size - p
	var inner := Rect2(Vector2(46, 100), size - Vector2(92, 210))
	var a := 0.4 if faint else 0.95
	if not behind and inner.has_point(p):
		var d := PackedVector2Array([p + Vector2(-7, -9), p + Vector2(7, -9), p])
		_panel.draw_colored_polygon(d, Color(col.r, col.g, col.b, a))
	else:
		var mid := size / 2.0
		var dir := (p - mid).normalized()
		if dir == Vector2.ZERO:
			dir = Vector2.DOWN
		var k := minf(inner.size.x / 2.0 / maxf(absf(dir.x), 0.001), inner.size.y / 2.0 / maxf(absf(dir.y), 0.001))
		p = inner.get_center() + dir * k
		var n := dir.orthogonal()
		_panel.draw_colored_polygon(PackedVector2Array([p + dir * 15, p + n * 10 - dir * 6, p - n * 10 - dir * 6]),
			Color(col.r, col.g, col.b, a))
	if not text.is_empty():
		_text(p + Vector2(-60, -16), text, 13, Color(1, 1, 1, a), Ui.body_font(), HORIZONTAL_ALIGNMENT_CENTER, 120)

## The floor plan. It shows a ghost what a ghost can see, and a body only itself.
func _draw_plan(me: Player) -> void:
	var k := 0.150
	var size := Vector2(Tuning.ROOM_W_DU, Tuning.ROOM_H_DU) * k
	var o := _panel.size - size - Vector2(18, 18)
	_card(Rect2(o - Vector2(5, 24), size + Vector2(10, 29)))
	var to := func(p: Vector3) -> Vector2: return o + Vector2(p.x, p.z) / Tuning.S * k
	var here := world.host_body.global_position if me.state == Player.State.BODY else me.global_position
	var room := world.room_at(here)
	_text(o + Vector2(3, -7), room if not room.is_empty() else "Between the walls", 13, GILT, Ui.head_font())
	var here_on := clampi(World.storey_of(here.y), 0, world.floors.size() - 1)
	var floor_ := world.floors[here_on]
	var ghost := me.state != Player.State.BODY
	if world.floors.size() > 1:
		var name_ := floor_.label()
		_text(o + Vector2(size.x - _width(name_, 12) - 3, -7), name_, 12, PAPER)
		_draw_storeys(o + Vector2(-19, 0), size.y, here_on, ghost)
	# Things on other floors are drawn faint, with an arrow the way to them.
	var dot := func(p: Vector3, r: float, col: Color) -> void:
		var by := World.storey_of(p.y) - here_on
		var q: Vector2 = to.call(p)
		if by == 0:
			_panel.draw_circle(q, r, col)
			return
		var v := Vector2(0, -r - 1.5) * signf(by)
		_panel.draw_colored_polygon(PackedVector2Array([q + v, q - v * 0.6 + Vector2(r, 0), q - v * 0.6 - Vector2(r, 0)]), Color(col.r, col.g, col.b, col.a * 0.6))
	for r in floor_.rooms:
		var rect: Rect2 = r.rect
		_panel.draw_rect(Rect2(o + rect.position * k, rect.size * k),
			Color(0.80, 0.70, 0.52, 0.34 if r.name == room else 0.15))
	for d in floor_.doorways:
		var rect: Rect2 = d.rect
		_panel.draw_rect(Rect2(o + rect.position * k, rect.size * k), Color(0.80, 0.70, 0.52, 0.22))
	for st in world.stairs:
		if st.from == here_on or st.from + 1 == here_on:
			_draw_flight(st, o, k, st.from == here_on)
	# The mirrors never move, so both sides may know the network. Only being
	# there tells you whether one can be trusted.
	for obj in world.objects:
		if is_instance_valid(obj) and obj is ObjMirror and World.storey_of(obj.global_position.y) == here_on:
			_panel.draw_circle(to.call(obj.global_position), 3.2, (obj as ObjMirror).tone())
	if world.mode() == "fragments":
		for f in world.fragments_for_local():
			if World.storey_of(f.y) != here_on:
				dot.call(f, 3.0, GILT)
				continue
			var c: Vector2 = to.call(f)
			_panel.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -5), c + Vector2(4, 0), c + Vector2(0, 5), c + Vector2(-4, 0)]), GILT)
		if World.storey_of(world.front_door.y) == here_on:
			_panel.draw_rect(Rect2((to.call(world.front_door) as Vector2) - Vector2(5, 0), Vector2(10, 4)), Color(1, 0.9, 0.6))
	if ghost:
		for obj in world.objects:
			if is_instance_valid(obj) and not obj is ObjDoor and not obj is ObjMirror and World.storey_of(obj.global_position.y) == here_on:
				_panel.draw_circle(to.call(obj.global_position), 1.8, Color(1, 1, 1, 0.35))
		for p in world.players:
			if p != me and p.state != Player.State.BODY:
				dot.call(p.global_position, 3.0, Color(p.color.r, p.color.g, p.color.b, 0.75))
		var pulse := 5.5 + sin(Time.get_ticks_msec() / 160.0) * 1.2
		dot.call(world.host_body.global_position, pulse, world.current_body_player.color)
		_panel.draw_arc(to.call(world.host_body.global_position), pulse + 2.0, 0, TAU, 20, Color.WHITE, 1.5, true)
	else:
		for p in world.players:            # a Wraith that has shown itself
			if p.state == Player.State.GHOST and p.power.manifest > 0.0:
				dot.call(p.global_position, 4.5, Color(1.0, 0.3, 0.2))
	var at: Vector2 = to.call(here)
	var f3 := Basis(Vector3.UP, me.input.look_yaw) * Vector3.FORWARD
	var f := Vector2(f3.x, f3.z)
	_panel.draw_colored_polygon(PackedVector2Array([at + f * 9, at - f * 5 + f.orthogonal() * 5, at - f * 5 - f.orthogonal() * 5]), Color.WHITE)

# ---------------------------------------------------------------------------

## The house from the side: the floor you are on, and where the body is.
func _draw_storeys(at: Vector2, high: float, here: int, ghost: bool) -> void:
	var n := world.floors.size()
	var step := minf(high / n, 24.0)
	_card(Rect2(at + Vector2(-9, high - step * n - 4), Vector2(20, step * n + 8)))
	for i in n:
		var r := Rect2(at + Vector2(-5, high - step * (i + 1) + 2), Vector2(12, step - 4))
		_panel.draw_rect(r, Color(0.80, 0.70, 0.52, 0.75 if i == here else 0.22))
		if ghost and world.current_body_player != null and World.storey_of(world.host_body.global_position.y) == i:
			_panel.draw_circle(r.get_center(), 4.0, world.current_body_player.color)
			_panel.draw_arc(r.get_center(), 5.0, 0, TAU, 16, Color.WHITE, 1.2, true)

## Treads across it, and an arrow the way it goes from this floor.
func _draw_flight(st: Stairs, o: Vector2, k: float, rising: bool) -> void:
	var r := Rect2(o + st.rect.position * k, st.rect.size * k)
	_panel.draw_rect(r, Color(0.05, 0.03, 0.03, 0.7))
	var across := st.up.orthogonal() * st.width() * k * 0.5
	var mid := r.get_center()
	for i in 6:
		var p := mid + st.up * st.length * k * (i / 5.0 - 0.5)
		_panel.draw_line(p - across, p + across, Color(0.95, 0.85, 0.65, 0.55), 1.0)
	var tip := st.up * (1.0 if rising else -1.0)
	_panel.draw_colored_polygon(PackedVector2Array([mid + tip * 7, mid - tip * 4 + tip.orthogonal() * 5, mid - tip * 4 - tip.orthogonal() * 5]), Color(1.0, 0.92, 0.7) if rising else Color(0.75, 0.85, 1.0))

## Two or more people on one screen: everybody's numbers, and both sets of keys.
func _draw_shared_strip() -> void:
	var n := world.players.size()
	var w := 236.0
	var x := (_panel.size.x - n * w) / 2.0
	var y := _panel.size.y - 78.0
	for p in world.players:
		_card(Rect2(x + 4, y, w - 8, 40), Color(p.color.r, p.color.g, p.color.b, 0.5))
		var what := "ghost"
		if p.state == Player.State.BODY: what = "THE BODY"
		elif p.state == Player.State.POSSESSING and p.possessed != null: what = "in the %s" % p.possessed.display_name.to_lower()
		_text(Vector2(x + 14, y + 17), "%s  %s" % [p.label(), what], 13, p.color.lerp(Color.WHITE, 0.35))
		_meter(Rect2(x + 14, y + 25, w - 28, 7), p.sanity / Tuning.SANITY_MAX, p.color)
		x += w
	var row := _panel.size.y - 24
	for sec in [["p1", "P1", " + mouse"], ["p2", "P2", ""]]:
		var say := func(a: String) -> String: return Binds.text(Binds.of(sec[0], a)[0])
		_text(Vector2(0, row), "%s  %s%s,  %s possess/dodge,  %s and %s abilities,  %s run" % [sec[1], Binds.move_name(sec[0]), sec[2],
			say.call("confirm"), say.call("primary"), say.call("secondary"), say.call("run")], 12,
			Color(1, 1, 1, 0.55), Ui.body_font(), HORIZONTAL_ALIGNMENT_CENTER, _panel.size.x)
		row += 16

func _draw_win(me: Player) -> void:
	var s := _panel.size
	_panel.draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.0, 0.03, 0.62))
	var w := world.winner
	_text(Vector2(0, s.y / 2 - 20), "%s" % ("You win" if w == me else "%s wins" % w.label()), 74,
		w.color.lerp(Color.WHITE, 0.25), Ui.title_font(), HORIZONTAL_ALIGNMENT_CENTER, s.x)
	_text(Vector2(0, s.y / 2 + 22), "escaped through the front door" if world.mode() == "fragments"
		else "held the body for %d seconds" % int(Tuning.WIN_BODY_SECONDS), 20, PAPER, Ui.head_font(),
		HORIZONTAL_ALIGNMENT_CENTER, s.x)

var _again: HBoxContainer

## Buttons under the result. They start asleep, because the match can end in the
## middle of somebody hammering the key that would press them.
func _offer_again() -> void:
	if _again != null:
		return
	_again = HBoxContainer.new()
	_again.alignment = BoxContainer.ALIGNMENT_CENTER
	_again.add_theme_constant_override("separation", 12)
	_again.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_again.anchor_top = 0.5
	_again.anchor_bottom = 0.5
	_again.offset_top = 52
	_again.offset_bottom = 98
	add_child(_again)
	if Net.is_online and not Net.is_host:
		_again.add_child(Ui.label("Waiting for the host to start another match...", 17))
	elif Net.is_online:
		_add_again("Play again", Net.start_match)
		_add_again("Back to the lobby", Net.return_to_lobby)
	else:
		_add_again("Play again", func(): get_tree().reload_current_scene())
	_add_again("Quit to menu", func(): world.quit_to_menu())
	await get_tree().create_timer(1.0, true, false, true).timeout
	if not is_inside_tree():
		return
	var first := true
	for b in _again.get_children():
		if b is Button:
			b.disabled = false
			if first:
				b.grab_focus()
			first = false

func _add_again(text: String, what: Callable) -> void:
	var b := Ui.button(text)
	b.custom_minimum_size = Vector2(210, 44)
	b.disabled = true
	b.pressed.connect(what)
	_again.add_child(b)

func _input(event: InputEvent) -> void:
	Binds.note_device(event)
