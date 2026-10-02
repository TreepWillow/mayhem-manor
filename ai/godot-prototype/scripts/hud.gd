class_name HudLayer
extends CanvasLayer

## The HUD exists mainly to make the damage race visible.
##
## ai/notes/Controls and HUD.md: succession is decided by per-ghost Sanity
## damage, and if players cannot see the standings they cannot play the race --
## they just spam. So the standings readout is prototype-critical, not polish.

var world: World
var _panel: Control

func _ready() -> void:
	layer = 10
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
	_panel.queue_redraw()

func _draw_hud() -> void:
	var font := ThemeDB.fallback_font
	var c := _panel
	var vw := c.size.x

	# Backings, so HUD text stays readable where it overlaps the room. Kept
	# faint and no taller than their contents: the manor fills the frame edge to
	# edge, so whatever these cover is floor someone is playing on.
	c.draw_rect(Rect2(0, 0, vw, 80), Color(0.06, 0.05, 0.08, 0.34))
	var strip_h := 44.0 + world.players.size() * 22.0
	c.draw_rect(Rect2(0, c.size.y - strip_h, vw, strip_h), Color(0.06, 0.05, 0.08, 0.38))

	# --- Body sanity: the single most important number on screen -------------
	var bp := world.current_body_player
	if bp != null:
		var bw := 420.0
		var bx := (vw - bw) / 2.0
		c.draw_string(font, Vector2(bx, 26), "BODY -- %s" % bp.label(),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, bp.color)
		c.draw_rect(Rect2(bx, 34, bw, 20), Color(0.1, 0.1, 0.13))
		var frac: float = clampf(bp.sanity / Tuning.SANITY_MAX, 0.0, 1.0)
		var col := Color(0.4, 0.85, 0.5).lerp(Color(0.95, 0.3, 0.3), 1.0 - frac)
		c.draw_rect(Rect2(bx, 34, bw * frac, 20), col)
		c.draw_rect(Rect2(bx, 34, bw, 20), Color(1, 1, 1, 0.25), false, 1.0)
		c.draw_string(font, Vector2(bx + bw + 10, 50), "%d" % int(ceilf(bp.sanity)),
			HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 1, 1, 0.9))

		# Dodge readiness -- the body's only defensive verb.
		var hb := world.host_body
		if hb != null:
			var dtxt := "DODGE ready"
			var dcol := Color(0.6, 1.0, 0.7)
			if hb.invulnerable():
				dtxt = "DODGE -- i-frames"
				dcol = Color(1, 1, 1)
			elif hb.dodge_cooldown() > 0.0:
				dtxt = "DODGE %.1fs" % hb.dodge_cooldown()
				dcol = Color(1, 0.6, 0.55)
			c.draw_string(font, Vector2(bx, 74), dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, dcol)

	# --- Damage race standings ----------------------------------------------
	var sorted := world.players.duplicate()
	sorted.sort_custom(func(a, b): return a.damage_dealt > b.damage_dealt)
	var x := vw - 260.0
	var y := 26.0
	c.draw_string(font, Vector2(x, y), "DAMAGE RACE", HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
		Color(1, 1, 1, 0.8))
	y += 20.0
	var shown := 0
	for p in sorted:
		if p.state == Player.State.BODY:
			continue
		if shown >= 3:
			break
		var tag := "-> NEXT BODY" if shown == 0 else ""
		var alpha := 1.0 if shown == 0 else 0.6
		c.draw_string(font, Vector2(x, y), "%s  %.0f  %s" % [p.label(), p.damage_dealt, tag],
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(p.color.r, p.color.g, p.color.b, alpha))
		y += 18.0
		shown += 1
	if shown == 0:
		c.draw_string(font, Vector2(x, y), "(no ghosts)", HORIZONTAL_ALIGNMENT_LEFT, -1, 12,
			Color(1, 1, 1, 0.4))

	# --- Per-player strip ----------------------------------------------------
	var py := c.size.y - 44.0 - world.players.size() * 22.0
	for p in world.players:
		var state_txt := "ghost"
		match p.state:
			Player.State.BODY: state_txt = "BODY"
			Player.State.POSSESSING:
				state_txt = "in %s" % (p.possessed.display_name if p.possessed else "?")
		var regen := "" if p.state == Player.State.BODY else "  +%.0f/s" % p.regen_rate()
		var progress := "body %4.1fs / %ds" % [p.body_time, int(Tuning.WIN_BODY_SECONDS)]
		if world.mode() == "fragments":
			progress = "memories %d / %d" % [p.fragments_held, world.fragment_target]
		var line := "%s  %-10s  sanity %3d%s   %s" % [
			p.label(), state_txt, int(ceilf(p.sanity)), regen, progress]
		c.draw_rect(Rect2(18, py - 11, 10, 10), p.color)
		c.draw_string(font, Vector2(34, py), line, HORIZONTAL_ALIGNMENT_LEFT, -1, 13,
			Color(1, 1, 1, 0.85))
		# Body-time progress toward the win.
		var pw := 150.0
		var pf: float = clampf(p.body_time / Tuning.WIN_BODY_SECONDS, 0.0, 1.0)
		if world.mode() == "fragments":
			pf = clampf(float(p.fragments_held) / maxf(world.fragment_target, 1.0), 0.0, 1.0)
		c.draw_rect(Rect2(420, py - 10, pw, 9), Color(0.12, 0.12, 0.15))
		c.draw_rect(Rect2(420, py - 10, pw * pf, 9), p.color)
		py += 22.0

	# --- Controls reminder ---------------------------------------------------
	c.draw_string(font, Vector2(18, c.size.y - 26.0),
		"P1  WASD + mouse | Space possess/dodge | LMB/RMB abilities | Shift run",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.4))
	c.draw_string(font, Vector2(18, c.size.y - 10.0),
		"P2  Arrows | M possess/dodge | . and , abilities | / run        [Esc pauses]",
		HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(1, 1, 1, 0.4))

	# --- Event log -----------------------------------------------------------
	var ly := 30.0
	for entry in world.log_lines:
		var a: float = clampf(entry.t / 4.0, 0.0, 1.0)
		var base: Color = Color(1, 1, 1, 0.45) if entry.quiet else Color(1, 0.95, 0.7, 0.95)
		c.draw_string(font, Vector2(18, ly), entry.text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			12, Color(base.r, base.g, base.b, base.a * a))
		ly += 16.0

	# --- Win banner ----------------------------------------------------------
	if world.winner != null:
		c.draw_rect(Rect2(0, 0, c.size.x, c.size.y), Color(0, 0, 0, 0.6))
		var msg := "%s WINS" % world.winner.label()
		c.draw_string(font, Vector2(0, c.size.y / 2.0 - 10.0), msg,
			HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 44, world.winner.color)
		c.draw_string(font, Vector2(0, c.size.y / 2.0 + 30.0),
			("escaped through the front door" if world.mode() == "fragments"
			else "held the body for %ds" % int(Tuning.WIN_BODY_SECONDS))
			+ "  --  press R to restart",
			HORIZONTAL_ALIGNMENT_CENTER, c.size.x, 16, Color(1, 1, 1, 0.8))
