class_name UIKit
extends RefCounted
## Friendly mobile-game look for every Project Atlas screen (think Clash of Clans):
## cream rounded panels with thick dark outlines, chunky colourful buttons with a 3D lip,
## a round cartoon display font (Boldonse) with white-on-outline lettering, and Outfit for body text.

const PAPER := Color(0.99, 0.96, 0.88)        # cream panel
const PAPER_DARK := Color(0.93, 0.87, 0.74)   # inner wells, inactive tabs
const GRID := Color(0, 0, 0, 0)
const LINE := Color(0.17, 0.12, 0.09)         # thick dark outline
const LINE_DIM := Color(0.17, 0.12, 0.09, 0.3)
const BG := Color(0.99, 0.96, 0.88)
const BG_LIGHT := Color(1.0, 0.99, 0.95)
const BORDER := Color(0.17, 0.12, 0.09)
const ACCENT := Color(0.13, 0.5, 0.88)        # friendly blue
const TEXT := Color(0.24, 0.17, 0.12)         # dark brown ink
const MUTED := Color(0.5, 0.42, 0.34)
const GOOD := Color(0.24, 0.62, 0.16)
const BAD := Color(0.85, 0.2, 0.15)
const WARN := Color(0.93, 0.55, 0.05)

## Button colours.
const BTN_BLUE := Color(0.33, 0.67, 0.96)
const BTN_GREEN := Color(0.49, 0.8, 0.22)
const BTN_YELLOW := Color(1.0, 0.78, 0.2)
const BTN_RED := Color(0.94, 0.33, 0.26)
const BTN_ORANGE := Color(1.0, 0.6, 0.2)
const BTN_PURPLE := Color(0.66, 0.45, 0.9)
const BTN_GREY := Color(0.78, 0.76, 0.72)
const OUTLINE := Color(0.1, 0.07, 0.05)

static var _theme: Theme
static var _paper: Dictionary = {}
static var _fonts: Dictionary = {}


# ---------------------------------------------------------------- fonts
## Body text: Outfit (bundled, OFL).
static func font_ui() -> Font:
	return _font("ui", "res://assets/fonts/Outfit-Bold.ttf", 0)


## Chunky cartoon display face for titles, buttons and numbers: Boldonse (bundled, OFL).
static func font_title() -> Font:
	return _font("title", "res://assets/fonts/Boldonse-Regular.ttf", 1)


## Numbers use the display face too: big, round and friendly.
static func font_mono() -> Font:
	return _font("mono", "res://assets/fonts/Outfit-Bold.ttf", 0)


static func _font(key: String, path: String, spacing: int) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var base: Font = load(path)
	var fv := FontVariation.new()
	fv.base_font = base
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


# ---------------------------------------------------------------- styleboxes
## A rounded cream panel with a thick dark outline and a soft drop shadow.
static func paper(tint: Color = PAPER, _frame: bool = true) -> StyleBoxFlat:
	var key := tint.to_html()
	if _paper.has(key):
		return _paper[key]
	var sb := StyleBoxFlat.new()
	sb.bg_color = tint
	sb.set_corner_radius_all(16)
	sb.border_color = LINE
	sb.set_border_width_all(3)
	sb.shadow_color = Color(0, 0, 0, 0.3)
	sb.shadow_size = 2
	sb.shadow_offset = Vector2(0, 4)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	sb.anti_aliasing = true
	_paper[key] = sb
	return sb


