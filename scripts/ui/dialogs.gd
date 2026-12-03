class_name Dialogs
extends Control
## Modal windows: event decisions, pause menu (save / load / settings), game over.
## The simulation is paused while a dialog is open and resumes at the previous speed.

const K := preload("res://scripts/ui/ui_kit.gd")

var city: City
var hud: Node
var _dim: ColorRect
var _window: PanelContainer
var _body: VBoxContainer
var _resume_speed := 1
var _open := false
var _stamp_slot: HBoxContainer


func setup(p_city: City, p_hud: Node) -> void:
	city = p_city
	hud = p_hud
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dim = ColorRect.new()
	_dim.color = Color(0, 0, 0, 0.45)
	_dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dim.visible = false
	add_child(_dim)
	_window = K.panel()
	_window.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_window.visible = false
	add_child(_window)
	_body = K.vbox(10)
	_body.custom_minimum_size = Vector2(560, 0)
	_window.add_child(_body)


func is_open() -> bool:
	return _open


func _show(title: String, color: Color = K.ACCENT) -> void:
	if not _open:
		_resume_speed = city.clock.speed if city.clock.speed > 0 else 1
	city.clock.set_speed(0)
	_open = true
	K.clear(_body)
	# Coloured title banner across the top of the window.
	var band := PanelContainer.new()
	var bsb := K.button_box(color.lerp(Color.WHITE, 0.1) if color != K.TEXT else K.BTN_BLUE)
	bsb.content_margin_top = 10
	bsb.content_margin_bottom = 10
	band.add_theme_stylebox_override("panel", bsb)
	var head := K.hbox(12)
	var col := K.vbox(0)
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(K.outlined(K.title(title, 22), 7))
	col.add_child(K.outlined(K.label("%s  ·  %s" % [city.city_name, city.clock.date_text()], 13), 4))
	head.add_child(col)
	band.add_child(head)
	_stamp_slot = head
	_body.add_child(band)
	_dim.visible = true
	_dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_window.visible = true


func _layout() -> void:
	# Wrapped labels only know their height once they have a width: give them the body width,
	# then lay out again on the next frame when the containers have sorted.
	for c in _body.get_children():
		if c is Label and (c as Label).autowrap_mode != TextServer.AUTOWRAP_OFF:
			(c as Label).custom_minimum_size.x = _body.custom_minimum_size.x
	_fit()
	_fit.call_deferred()


func _fit() -> void:
	_window.reset_size()
	_window.position = (size - _window.size) * 0.5


func close() -> void:
	_open = false
	_dim.visible = false
	_window.visible = false
	city.clock.set_speed(_resume_speed)


