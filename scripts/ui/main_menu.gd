extends Control
## Title screen over a live 3D view of a demo town at golden hour.
## Bouncing logo, a big pulsing PLAY button, secondary buttons that slide in, drifting
## cartoon clouds, a soft vignette and a rotating tips ticker. Sub-pages (new city, load,
## how to play) open in a cream card in place of the buttons.

const K := preload("res://scripts/ui/ui_kit.gd")

const TIPS := [
	"Tap a busy road and choose Upgrade to avenue: 2.5× more traffic.",
	"A ! above someone's head means they have a request for you.",
	"Build wonders before Valoria, Korvath and Lumen do!",
	"Water pumps must stand next to water: the lake or the river.",
	"Click any citizen to read what they think of your city.",
	"Press R to turn a building before you place it, M to move it later.",
	"Jammed streets make workplaces slower. Check the Traffic layer.",
	"Rush hour is at 8:00 and 17:30. Watch the streets fill up!",
	"A Defense Command keeps Korvath's raiders away.",
	"Parks and plazas add culture, and culture brings tourists.",
	"Tap the gold coin bubbles over shops and factories to collect bonus cash.",
	"Upgrades need a foundation check: solve it and get 15% of the price back!",
	"Three right answers in a row give a 25% streak bonus.",
]

var _panel: VBoxContainer
var _name_edit: LineEdit
var _logo: Control
var _tip: Label
var _tip_i := 0
var _clouds: Array[Control] = []
var _t := 0.0


func _ready() -> void:
	if "bench" in OS.get_cmdline_user_args():
		Game.tutorial_done = true
		City.starter_town = false   # the benchmark grows its own test city on the empty map
		Game.start_new_city.call_deferred("Benchmark", false)
		return
	theme = K.theme()
	Sound.play_music()
	_build_vignette()
	_build_clouds()
	_build_logo()
	_panel = K.vbox(12)
	_panel.position = Vector2(96, 400)
	add_child(_panel)
	_show_main()
	_build_tips()
	var ver := K.outlined(K.label("Version 3  ·  made with Godot 4", 13), 4)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	ver.offset_left = -260
	ver.offset_top = -36
	add_child(ver)


func _process(delta: float) -> void:
	_t += delta
	if _logo:
		_logo.rotation = sin(_t * 1.3) * 0.015
		_logo.position.y = 70.0 + sin(_t * 1.7) * 5.0
	var w := get_viewport_rect().size.x
	for c in _clouds:
		c.position.x += delta * float(c.get_meta("speed"))
		if c.position.x > w + 40:
			c.position.x = -c.size.x - 40


# ---------------------------------------------------------------- decoration
func _build_vignette() -> void:
	var g := Gradient.new()
	g.set_color(0, Color(0, 0, 0, 0.0))
	g.add_point(0.55, Color(0.02, 0.03, 0.08, 0.1))
	g.set_color(g.get_point_count() - 1, Color(0.02, 0.03, 0.08, 0.62))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill = GradientTexture2D.FILL_RADIAL
	gt.fill_from = Vector2(0.6, 0.45)
	gt.fill_to = Vector2(1.25, 1.1)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	# Darker band on the left so the buttons read well.
	var g2 := Gradient.new()
	g2.set_color(0, Color(0.02, 0.04, 0.1, 0.55))
	g2.set_color(1, Color(0.02, 0.04, 0.1, 0.0))
	var gt2 := GradientTexture2D.new()
	gt2.gradient = g2
	gt2.fill_to = Vector2(0.45, 0)
	var tr2 := TextureRect.new()
	tr2.texture = gt2
	tr2.stretch_mode = TextureRect.STRETCH_SCALE
	tr2.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr2)


func _build_clouds() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 4:
		var c := Cloud.new()
		c.size = Vector2(rng.randf_range(200, 340), rng.randf_range(80, 120))
		# Opaque puffs along the top edge, like a frame (translucent circles would show seams).
		c.position = Vector2(rng.randf_range(560, 1500), rng.randf_range(-58, -10))
		c.modulate = Color(1, 1, 1, 0.97)
		c.set_meta("speed", rng.randf_range(8.0, 22.0))
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(c)
		_clouds.append(c)