## Rounded box; with a border colour it gets a thick outline.
static func box(c: Color, radius: int = 10, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(maxi(radius, 8))
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(3)
	return sb


## Chunky game button face: rounded, dark outline, a darker "lip" at the bottom for depth.
static func button_box(c: Color, pressed: bool = false) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.set_corner_radius_all(12)
	sb.border_color = OUTLINE
	sb.set_border_width_all(3)
	sb.border_width_bottom = 3 if pressed else 7
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 9 if pressed else 7
	sb.content_margin_bottom = 5 if pressed else 7
	sb.anti_aliasing = true
	return sb


## Paints a button in one colour (normal / hover / pressed / disabled).
static func color_button(b: Button, c: Color) -> Button:
	b.add_theme_stylebox_override("normal", button_box(c))
	b.add_theme_stylebox_override("hover", button_box(c.lightened(0.15)))
	b.add_theme_stylebox_override("pressed", button_box(c.darkened(0.1), true))
	b.add_theme_stylebox_override("disabled", button_box(Color(0.72, 0.7, 0.66)))
	b.set_meta("base_color", c)
	return b


## Highlights the selected tab / tool / speed button (it turns bright white).
static func set_active(b: Button, on: bool) -> void:
	var base: Color = b.get_meta("base_color", BTN_BLUE)
	var c := Color(0.99, 0.97, 0.9) if on else base
	b.add_theme_stylebox_override("normal", button_box(c))
	b.add_theme_stylebox_override("hover", button_box(c.lightened(0.15)))
	# White icons would vanish on the white "active" state: tint them dark there.
	for k in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_focus_color"]:
		if on:
			b.add_theme_color_override(k, TEXT)
		else:
			b.remove_theme_color_override(k)


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font_ui()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", paper())
	t.set_stylebox("panel", "Panel", paper())
	t.set_stylebox("normal", "Button", button_box(BTN_BLUE))
	t.set_stylebox("hover", "Button", button_box(BTN_BLUE.lightened(0.15)))
	t.set_stylebox("pressed", "Button", button_box(BTN_BLUE.darkened(0.1), true))
	t.set_stylebox("disabled", "Button", button_box(Color(0.72, 0.7, 0.66)))
	var focus := StyleBoxEmpty.new()
	t.set_stylebox("focus", "Button", focus)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		t.set_color(k, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(1, 1, 1, 0.7))
	t.set_color("font_outline_color", "Button", OUTLINE)
	t.set_constant("outline_size", "Button", 6)
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_outline_color", "Label", OUTLINE)
	# Check boxes sit on cream paper: no blue button box behind them, dark text, no outline.
	var empty := StyleBoxEmpty.new()
	empty.content_margin_left = 2
	empty.content_margin_right = 2
	empty.content_margin_top = 2
	empty.content_margin_bottom = 2
	for st in ["normal", "hover", "pressed", "focus", "hover_pressed", "disabled"]:
		t.set_stylebox(st, "CheckBox", empty)
	for k in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(k, "CheckBox", TEXT)
	t.set_constant("outline_size", "CheckBox", 0)
	t.set_font_size("font_size", "CheckBox", 15)
	t.set_stylebox("panel", "TooltipPanel", box(PAPER, 10, LINE))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 15)
	t.set_stylebox("slider", "HSlider", box(PAPER_DARK, 8, LINE))
	t.set_stylebox("grabber_area", "HSlider", box(BTN_GREEN, 8))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(BTN_GREEN.lightened(0.2), 8))
	t.set_icon("grabber", "HSlider", _knob(BTN_YELLOW))
	t.set_icon("grabber_highlight", "HSlider", _knob(BTN_YELLOW.lightened(0.2)))
	var pb_bg := box(Color(0.17, 0.12, 0.09, 0.85), 8)
	pb_bg.content_margin_top = 0
	pb_bg.content_margin_bottom = 0
	t.set_stylebox("background", "ProgressBar", pb_bg)
	t.set_stylebox("fill", "ProgressBar", box(BTN_GREEN, 8))
	t.set_stylebox("normal", "LineEdit", box(Color.WHITE, 10, LINE))
	t.set_stylebox("focus", "LineEdit", box(Color.WHITE, 10, ACCENT))
	t.set_color("font_color", "LineEdit", TEXT)
	t.set_font("font", "LineEdit", font_ui())
	var vs := StyleBoxLine.new()
	vs.color = Color(0, 0, 0, 0)
	vs.vertical = true
	vs.thickness = 6
	t.set_stylebox("separator", "VSeparator", vs)
	var hs := StyleBoxLine.new()
	hs.color = LINE_DIM
	hs.thickness = 2
	t.set_stylebox("separator", "HSeparator", hs)
	t.set_stylebox("scroll", "VScrollBar", box(PAPER_DARK, 8))
	t.set_stylebox("grabber", "VScrollBar", box(MUTED, 8))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(TEXT, 8))
	_theme = t
	return t