# ---------------------------------------------------------------- events
func show_event(e: EventDef) -> void:
	Sound.play("event")
	_show(e.title, K.WARN)
	_stamp_slot.add_child(K.stamp("Urgent", K.BAD, -9.0))
	_body.add_child(K.label(e.text, 16, K.TEXT, true))
	_body.add_child(K.label("How do you respond?", 15, K.MUTED))
	for i in e.choices.size():
		var c: Dictionary = e.choices[i]
		var idx := i
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(540, 62)
		var v := K.vbox(2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 12
		v.offset_top = 6
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l1 := K.outlined(K.label(String(c.get("label", "")), 17), 5)
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l2 := K.outlined(K.label(String(c.get("detail", "")), 13, Color.WHITE, true), 4)
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		l2.custom_minimum_size.x = 510
		v.add_child(l1)
		v.add_child(l2)
		b.add_child(v)
		var cost := -float((c.get("effects", {}) as Dictionary).get("money", 0.0))
		if cost > 0 and not city.economy.can_afford(cost):
			b.disabled = true
			b.tooltip_text = "Not enough money"
		b.pressed.connect(func() -> void:
			Sound.play("click")
			var why := city.events.choose(idx)
			if why != "":
				city.notify(why, "error")
				return
			city.notify("%s: %s" % [e.title, String(c.get("label", ""))], "info")
			close())
		_body.add_child(b)
	_layout()


# ---------------------------------------------------------------- diplomacy
## A rival's message. options = [{label, detail, cb}]
func show_proposal(title: String, text: String, options: Array) -> void:
	if _open:
		return  # never stack memos; the rival will ask again later
	Sound.play("event")
	_show(title, K.ACCENT)
	_stamp_slot.add_child(K.stamp("Envoy", K.WARN, -7.0))
	_body.add_child(K.label(text, 16, K.TEXT, true))
	for o: Dictionary in options:
		var opt := o
		var b := Button.new()
		b.focus_mode = Control.FOCUS_NONE
		b.custom_minimum_size = Vector2(540, 58)
		var v := K.vbox(2)
		v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 12
		v.offset_top = 6
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l1 := K.outlined(K.label(String(o.label), 17), 5)
		var l2 := K.outlined(K.label(String(o.detail), 13, Color.WHITE, true), 4)
		l2.custom_minimum_size.x = 510
		for l in [l1, l2]:
			(l as Control).mouse_filter = Control.MOUSE_FILTER_IGNORE
			v.add_child(l)
		b.add_child(v)
		b.pressed.connect(func() -> void:
			Sound.play("click")
			close()
			(opt.cb as Callable).call())
		_body.add_child(b)
	_layout()


func show_victory(winner: StringName) -> void:
	var mine := winner == CultureManager.PLAYER
	_show("Culture victory" if mine else "Culture victory lost", K.GOOD if mine else K.BAD)
	_stamp_slot.add_child(K.stamp("Approved" if mine else "Void", K.GOOD if mine else K.BAD, -10.0))
	var text := "%s is now the cultural capital of the region. Artists, scholars and tourists from every neighbouring city come to see it." % city.city_name \
		if mine else "%s reached %s culture first and became the cultural capital of the region." % [city.diplomacy.rival_name(winner), K.num(CultureManager.CULTURE_VICTORY)]
	_body.add_child(K.label(text, 16, K.TEXT, true))
	_body.add_child(K.label("You can keep building your city.", 15, K.MUTED))
	_body.add_child(K.button("Continue", close))
	_body.add_child(K.button("Main menu", func() -> void: Game.to_main_menu()))
	_layout()


# ---------------------------------------------------------------- pause menu
func show_pause_menu() -> void:
	_show("Paused — %s" % city.city_name)
	for item: Array in [["Resume", close], ["Save city", _save], ["Load city", show_load], ["Settings", show_settings],
			["Main menu", func() -> void: Game.to_main_menu()], ["Quit to desktop", func() -> void: get_tree().quit()]]:
		var b := K.button(item[0], item[1])
		b.custom_minimum_size = Vector2(540, 44)
		_body.add_child(b)
	_layout()


func _save() -> void:
	var why := SaveManager.save_city(city, city.city_name)
	if why == "":
		city.notify("City saved.", "good")
		Sound.play("success")
	else:
		city.notify(why, "error")
	close()


func show_load() -> void:
	_show("Load a city")
	var saves := SaveManager.list_saves()
	if saves.is_empty():
		_body.add_child(K.label("No saved cities yet.", 15, K.MUTED))
	for s: Dictionary in saves:
		var path: String = s.path
		var b := K.button("%s  ·  %s  ·  %s citizens  ·  %s" % [s.name, s.date, K.num(float(s.population)), City.fmt_money(float(s.money))], func() -> void:
			var err := Game.load_city(path)
			if err != "":
				city.notify(err, "error"), "Saved " + String(s.saved_at))
		b.custom_minimum_size = Vector2(540, 40)
		_body.add_child(b)
	_body.add_child(K.button("Back", show_pause_menu))
	_layout()


func show_settings() -> void:
	_show("Settings")
	var edge := CheckBox.new()
	edge.text = "Edge scrolling (move the camera with the mouse at the screen edge)"
	edge.button_pressed = Game.edge_scrolling
	edge.toggled.connect(func(on: bool) -> void:
		Game.edge_scrolling = on
		Game.save_settings())
	_body.add_child(edge)
	var grid := CheckBox.new()
	grid.text = "Always show the grid"
	grid.button_pressed = Game.show_grid_always
	grid.toggled.connect(func(on: bool) -> void:
		Game.show_grid_always = on
		Game.save_settings()
		city.terrain.show_grid(on))
	_body.add_child(grid)
	var qrow := K.hbox(8)
	qrow.add_child(K.label("Graphics quality", 15))
	for i in 3:
		var qi := i
		var qb := K.button(Game.QUALITY_NAMES[i], func() -> void:
			Game.graphics_quality = qi
			Game.save_settings()
			Game.apply_graphics(city.get_node("WorldEnvironment").environment, city.get_node("Sun"), city.get_viewport())
			show_settings(), ["Fastest: no ambient occlusion, hard shadows, 75% render scale (FSR)", "Balanced (recommended for laptops)", "Best looking: ambient occlusion, soft shadows, MSAA"][i])
		if i == Game.graphics_quality:
			K.set_active(qb, true)
		qrow.add_child(qb)
	_body.add_child(qrow)
	_body.add_child(_slider("Camera speed", Game.camera_speed, 0.3, 3.0, func(v: float) -> void:
		Game.camera_speed = v
		Game.save_settings()))
	_body.add_child(_slider("Music volume", Sound.music_volume, 0.0, 1.0, func(v: float) -> void: Sound.set_volumes(Sound.sfx_volume, v)))
	_body.add_child(_slider("Effects volume", Sound.sfx_volume, 0.0, 1.0, func(v: float) -> void: Sound.set_volumes(v, Sound.music_volume)))
	_body.add_child(K.label("Controls: WASD/arrows pan · Q/E rotate · wheel zoom · right-drag rotate · middle-drag pan\nR rotate building · M move selected building · T roads · X bulldoze · Space pause · 1/2/3 speed · Tab dashboard · Esc cancel/menu", 13, K.MUTED, true))
	_body.add_child(K.button("Back", show_pause_menu))
	_layout()


static func _slider(name: String, value: float, lo: float, hi: float, cb: Callable) -> HBoxContainer:
	var h := K.hbox(10)
	var l := K.label(name, 15, K.MUTED)
	l.custom_minimum_size.x = 160
	h.add_child(l)
	var s := HSlider.new()
	s.min_value = lo
	s.max_value = hi
	s.step = 0.05
	s.value = value
	s.custom_minimum_size.x = 300
	s.value_changed.connect(cb)
	h.add_child(s)
	return h


# ---------------------------------------------------------------- game over
func show_game_over(reason: String) -> void:
	_show("Game over", K.BAD)
	_stamp_slot.add_child(K.stamp("Void", K.BAD, -12.0))
	_body.add_child(K.label(reason + "\nThe regional government has taken over the city's finances.", 16, K.TEXT, true))
	_body.add_child(K.label("You reached %s citizens and completed %d goals." % [K.num(city.population.peak_population), city.progression.completed.size()], 15, K.MUTED))
	_body.add_child(K.button("Load a saved city", show_load))
	_body.add_child(K.button("Main menu", func() -> void: Game.to_main_menu()))
	_layout()
