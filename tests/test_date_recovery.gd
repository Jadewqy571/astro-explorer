extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.enter_surface()
	app.search_target("地球")
	app.simulation_clock.rate = 3600
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app.lunar_surface.data.end_unix -= 86400
	app.recover_date_button.pressed.emit()
	check(app.simulation_clock.unix_seconds == app.lunar_surface.data.end_unix, "Recovery respects tighter attitude end")
	check(app.simulation_clock.paused and app.simulation_clock.rate == 3600, "Recovery pauses without changing rate")
	check(app.tracking_applied and app.ground.visible, "Recovery resumes valid surface and target")
	check(app.time_input.text == app.simulation_clock.utc_text(), "Input synchronized")
	app.simulation_clock.set_utc("2020-01-01T00:00:00Z")
	app.recover_date_button.pressed.emit()
	check(app.simulation_clock.unix_seconds == app.ephemeris.data.start_unix, "Recovery before range uses start")
	var before: Dictionary = app.capture_bookmark("unchanged")
	app.lunar_surface.data.end_unix = app.ephemeris.data.start_unix - 1
	app.recover_date_button.pressed.emit()
	check(app.capture_bookmark("unchanged") == before and "没有共同" in app.time_message.text, "Disjoint ranges leave state unchanged")
	app.visit("Stars")
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app.recover_date_button.pressed.emit()
	check(app.simulation_clock.unix_seconds == app.ephemeris.data.end_unix, "Non-surface mode uses position range only")
	app.simulation_clock.set_utc("2026-11-15T12:34:56Z")
	var stamp: float = app.simulation_clock.unix_seconds
	app.recover_date_button.pressed.emit()
	check(app.simulation_clock.unix_seconds == stamp, "Already valid date stays unchanged")
	var original_start: float = app.ephemeris.data.start_unix
	var original_end: float = app.ephemeris.data.end_unix
	app.simulation_clock.paused = false
	before = app.capture_bookmark("unchanged")
	app.ephemeris.data.start_unix = 4133980800.0
	app.ephemeris.data.end_unix = 4134067200.0
	app.recover_date_button.pressed.emit()
	check(app.capture_bookmark("unchanged") == before and "1900–2100" in app.time_message.text, "Future-only cache cannot escape clock bounds or change pause")
	app.ephemeris.data.start_unix = -2209161600.0
	app.ephemeris.data.end_unix = -2209075200.0
	app.recover_date_button.pressed.emit()
	check(app.capture_bookmark("unchanged") == before, "Past-only cache cannot escape clock bounds")
	app.ephemeris.data.start_unix = original_start
	app.ephemeris.data.end_unix = original_end
	app.recover_date_button.pressed.emit()
	check(app.simulation_clock.unix_seconds == stamp and app.simulation_clock.paused, "Valid cache recovery still works after rejection")
	print("Date recovery failures: ", failures)
	if "--capture-recovery" in OS.get_cmdline_user_args():
		app.tabs.current_tab = 0
		await process_frame
		app.tabs.get_child(0).ensure_control_visible(app.recover_date_button)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://recovery_preview.png")
	quit(failures)