static func _knob(c: Color) -> ImageTexture:
	var n := 22
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	var ctr := Vector2(n, n) * 0.5 - Vector2(0.5, 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(ctr)
			if d <= n * 0.5 - 0.5:
				img.set_pixel(x, y, OUTLINE if d > n * 0.5 - 3.0 else c)
	return ImageTexture.create_from_image(img)


# ---------------------------------------------------------------- widgets
static func label(text: String, size: int = 16, color: Color = TEXT, wrap: bool = false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if wrap:
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


## White lettering with a thick dark outline, for text over the map or coloured badges.
static func outlined(l: Label, outline: int = 6, color: Color = Color.WHITE) -> Label:
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_outline_color", OUTLINE)
	l.add_theme_constant_override("outline_size", outline)
	return l


## Small capitals for section names.
static func caption(text: String, size: int = 12, color: Color = MUTED) -> Label:
	var l := label(text.to_upper(), size + 1, color)
	return l


## Big friendly heading in the cartoon face.
static func title(text: String, size: int = 24, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", font_title())
	return l


## Number / value text.
static func mono(text: String, size: int = 16, color: Color = TEXT) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", font_mono())
	return l


static func rich(text: String, size: int = 16) -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.fit_content = true
	r.scroll_active = false
	r.text = text
	r.add_theme_font_override("normal_font", font_ui())
	r.add_theme_font_override("bold_font", font_title())
	r.add_theme_font_override("mono_font", font_mono())
	r.add_theme_font_size_override("normal_font_size", size)
	r.add_theme_font_size_override("bold_font_size", size - 2)
	r.add_theme_font_size_override("mono_font_size", size)
	r.add_theme_color_override("default_color", TEXT)
	return r


## Chunky game button (blue unless coloured with color_button()).
static func button(text: String, cb: Callable, tooltip: String = "", c: Color = BTN_BLUE) -> Button:
	var b := Button.new()
	b.text = text
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_title())
	b.add_theme_font_size_override("font_size", 13)
	color_button(b, c)
	b.pressed.connect(func() -> void:
		Sound.play("click")
		var tw := b.create_tween()
		b.pivot_offset = b.size * 0.5
		tw.tween_property(b, "scale", Vector2(0.94, 0.94), 0.05)
		tw.tween_property(b, "scale", Vector2.ONE, 0.09)
		cb.call())
	return b


## Puts a Kenney Game Icon (assets/ui/icons/<name>.png, white) on a button.
static func with_icon(b: Button, name: String, size: int = 20) -> Button:
	var path := "res://assets/ui/icons/%s.png" % name
	if ResourceLoader.exists(path):
		b.icon = load(path)
		b.add_theme_constant_override("icon_max_width", size)
		b.add_theme_constant_override("h_separation", 6)
		b.icon_alignment = HORIZONTAL_ALIGNMENT_LEFT if b.text != "" else HORIZONTAL_ALIGNMENT_CENTER
	return b


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func panel(bg: Color = BG, _frame: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", paper(bg if bg != BG_LIGHT else BG_LIGHT))
	return p


## "Name            value" row.
static func stat_row(name: String, value: String, value_color: Color = TEXT) -> HBoxContainer:
	var h := hbox(6)
	var n := label(name, 15, MUTED)
	h.add_child(n)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(gap)
	var v := mono(value, 16, value_color)
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.clip_text = true
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_stretch_ratio = 3.0
	v.tooltip_text = value
	v.mouse_filter = Control.MOUSE_FILTER_PASS
	gap.size_flags_stretch_ratio = 0.01
	h.add_child(v)
	return h


## Rounded progress bar in a dark well (like a health bar).
static func bar(value: float, max_value: float, color: Color, width: float = 160.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = max_value
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, 16)
	var fill := box(color, 8)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	fill.border_color = OUTLINE
	fill.set_border_width_all(2)
	p.add_theme_stylebox_override("fill", fill)
	return p


static func swatch(c: Color, size: Vector2 = Vector2(10, 10)) -> Panel:
	var r := Panel.new()
	var sb := box(c, 6, OUTLINE)
	sb.set_border_width_all(2)
	r.add_theme_stylebox_override("panel", sb)
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Coloured badge with outlined white lettering, e.g. "NEW!" or "URGENT".
static func stamp(text: String, color: Color = BAD, angle_deg: float = -4.0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(color, 10, OUTLINE)
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	p.add_theme_stylebox_override("panel", sb)
	var l := outlined(title(text, 15), 5)
	p.add_child(l)
	p.rotation_degrees = clampf(angle_deg, -4.0, 4.0)
	p.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return p


static func clear(node: Node) -> void:
	for c in node.get_children():
		node.remove_child(c)
		c.queue_free()


static func signed_money(v: float) -> String:
	return ("+" if v >= 0 else "") + City.fmt_money(v)


static func num(v: float, decimals: int = 0) -> String:
	if decimals == 0:
		var s := str(roundi(v))
		var out := ""
		var neg := s.begins_with("-")
		if neg:
			s = s.substr(1)
		while s.length() > 3:
			out = "," + s.substr(s.length() - 3) + out
			s = s.substr(0, s.length() - 3)
		return ("-" if neg else "") + s + out
	return ("%." + str(decimals) + "f") % v
