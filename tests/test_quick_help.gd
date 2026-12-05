extends SceneTree
const Help = preload("res://ui/quick_help.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var path := "user://test_help_%d.cfg" % Time.get_ticks_usec()
	var app = load("res://main.tscn").instantiate()
	app.onboarding_path = path
	root.add_child(app)
	check(app.tabs.current_tab == app.help_tab.get_index(), "First launch shows help")
	check(not FileAccess.file_exists(path), "Opening help does not write preferences")
	var panel = app.help_tab.get_child(0)
	check(Help.coverage_text(app.ephemeris.data.start_unix, app.ephemeris.data.end_unix) in panel.get_child(0).text, "Help displays loaded cache bounds")
	check(Help.coverage_text(0, 86400) == "1970-01-01 00:00:00 至 1970-01-02 00:00:00 UTC", "Coverage formatting uses supplied timestamps, not hardcoded dates")
	for index in range(3):
		panel.get_child(index + 1).pressed.emit()
		check(app.tabs.current_tab == index, "Help links open correct tab")
	var before: float = app.simulation_clock.unix_seconds
	app.captured = true
	var key := InputEventKey.new()
	key.keycode = KEY_F1
	key.pressed = true
	app._input(key)
	check(app.tabs.current_tab == app.help_tab.get_index() and not app.captured, "F1 opens help and releases mouse")
	check(app.simulation_clock.unix_seconds == before and not app.surface_mode, "Help navigation preserves observation")
	app.help_tab.find_child("Acknowledge", true, false).pressed.emit()
	check(not Help.should_open(path) and app.tabs.current_tab == 0, "Acknowledgement persists and opens controls")
	app.free()
	var reopened = load("res://main.tscn").instantiate()
	reopened.onboarding_path = path
	root.add_child(reopened)
	check(reopened.tabs.current_tab == 0, "Next launch respects preference")
	reopened._input(key)
	check(reopened.tabs.current_tab == reopened.help_tab.get_index(), "Help remains accessible after acknowledgement")
	check(Help.acknowledge("user://missing_help_directory/settings.cfg") != OK, "Write error is surfaced")
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string("[help]\nacknowledged=\"unexpected\"\n")
	file.close()
	check(Help.should_open(path), "Unexpected preference value falls back to help")
	DirAccess.remove_absolute(path)
	if "--capture-help" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://help_preview.png")
	print("Quick help failures: ", failures)
	quit(failures)
