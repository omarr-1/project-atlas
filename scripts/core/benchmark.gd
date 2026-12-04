extends Node
## Built-in benchmark (run BENCH_ATLAS.bat, or start the game with "-- bench").
## Grows a test city for 400 days, then measures frames at Low / Medium / High graphics from
## three camera heights, plus fast-forward, with V-Sync off so we see the real headroom.
## Results go to benchmark_result.txt in the project folder, then the game quits.

const SECONDS_PER_VIEW := 4.0
const VIEWS := [["default", 90.0], ["close", 35.0], ["far", 300.0]]

var city: City
var _lines := PackedStringArray()


func _ready() -> void:
	city = get_parent() as City
	_run.call_deferred()


func _out(s: String) -> void:
	print("BENCH ", s)
	_lines.append(s)


func _wait(sec: float) -> void:
	var t := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t < int(sec * 1000.0):
		await get_tree().process_frame


func _run() -> void:
	var saved_quality := Game.graphics_quality
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_MAXIMIZED)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	city.events.enabled = false
	city.tutorial_active = true
	var hud := city.hud
	_out("Project Atlas benchmark  %s" % Time.get_datetime_string_from_system())
	_out("GPU: %s (%s)  driver: %s" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_vendor(),
		RenderingServer.get_video_adapter_api_version()])
	_out("Renderer: %s   CPU: %s x%d   OS: %s" % [ProjectSettings.get_setting("rendering/renderer/rendering_method"), OS.get_processor_name(),
		OS.get_processor_count(), OS.get_name()])
	await _wait(1.0)
	_out("Window: %s" % get_viewport().get_visible_rect().size)
	var t0 := Time.get_ticks_msec()
	CityBot.new(city).run(400)
	_out("Simulated 400 days in %d ms  (%d buildings, %d citizens)" % [Time.get_ticks_msec() - t0, city.buildings.buildings.size(),
		int(city.population.population)])
	hud.dialogs.visible = false
	city.clock.set_speed(1)
	var focus := city.buildings.grid.cell_to_world(Vector2i(48, 48))
	# Warm-up: the first frames compile shaders and load models; don't count them.
	city.camera_rig.focus(focus, 90.0, true)
	await _wait(3.0)
	city.camera_rig.focus(focus, 35.0, true)
	await _wait(2.0)
	for q in [0, 1, 2]:
		Game.graphics_quality = q
		Game.apply_graphics(city.get_node("WorldEnvironment").environment, city.get_node("Sun"), get_viewport())
		city.terrain.rebuild_forest()
		_out("")
		_out("== Graphics %s ==" % ["LOW", "MEDIUM", "HIGH"][q])
		for view: Array in VIEWS:
			city.camera_rig.focus(focus, float(view[1]), true)
			await _wait(1.2)
			await _measure(String(view[0]))
	# Fast-forward on medium: how much do the daily simulation ticks stutter?
	Game.graphics_quality = 1
	Game.apply_graphics(city.get_node("WorldEnvironment").environment, city.get_node("Sun"), get_viewport())
	city.terrain.rebuild_forest()
	city.camera_rig.focus(focus, 90.0, true)
	city.clock.set_speed(3)
	await _wait(1.0)
	_out("")
	_out("== MEDIUM, fastest speed ==")
	await _measure("fast-forward")
	city.clock.set_speed(0)
	_out("")
	_out("== Script cost per frame (ms, average of 60 calls) ==")
	for n in ["Pedestrians", "Traffic", "DayNight"]:
		var node := city.get_node_or_null(n)
		if node:
			var t := Time.get_ticks_usec()
			for i in 60:
				node._process(1.0 / 60.0)
			_out("  %-12s %.2f" % [n, (Time.get_ticks_usec() - t) / 60000.0])
	var t2 := Time.get_ticks_usec()
	for i in 20:
		hud.refresh()
	_out("  %-12s %.2f" % ["HUD refresh", (Time.get_ticks_usec() - t2) / 20000.0])
	city.sync_simulation = true
	var t3 := Time.get_ticks_usec()
	for i in 5:
		city._on_day(i)
	city.sync_simulation = false
	_out("  %-12s %.2f  (one simulated day, all of it; in play it is spread over 3 frames)" % ["Daily tick", (Time.get_ticks_usec() - t3) / 5000.0])
	Game.graphics_quality = saved_quality
	var path := ProjectSettings.globalize_path("res://benchmark_result.txt")
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f:
		f.store_string("\n".join(_lines) + "\n")
		f.close()
	print("BENCH saved ", path)
	get_tree().quit()


func _measure(label: String) -> void:
	var frames := 0
	var worst := 0.0
	var times: Array[float] = []
	var proc := 0.0
	var spikes := 0
	var spikes_day := 0
	var t_start := Time.get_ticks_usec()
	var last := t_start
	while Time.get_ticks_usec() - t_start < int(SECONDS_PER_VIEW * 1e6):
		await get_tree().process_frame
		var now := Time.get_ticks_usec()
		var dt := (now - last) / 1000.0
		last = now
		frames += 1
		times.append(dt)
		worst = maxf(worst, dt)
		if dt > 25.0:
			spikes += 1
			if Engine.get_process_frames() - city.last_day_frame <= 2:
				spikes_day += 1
		proc += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
	times.sort()
	var p99 := times[int(times.size() * 0.99) - 1] if times.size() > 2 else worst
	var secs := (Time.get_ticks_usec() - t_start) / 1e6
	var vp := get_viewport().get_viewport_rid()
	var info := func(kind: int) -> int:
		return RenderingServer.viewport_get_render_info(vp, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, kind)
	_out("  %-13s %5.0f fps   avg %5.1f ms   1%% worst %5.1f ms   max %5.1f ms   hitches>25ms %d (%d on day ticks)   draws %d   tris %dk" % [
		label, frames / secs, secs * 1000.0 / frames, p99, worst, spikes, spikes_day,
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME),
		info.call(RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME) / 1000])
