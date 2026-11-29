extends Control
## Title screen over a live 3D view of a demo town.

const K := preload("res://scripts/ui/ui_kit.gd")

var _panel: VBoxContainer
var _name_edit: LineEdit


func _ready() -> void:
	theme = K.theme()
	Sound.play_music()
	var shade := ColorRect.new()
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.15, 0.29, 0.93))
	g.set_color(1, Color(0.05, 0.15, 0.29, 0.0))
	var gt := GradientTexture2D.new()
	gt.gradient = g
	gt.fill_from = Vector2(0, 0)
	gt.fill_to = Vector2(0.6, 0)
	var tr := TextureRect.new()
	tr.texture = gt
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(tr)
	var box := K.vbox(14)
	box.position = Vector2(90, 150)
	add_child(box)
	box.add_child(K.caption("Drawing no. 001 · city planning department", 13))
	box.add_child(K.title("Project Atlas", 72, K.LINE))
	box.add_child(K.label("Build a city. Manage a civilization. Shape its future.", 21, K.ACCENT))
	var sp := Control.new()
	sp.custom_minimum_size.y = 30
	box.add_child(sp)
	_panel = K.vbox(10)
	box.add_child(_panel)
	_show_main()
	var ver := K.caption("Rev. 2.0 · Godot 4 · scale 1:500", 11)
	ver.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	ver.position = Vector2(20, -34)
	add_child(ver)


func _button(text: String, cb: Callable, enabled: bool = true) -> Button:
	var b := K.button(text, cb)
	b.custom_minimum_size = Vector2(340, 50)
	b.add_theme_font_size_override("font_size", 19)
	b.disabled = not enabled
	_panel.add_child(b)
	return b


func _show_main() -> void:
	K.clear(_panel)
	var saves := SaveManager.list_saves()
	if not saves.is_empty():
		_button("Continue: %s" % saves[0].name, func() -> void: _load(saves[0].path))
	_button("New city", _show_new)
	_button("Load city", _show_load, not saves.is_empty())
	_button("Tutorial", func() -> void: Game.start_new_city("Tutorial Town", true))
	_button("How to play", _show_help)
	_button("Quit", func() -> void: get_tree().quit())


func _show_new() -> void:
	K.clear(_panel)
	_panel.add_child(K.label("Name your city", 18))
	_name_edit = LineEdit.new()
	_name_edit.text = "New Atlas"
	_name_edit.custom_minimum_size = Vector2(340, 44)
	_name_edit.max_length = 28
	_panel.add_child(_name_edit)
	_button("Found the city", func() -> void: Game.start_new_city(_name_edit.text, not Game.tutorial_done))
	_button("Back", _show_main)


func _show_load() -> void:
	K.clear(_panel)
	for s: Dictionary in SaveManager.list_saves():
		var path: String = s.path
		var b := _button("%s · %s · %s citizens" % [s.name, s.date, K.num(float(s.population))], func() -> void: _load(path))
		b.custom_minimum_size.x = 520
	_button("Back", _show_main)


func _load(path: String) -> void:
	var err := Game.load_city(path)
	if err != "":
		K.clear(_panel)
		_panel.add_child(K.label("Could not load: " + err, 16, K.BAD))
		_button("Back", _show_main)


func _show_help() -> void:
	K.clear(_panel)
	var r := K.rich("""[b]Your job:[/b] grow a prosperous city without going broke.
• [b]Zones[/b] — paint Residential, Commercial and Industrial land next to roads. Developers build there when the demand bars (bottom right) are high.
• [b]Roads[/b] carry power and water. Every network must reach the highway at the map edge.
• [b]Power & water[/b] — power plants, and water pumps next to the river. Shortages switch buildings off.
• [b]Services[/b] (clinic, school, police, fire) and [b]parks[/b] keep people happy; pollution and high taxes don't.
• [b]Dashboard[/b] (Tab) shows the economy, resources, satisfaction, research, land and goals.
• [b]Events[/b] force decisions with real consequences.

[b]Camera:[/b] WASD pan · Q/E rotate · mouse wheel zoom · right-drag rotate · middle-drag pan
[b]Build:[/b] R rotate · right-click/Esc cancel · T roads · X bulldoze · Space pause · 1/2/3 speed""", 16)
	r.custom_minimum_size = Vector2(620, 0)
	_panel.add_child(r)
	_button("Back", _show_main)
