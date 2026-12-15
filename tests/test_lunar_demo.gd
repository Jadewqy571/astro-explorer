extends SceneTree
const Lunar = preload("res://astronomy/lunar_surface.gd")
var failures := 0
func check(ok: bool, message: String) -> void:
	if not ok:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.tabs.current_tab = 1
	app.simulation_clock.set_utc("2028-01-02T00:00:00Z")
	app.lunar_demo.pressed.emit()
	check(app.ground.visible and app.tracking_applied and app.selected_target.get("name") == "Earth", "Demo restores a valid tracked Earth")
	check(app.longitude == 80 and app.simulation_clock.paused and "亮面占比" in app.surface_info.text, "Demo site and phase")
	check(Lunar.disk_status(-1,1) == "全部遮挡" and Lunar.disk_status(-0.2,1) == "部分遮挡" and Lunar.disk_status(1,1) == "地平线上方", "Disk limb crossings")
	for axis in [Vector3.UP, Vector3.DOWN, Vector3.RIGHT]:
		check(Lunar.lit_fraction(Vector3.UP, axis) == (1.0 if axis == Vector3.UP else (0.0 if axis == Vector3.DOWN else 0.5)), "Full, new and quarter phase")
	app.hour_buttons[0].pressed.emit()
	check(app.time_input.text == "2026-11-14T23:00:00Z" and app.tracking_applied, "Previous hour crosses midnight")
	app.hour_buttons[1].pressed.emit()
	check(app.time_input.text == "2026-11-15T00:00:00Z" and app.simulation_clock.paused, "Round trip remains paused")
	check(not app.grid_toggle.button_pressed, "Grid starts disabled")
	app.grid_toggle.button_pressed = true
	app.zoom_slider.value = 70
	app._process(0)
	check(app.ground.material.get_shader_parameter("grid_enabled") and app.tracking_applied, "Grid preserves tracking")
	if "--preview" in OS.get_cmdline_user_args():
		await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://demo_preview.png")
	app.simulation_clock.set_utc("1900-01-01T00:00:00Z")
	app.hour_buttons[0].pressed.emit()
	check(app.simulation_clock.utc_text() == "1900-01-01T00:00:00Z", "Reject lower boundary")
	quit(failures)
