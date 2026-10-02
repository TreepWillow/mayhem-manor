class_name Ui
extends RefCounted

## Menu widget factories, built in code for the same reason scripts/vis.gd is:
## no .tres themes and no imported art to keep in sync while the design moves.
##
## The palette is the game's own -- the manor's bruised purples, with the Clock
## aura's blue as the accent.

const BG := Color(0.055, 0.048, 0.075)
const PANEL := Color(0.105, 0.095, 0.135)
const PANEL_EDGE := Color(0.26, 0.23, 0.34)
const ACCENT := Color(0.62, 0.70, 1.00)
const TEXT := Color(0.93, 0.91, 0.96)
const DIM := Color(1, 1, 1, 0.42)
const WARN := Color(1.0, 0.82, 0.45)

static func flat(bg: Color, edge := Color(0, 0, 0, 0), edge_px := 0,
		radius := 6, margin := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	if edge_px > 0:
		sb.set_border_width_all(edge_px)
		sb.border_color = edge
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(margin)
	return sb

static func background() -> ColorRect:
	var r := ColorRect.new()
	r.color = BG
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r

## A dimmed veil over the running game, for the pause menu.
static func veil(alpha := 0.72) -> ColorRect:
	var r := ColorRect.new()
	r.color = Color(BG.r, BG.g, BG.b, alpha)
	r.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return r

static func panel() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", flat(PANEL, PANEL_EDGE, 1, 8, 22))
	return p

static func label(text: String, size := 15, col := TEXT) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l

static func title(text: String) -> Label:
	var l := label(text, 46, TEXT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

static func note(text: String) -> Label:
	var l := label(text, 12, DIM)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

static func button(text: String) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(0, 42)
	b.add_theme_font_size_override("font_size", 17)
	b.add_theme_color_override("font_color", TEXT)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.add_theme_color_override("font_focus_color", Color.WHITE)
	b.add_theme_color_override("font_pressed_color", ACCENT)
	b.add_theme_stylebox_override("normal", flat(Color(0.15, 0.14, 0.19), PANEL_EDGE, 1))
	b.add_theme_stylebox_override("hover", flat(Color(0.22, 0.21, 0.30), ACCENT, 1))
	b.add_theme_stylebox_override("pressed", flat(Color(0.12, 0.12, 0.18), ACCENT, 2))
	# Focus is how a gamepad or the arrow keys show where they are, so it has to
	# be as loud as hover, not a hairline.
	b.add_theme_stylebox_override("focus", flat(Color(0.22, 0.21, 0.30, 0.0), ACCENT, 2))
	return b

static func slider(k: Dictionary) -> HSlider:
	var s := HSlider.new()
	s.min_value = k.min
	s.max_value = k.max
	s.step = k.step
	s.value = k.getter.call()
	s.custom_minimum_size = Vector2(0, 22)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return s

static func toggle(k: Dictionary) -> CheckButton:
	var c := CheckButton.new()
	c.button_pressed = bool(k.getter.call())
	c.add_theme_color_override("font_color", TEXT)
	return c

static func spacer(h: float) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(0, h)
	return c

static func rule() -> HSeparator:
	var h := HSeparator.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PANEL_EDGE
	sb.content_margin_top = 1
	h.add_theme_stylebox_override("separator", sb)
	return h
