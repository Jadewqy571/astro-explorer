extends SceneTree
const Store = preload("res://astronomy/bookmark_store.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	var path := "user://test_bookmark_%d.json" % Time.get_ticks_usec()
	app.bookmark_path = path
	app.simulation_clock.set_utc("2026-11-15T12:34:56Z")
	app.simulation_clock.paused = true
	app.latitude_input.value = 12.3
	app.longitude_input.value = 45.6
	app.enter_surface()
	app.look_surface("西")
	app.zoom_slider.value = 23.4
	app._process(0)
	var before: Dictionary = app.capture_bookmark("测试月面")
	var old_basis: Basis = app.camera.basis
	app.bookmark_name.text = "测试月面"
	app.save_bookmark()
	if not Store.valid(before):
		quit(1)
		return
	check(Store.read_file(path).ok and Store.read_file(path).items.size() == 1, "Bookmark persisted")
	app.visit("Stars")
	app.simulation_clock.set_utc("2026-12-01T00:00:00Z")
	app.reload_bookmarks()
	app.bookmark_list.select(0)
	app.restore_selected_bookmark()
	check(app.surface_mode and app.latitude == 12.3 and app.longitude == 45.6, "Reload restores surface location")
	check(app.simulation_clock.unix_seconds == before.stamp and app.simulation_clock.paused and is_equal_approx(app.camera.fov,23.4), "Restore timestamp pause and FOV")
	check(app.camera.basis.is_equal_approx(old_basis), "Restored camera matches original")
	app.search_target("地球")
	var tracked: Dictionary = app.capture_bookmark("地球")
	app.visit("Stars")
	check(app.restore_bookmark(tracked) and app.selected_target.name == "Earth" and app.tracking_button.button_pressed, "Target tracking restored")
	var invalid: Dictionary = before.duplicate(true)
	invalid.rotation = [0,0,0,0]
	check(not app.restore_bookmark(invalid) and app.selected_target.name == "Earth", "Invalid bookmark leaves live state intact")
	var extreme: Dictionary = before.duplicate(true)
	extreme.observer = [1e300,0,0]
	check(not Store.valid(extreme), "Reject coordinates that overflow render vectors")
	check(Store.write_file(path,[before,tracked]) == OK and Store.read_file(path).items.size() == 2, "Subsequent write preserves all observations")
	check(Store.write_file(path,[invalid]) == ERR_INVALID_DATA and Store.read_file(path).items.size() == 2, "Reject invalid save without losing data")
	DirAccess.remove_absolute(path)
	check(Store.read_file(path).ok and Store.read_file(path).items.size() == 1, "Interrupted replacement recovers backup")
	var corrupt := FileAccess.open(path,FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	check(Store.write_file(path,[before]) == ERR_FILE_CORRUPT and FileAccess.get_file_as_string(path) == "broken", "Corrupt file preserved")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path+suffix):
			DirAccess.remove_absolute(path+suffix)
	print("Bookmark failures: ", failures)
	if "--capture-bookmark" in OS.get_cmdline_user_args():
		app.restore_bookmark(before)
		app.tabs.current_tab = 2
		await RenderingServer.frame_post_draw
		app.get_viewport().get_texture().get_image().save_png("user://bookmarks_preview.png")
	app.queue_free()
	quit(1 if failures else 0)
