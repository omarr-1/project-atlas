class_name UIKit
extends RefCounted
## Blueprint / architect look for every Project Atlas screen:
## navy drafting paper with a fine grid, thin white technical lines with corner marks,
## a condensed technical typeface, monospace numbers and red "correction" marks for problems.

const PAPER := Color(0.075, 0.2, 0.36)
const PAPER_DARK := Color(0.05, 0.14, 0.27)
const GRID := Color(0.4, 0.62, 0.85, 0.13)
const LINE := Color(0.9, 0.95, 1.0)
const LINE_DIM := Color(0.7, 0.82, 0.95, 0.5)
const BG := Color(0.075, 0.2, 0.36, 0.96)
const BG_LIGHT := Color(0.1, 0.26, 0.44, 0.96)
const BORDER := Color(0.75, 0.86, 1.0, 0.55)
const ACCENT := Color(0.55, 0.88, 1.0)
const TEXT := Color(0.93, 0.96, 1.0)
const MUTED := Color(0.62, 0.74, 0.88)
const GOOD := Color(0.6, 1.0, 0.75)
const BAD := Color(1.0, 0.48, 0.42)      # red pencil
const WARN := Color(1.0, 0.85, 0.42)     # yellow highlighter

static var _theme: Theme
static var _paper: Dictionary = {}
static var _fonts: Dictionary = {}


# ---------------------------------------------------------------- fonts
## Condensed technical face (Bahnschrift on Windows), falls back to whatever the system has.
static func font_ui() -> Font:
	return _font("ui", ["Bahnschrift", "DIN Alternate", "Roboto Condensed", "Arial Narrow", "DejaVu Sans Condensed", "Liberation Sans Narrow"], 0, 400)


static func font_title() -> Font:
	return _font("title", ["Bahnschrift SemiBold Condensed", "Bahnschrift", "DIN Condensed", "Roboto Condensed", "DejaVu Sans Condensed"], 2, 600)


## Monospace numbers, like an engineer's table.
static func font_mono() -> Font:
	return _font("mono", ["Consolas", "Cascadia Mono", "Menlo", "DejaVu Sans Mono", "Liberation Mono", "Courier New"], 0, 400)


static func _font(key: String, names: Array, spacing: int, weight: int) -> Font:
	if _fonts.has(key):
		return _fonts[key]
	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(names)
	sf.font_weight = weight
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	var fv := FontVariation.new()
	fv.base_font = sf
	fv.spacing_glyph = spacing
	_fonts[key] = fv
	return fv


# ---------------------------------------------------------------- styleboxes
## Drafting paper: navy, fine grid, white frame with heavier corner marks. 9-sliced, grid tiles.
static func paper(tint: Color = PAPER, frame: bool = true) -> StyleBoxTexture:
	var key := "%s|%s" % [tint.to_html(), frame]
	if _paper.has(key):
		return _paper[key]
	var n := 96
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	img.fill(tint)
	for i in n:
		for j in n:
			if (i - 12) % 12 == 0 or (j - 12) % 12 == 0:
				img.set_pixel(i, j, tint.blend(GRID))
	if frame:
		var line := LINE_DIM
		for i in range(3, n - 3):
			img.set_pixel(i, 3, line)
			img.set_pixel(i, n - 4, line)
			img.set_pixel(3, i, line)
			img.set_pixel(n - 4, i, line)
		# corner marks
		for k in range(0, 11):
			for t in range(2, 4):
				for c: Vector2i in [Vector2i(2 + k, t), Vector2i(t, 2 + k), Vector2i(n - 3 - k, t), Vector2i(n - 1 - t, 2 + k),
						Vector2i(2 + k, n - 1 - t), Vector2i(t, n - 3 - k), Vector2i(n - 3 - k, n - 1 - t), Vector2i(n - 1 - t, n - 3 - k)]:
					img.set_pixelv(c, LINE)
	var sb := StyleBoxTexture.new()
	sb.texture = ImageTexture.create_from_image(img)
	sb.texture_margin_left = 12
	sb.texture_margin_right = 12
	sb.texture_margin_top = 12
	sb.texture_margin_bottom = 12
	sb.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.axis_stretch_vertical = StyleBoxTexture.AXIS_STRETCH_MODE_TILE_FIT
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_paper[key] = sb
	return sb


