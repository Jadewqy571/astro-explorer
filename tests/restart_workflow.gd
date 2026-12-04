extends SceneTree
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2 or args[0] not in ["save", "restore"]:
		push_error("Requires save/restore and isolated bookmark path")
		quit(1)
		return
	var app = load("res://main.tscn").instantiate()
	app.bookmark_path = args[1]
	app.onboarding_path = args[1] + ".cfg"
	root.add_child(app)
	app.simulation_clock.paused = true
	if args[0] == "save":
		check(app.tabs.current_tab == app.help_tab.get_index(), "Fresh launch opens guide")
		app.simulation_clock.set_utc("2026-11-15T12:34:56Z")
		app.latitude_input.value = 12.3
		app.longitude_input.value = 80
		app.height_input.value = 2
		app.enter_surface()
		app.search_target("地球")
		app.shift_observation_day(1)
		app._process(0)
		check(app.tracking_applied, "Earth tracking after date change")
		app.zoom_slider.value = 23.4
		app.bookmark_name.text = "跨进程月面观测"
		app.save_bookmark()
		check(app.bookmarks.size() == 1, "Workflow saved bookmark")
		app.help_tab.find_child("Acknowledge", true, false).pressed.emit()
	else:
		check(not app.surface_mode and app.selected_target.is_empty(), "New process starts without previous live state")
		check(app.tabs.current_tab == 0, "Guide preference survives restart")
		check(app.bookmarks.size() == 1, "New process loads bookmark")
		if app.bookmarks.size() == 1:
			app.bookmark_list.select(0)
			app.restore_selected_bookmark()
			app._process(0)
			check(app.surface_mode and app.latitude == 12.3 and app.longitude == 80 and app.height_m == 2, "Surface location restored")
			check(app.simulation_clock.utc_text() == "2026-11-16T12:34:56Z" and app.simulation_clock.paused, "Date and pause restored")
			check(is_equal_approx(app.camera.fov, 23.4), "View field restored")
			check(app.selected_target.get("name") == "Earth" and app.tracking_applied, "Earth tracking restored")
			var q: Array = app.bookmarks[0].rotation
			check(app.surface_rotation.is_equal_approx(Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())), "Local camera orientation restored")
	print("Restart workflow ", args[0], " failures: ", failures)
	quit(failures)