func _build_logo() -> void:
	_logo = Control.new()
	_logo.position = Vector2(86, 70)
	_logo.size = Vector2(620, 300)
	_logo.pivot_offset = Vector2(260, 150)
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_logo)
	# Blue ribbon with "PROJECT".
	var rib := PanelContainer.new()
	var rsb := K.button_box(K.BTN_BLUE)
	rsb.content_margin_left = 22
	rsb.content_margin_right = 22
	rib.add_theme_stylebox_override("panel", rsb)
	rib.add_child(K.outlined(K.title("PROJECT", 30), 8))
	rib.position = Vector2(14, 0)
	rib.rotation_degrees = -4.0
	_logo.add_child(rib)
	# Giant yellow ATLAS with a drop shadow.
	var shadow := K.outlined(K.title("ATLAS", 138), 26, Color(0, 0, 0, 0.0))
	shadow.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.45))
	shadow.position = Vector2(6, 52)
	_logo.add_child(shadow)
	var atlas := K.outlined(K.title("ATLAS", 138), 22, Color(1.0, 0.82, 0.18))
	atlas.add_theme_color_override("font_shadow_color", Color(0.85, 0.45, 0.05))
	atlas.add_theme_constant_override("shadow_offset_y", 6)
	atlas.add_theme_constant_override("shadow_offset_x", 0)
	atlas.position = Vector2(0, 44)
	_logo.add_child(atlas)
	var tag := K.stamp("City builder  ·  Strategy", K.BTN_ORANGE, 3.0)
	tag.position = Vector2(300, 238)
	_logo.add_child(tag)
	# Drop in with a bounce.
	_logo.scale = Vector2(0.3, 0.3)
	_logo.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_logo, "scale", Vector2.ONE, 0.7).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_logo, "modulate:a", 1.0, 0.3)


func _build_tips() -> void:
	var pill := PanelContainer.new()
	var sb := K.box(Color(0.08, 0.06, 0.05, 0.72), 18, K.OUTLINE)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	pill.add_theme_stylebox_override("panel", sb)
	pill.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	pill.offset_left = -330
	pill.offset_right = 330
	pill.offset_top = -78
	pill.offset_bottom = -30
	pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pill)
	var h := K.hbox(12)
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	pill.add_child(h)
	h.add_child(GameIcon.new("star", 28))
	_tip = K.outlined(K.label("", 17), 5)
	h.add_child(_tip)
	_tip_i = randi() % TIPS.size()
	_tip.text = "Tip:  " + TIPS[_tip_i]
	var timer := Timer.new()
	timer.wait_time = 6.0
	timer.autostart = true
	add_child(timer)
	timer.timeout.connect(func() -> void:
		var tw := create_tween()
		tw.tween_property(_tip, "modulate:a", 0.0, 0.25)
		tw.tween_callback(func() -> void:
			_tip_i = (_tip_i + 1) % TIPS.size()
			_tip.text = "Tip:  " + TIPS[_tip_i])
		tw.tween_property(_tip, "modulate:a", 1.0, 0.25))


# ---------------------------------------------------------------- pages
func _button(parent: Control, text: String, cb: Callable, c: Color, w: float, h: float, font: int, enabled: bool = true) -> Button:
	var b := K.button(text, cb, "", c)
	b.custom_minimum_size = Vector2(w, h)
	b.add_theme_font_size_override("font_size", font)
	b.disabled = not enabled
	parent.add_child(b)
	return b


## Slides the children of `_panel` in from the left, one after another.
func _animate_in() -> void:
	var i := 0
	for c in _panel.get_children():
		var ctl := c as Control
		ctl.modulate.a = 0.0
		var tw := ctl.create_tween()
		tw.tween_interval(0.25 + i * 0.07)
		tw.tween_property(ctl, "modulate:a", 1.0, 0.25)
		i += 1


func _show_main() -> void:
	K.clear(_panel)
	var saves := SaveManager.list_saves()
	var play: Button
	if not saves.is_empty():
		play = _button(_panel, "Play", func() -> void: _load(saves[0].path), K.BTN_GREEN, 440, 86, 34)
		play.tooltip_text = "Continue %s" % saves[0].name
		var cont := K.outlined(K.label("Continue  %s  ·  %s" % [saves[0].name, saves[0].date], 15), 5)
		_panel.add_child(cont)
	else:
		play = _button(_panel, "Play", _show_new, K.BTN_GREEN, 440, 86, 34)
	# Gentle "press me" pulse on the big button.
	play.pivot_offset = Vector2(220, 43)
	var pulse := play.create_tween().set_loops()
	pulse.tween_property(play, "scale", Vector2(1.04, 1.04), 0.6).set_trans(Tween.TRANS_SINE)
	pulse.tween_property(play, "scale", Vector2.ONE, 0.6).set_trans(Tween.TRANS_SINE)
	var row := K.hbox(10)
	_panel.add_child(row)
	_button(row, "New city", _show_new, K.BTN_BLUE, 140, 60, 16, not saves.is_empty())
	_button(row, "Load", _show_load, K.BTN_BLUE, 140, 60, 16, not saves.is_empty())
	_button(row, "Tutorial", func() -> void: Game.start_new_city("Tutorial Town", true), K.BTN_ORANGE, 140, 60, 16)
	if saves.is_empty():
		(row.get_child(0) as Button).disabled = false
	var row2 := K.hbox(10)
	_panel.add_child(row2)
	_button(row2, "How to play", _show_help, K.BTN_PURPLE, 290, 52, 15)
	_button(row2, "Quit", func() -> void: get_tree().quit(), K.BTN_RED, 140, 52, 15)
	_animate_in()