## Square box with a thin technical line (radius is ignored: blueprints have sharp corners).
static func box(c: Color, _radius: int = 0, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	if border.a > 0.0:
		sb.border_color = border
		sb.set_border_width_all(1)
	return sb


static func theme() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font_ui()
	t.default_font_size = 17
	t.set_stylebox("panel", "PanelContainer", paper())
	t.set_stylebox("panel", "Panel", paper())
	var styles := {
		"normal": [Color(1, 1, 1, 0.0), LINE_DIM],
		"hover": [Color(0.55, 0.88, 1.0, 0.14), LINE],
		"pressed": [Color(0.55, 0.88, 1.0, 0.3), LINE],
		"disabled": [Color(0, 0, 0, 0.0), Color(0.6, 0.7, 0.85, 0.22)],
		"focus": [Color(0, 0, 0, 0), Color(0, 0, 0, 0)],
	}
	for state: String in styles:
		var sb := box(styles[state][0], 0, styles[state][1])
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		if state == "focus":
			sb.draw_center = false
		t.set_stylebox(state, "Button", sb)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color.WHITE)
	t.set_color("font_pressed_color", "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", Color(0.6, 0.7, 0.85, 0.45))
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "CheckBox", TEXT)
	t.set_stylebox("panel", "TooltipPanel", box(PAPER_DARK, 0, LINE))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", 15)
	t.set_stylebox("slider", "HSlider", box(Color(1, 1, 1, 0.15), 0))
	t.set_stylebox("grabber_area", "HSlider", box(ACCENT, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(LINE, 0))
	t.set_icon("grabber", "HSlider", _tick(LINE, 12, 18))
	t.set_icon("grabber_highlight", "HSlider", _tick(ACCENT, 12, 18))
	t.set_stylebox("background", "ProgressBar", box(Color(0, 0, 0, 0.0), 0, LINE_DIM))
	t.set_stylebox("fill", "ProgressBar", box(ACCENT, 0))
	t.set_stylebox("normal", "LineEdit", box(PAPER_DARK, 0, LINE))
	t.set_stylebox("focus", "LineEdit", box(PAPER_DARK, 0, ACCENT))
	t.set_font("font", "LineEdit", font_mono())
	var vs := StyleBoxLine.new()
	vs.color = LINE_DIM
	vs.vertical = true
	t.set_stylebox("separator", "VSeparator", vs)
	var hs := StyleBoxLine.new()
	hs.color = LINE_DIM
	t.set_stylebox("separator", "HSeparator", hs)
	t.set_stylebox("scroll", "VScrollBar", box(Color(1, 1, 1, 0.05), 0))
	t.set_stylebox("grabber", "VScrollBar", box(LINE_DIM, 0))
	t.set_stylebox("grabber_highlight", "VScrollBar", box(LINE, 0))
	_theme = t
	return t


static func _tick(c: Color, w: int, h: int) -> ImageTexture:
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))
	for y in h:
		for x in range(w / 2 - 2, w / 2 + 2):
			img.set_pixel(x, y, c)
	for x in w:
		img.set_pixel(x, h / 2, c)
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


## Spaced capital letters, like drawing annotations.
static func caption(text: String, size: int = 12, color: Color = MUTED) -> Label:
	var l := label(text.to_upper(), size, color)
	l.add_theme_font_override("font", font_title())
	return l


static func title(text: String, size: int = 24, color: Color = LINE) -> Label:
	var l := label(text.to_upper(), size, color)
	l.add_theme_font_override("font", font_title())
	return l


## Monospace value (numbers, money, dates).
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
	r.add_theme_font_size_override("bold_font_size", size)
	r.add_theme_font_size_override("mono_font_size", size - 1)
	r.add_theme_color_override("default_color", TEXT)
	return r


static func button(text: String, cb: Callable, tooltip: String = "") -> Button:
	var b := Button.new()
	b.text = text.to_upper()
	b.tooltip_text = tooltip
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_override("font", font_title())
	b.add_theme_font_size_override("font_size", 15)
	b.pressed.connect(func() -> void:
		Sound.play("click")
		cb.call())
	return b


static func hbox(sep: int = 8) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", sep)
	return h


static func vbox(sep: int = 6) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", sep)
	return v


static func panel(_bg: Color = BG, frame: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", paper(PAPER, frame))
	return p


## "NAME ............ value" row with a dotted leader, like a drawing schedule.
static func stat_row(name: String, value: String, value_color: Color = TEXT) -> HBoxContainer:
	var h := hbox(6)
	var n := label(name, 15, MUTED)
	h.add_child(n)
	var dots := Label.new()
	dots.text = " . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . . ."
	dots.clip_text = true
	dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dots.add_theme_color_override("font_color", Color(0.7, 0.82, 0.95, 0.28))
	dots.add_theme_font_size_override("font_size", 13)
	h.add_child(dots)
	h.add_child(mono(value, 15, value_color))
	return h


static func bar(value: float, max_value: float, color: Color, width: float = 160.0) -> ProgressBar:
	var p := ProgressBar.new()
	p.max_value = max_value
	p.value = value
	p.show_percentage = false
	p.custom_minimum_size = Vector2(width, 12)
	var fill := box(Color(color, 0.85), 0)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	p.add_theme_stylebox_override("fill", fill)
	return p


static func swatch(c: Color, size: Vector2 = Vector2(10, 10)) -> ColorRect:
	var r := ColorRect.new()
	r.color = c
	r.custom_minimum_size = size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


## Rubber-stamp label (rotated, framed), e.g. "APPROVED" or "URGENT".
static func stamp(text: String, color: Color = BAD, angle_deg: float = -8.0) -> PanelContainer:
	var p := PanelContainer.new()
	var sb := box(Color(0, 0, 0, 0), 0, color)
	sb.set_border_width_all(2)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 2
	sb.content_margin_bottom = 2
	p.add_theme_stylebox_override("panel", sb)
	var l := title(text, 18, color)
	p.add_child(l)
	p.rotation_degrees = angle_deg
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
