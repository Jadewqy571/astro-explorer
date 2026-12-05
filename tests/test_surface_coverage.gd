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
	app.simulation_clock.paused = true
	app.enter_surface()
	app.search_target("地球")
	app._process(0)
	var saved: Dictionary = app.capture_bookmark("coverage")
	var end: float = app.lunar_surface.data.end_unix
	app.lunar_surface.data.end_unix = app.simulation_clock.unix_seconds - 1
	app._process(0)
	check(app.surface_frame.is_empty() and not app.ground.visible and not app.tracking_applied, "Missing attitude pauses surface and tracking")
	check("姿态无效" in app.observation_status.text, "Attitude failure is visible")
	var before: Dictionary = app.capture_bookmark("coverage")
	check(not app.restore_bookmark(saved) and app.capture_bookmark("coverage") == before, "Invalid attitude bookmark leaves state unchanged")
	app.inspect_star()
	check("查询暂停" in app.details.text, "No stale surface star inspection")
	app.lunar_surface.data.end_unix = end
	app._process(0)
	check(not app.surface_frame.is_empty() and app.ground.visible and app.tracking_applied, "Restoring attitude resumes view and target")
	app.visit("Stars")
	app.ephemeris.data.end_unix = app.simulation_clock.unix_seconds - 1
	app.enter_surface()
	check(not app.surface_mode and "位置星历" in app.surface_info.text, "Surface entry requires position data too")
	print("Surface coverage failures: ", failures)
	quit(failures)