## A cream card holding a sub-page, with a title banner.
func _card(title: String) -> VBoxContainer:
	K.clear(_panel)
	var card := K.panel()
	_panel.add_child(card)
	var v := K.vbox(12)
	card.add_child(v)
	var band := PanelContainer.new()
	band.add_theme_stylebox_override("panel", K.button_box(K.BTN_BLUE))
	band.add_child(K.outlined(K.title(title, 22), 7))
	v.add_child(band)
	_animate_in()
	return v


func _show_new() -> void:
	var v := _card("Found a new city")
	v.add_child(K.label("What will your city be called?", 17))
	_name_edit = LineEdit.new()
	_name_edit.text = "New Atlas"
	_name_edit.custom_minimum_size = Vector2(420, 50)
	_name_edit.add_theme_font_size_override("font_size", 22)
	_name_edit.max_length = 28
	v.add_child(_name_edit)
	v.add_child(K.label("Maths problems level", 17))
	var mrow := K.hbox(8)
	v.add_child(mrow)
	var mbtns: Array[Button] = []
	for i in 4:
		var mi := i
		var mb := _button(mrow, Game.MATH_LEVEL_NAMES[i], func() -> void:
			Game.math_level = mi
			Game.save_settings()
			for j in mbtns.size():
				K.set_active(mbtns[j], j == mi), K.BTN_PURPLE, 0, 46, 13)
		mbtns.append(mb)
		K.set_active(mb, i == Game.math_level)
	var row := K.hbox(10)
	v.add_child(row)
	_button(row, "Let's build!", func() -> void: Game.start_new_city(_name_edit.text, not Game.tutorial_done), K.BTN_GREEN, 260, 58, 18)
	_button(row, "Back", _show_main, K.BTN_GREY, 150, 58, 16)


func _show_load() -> void:
	var v := _card("Your cities")
	for s: Dictionary in SaveManager.list_saves():
		var path: String = s.path
		var b := _button(v, "%s  ·  %s citizens" % [s.name, K.num(float(s.population))], func() -> void: _load(path), K.BTN_BLUE, 460, 56, 15)
		b.tooltip_text = String(s.date)
	_button(v, "Back", _show_main, K.BTN_GREY, 150, 52, 15)


func _load(path: String) -> void:
	var err := Game.load_city(path)
	if err != "":
		var v := _card("Oops!")
		v.add_child(K.label("Could not load: " + err, 16, K.BAD, true))
		_button(v, "Back", _show_main, K.BTN_GREY, 150, 52, 15)


func _show_help() -> void:
	var v := _card("How to play")
	var r := K.rich(("""[b]Your job:[/b] grow a small town into a great, happy city.
• [b]Homes[/b] bring citizens. [b]Business[/b] (shops, offices, factories, tech) gives jobs and taxes. Everything needs a [b]road[/b].
• [b]Supplies[/b]: keep the meter at 100%% with power plants, water pumps (by the lake) and farms.
• [b]Services[/b] and [b]Fun[/b] (parks, culture, wonders) keep people happy.
• [b]Maths[/b]: upgrades need a foundation check. Tap [b]?[/b] bubbles for brain teasers and gold coins for bonus cash.
• [b]People[/b]: tap anyone in the street. A [b]![/b] means they have a request with a reward.
• [b]Rivals[/b]: at %d citizens, Valoria, Korvath and Lumen notice you: trade, race for wonders, defend your town.

[b]Camera:[/b] WASD move · Q/E rotate · mouse wheel zoom
[b]Build:[/b] R rotate · M move · T roads · X bulldoze · Space pause · 1/2/3 speed · Tab dashboard""" % int(DiplomacyManager.NOTICE_POPULATION)), 16)
	r.custom_minimum_size = Vector2(640, 0)
	v.add_child(r)
	_button(v, "Back", _show_main, K.BTN_GREY, 150, 52, 15)


## A puffy cartoon cloud.
class Cloud extends Control:
	func _draw() -> void:
		var s := size
		var col := Color(1, 1, 1)
		var shade := Color(0.85, 0.9, 1.0)
		var blobs := [[0.25, 0.62, 0.24], [0.45, 0.42, 0.3], [0.68, 0.55, 0.26], [0.85, 0.68, 0.17], [0.12, 0.72, 0.14]]
		for b: Array in blobs:
			draw_circle(Vector2(s.x * b[0], s.y * b[1] + 4), s.y * b[2] * 1.04, shade)
		draw_rect(Rect2(s.x * 0.12, s.y * 0.66, s.x * 0.76, s.y * 0.2 + 4), shade)
		for b: Array in blobs:
			draw_circle(Vector2(s.x * b[0], s.y * b[1]), s.y * b[2], col)
		draw_rect(Rect2(s.x * 0.12, s.y * 0.62, s.x * 0.76, s.y * 0.22), col)
