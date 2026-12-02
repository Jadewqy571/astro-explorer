extends SceneTree
## Graphical smoke benchmark; never run headless to claim rendering performance.
var boot_usec := Time.get_ticks_usec()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Rendering benchmark requires a graphical display")
		quit(1)
		return
	Engine.max_fps = 60
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	root.size = Vector2i(1280, 720)
	var scene = load("res://main.tscn").instantiate()
	root.add_child(scene)
	current_scene = scene
	scene.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	scene.simulation_clock.paused = true
	await RenderingServer.frame_post_draw
	var first_frame_ms := (Time.get_ticks_usec() - boot_usec) / 1000.0
	var results: Array = []
	for mode in ["stars", "near_moon", "lunar_surface"]:
		if mode == "near_moon":
			scene.visit("Moon")
		elif mode == "lunar_surface":
			scene.longitude_input.value = 80
			scene.enter_surface()
			scene.look_surface("西")
		for i in range(120):
			await RenderingServer.frame_post_draw
		var intervals: Array[float] = []
		var process_sum := 0.0
		var last := Time.get_ticks_usec()
		for i in range(300):
			await RenderingServer.frame_post_draw
			var now := Time.get_ticks_usec()
			intervals.append((now - last) / 1000.0)
			last = now
			process_sum += Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0
		var total := 0.0
		for interval in intervals:
			total += interval
		intervals.sort()
		results.append({"scene": mode, "frames": 300, "mean_frame_ms": total / 300.0,
			"p95_frame_ms": intervals[284], "mean_fps": 300000.0 / total,
			"engine_process_ms": process_sum / 300.0,
			"godot_static_memory_bytes": Performance.get_monitor(Performance.MEMORY_STATIC)})
	print("BENCHMARK_JSON=" + JSON.stringify({"engine": Engine.get_version_info().string,
		"renderer": RenderingServer.get_current_rendering_method(),
		"adapter": RenderingServer.get_video_adapter_name(), "resolution": [1280,720],
		"fps_cap": 60, "vsync": "disabled", "warmup_frames": 120,
		"script_start_to_first_draw_ms": first_frame_ms, "results": results}))
	quit()
