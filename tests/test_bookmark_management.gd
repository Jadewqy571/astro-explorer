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
	var path := "user://test_manage_%d.json" % Time.get_ticks_usec()
	app.bookmark_path = path
	root.add_child(app)
	app.simulation_clock.paused = true
	app.bookmark_name.text = "Alpha"
	app.save_bookmark()
	app.bookmark_name.text = " alpha "
	app.save_bookmark()
	check(Store.read_file(path).items.size() == 1, "Duplicate save rejected ignoring case and whitespace")
	app.bookmark_name.text = "Beta"
	app.save_bookmark()
	app.bookmark_list.select(0)
	app.bookmark_name.text = "Beta"
	app.rename_selected_bookmark()
	check(Store.read_file(path).items[0].name == "Alpha", "Duplicate rename rejected")
	app.bookmark_name.text = "  "
	app.rename_selected_bookmark()
	check(Store.read_file(path).items[0].name == "Alpha", "Empty rename rejected")
	app.bookmark_name.text = "New Alpha"
	app.rename_selected_bookmark()
	check(Store.read_file(path).items[0].name == "New Alpha", "Rename persists")
	var before: Dictionary = app.capture_bookmark("state")
	app.request_delete_bookmark()
	check(app.bookmark_delete_dialog.visible and Store.read_file(path).items.size() == 2, "Delete requires confirmation")
	app.bookmark_delete_dialog.canceled.emit()
	app.bookmark_delete_dialog.hide()
	app.confirm_delete_bookmark()
	check(Store.read_file(path).items.size() == 2, "Cancel prevents deletion")
	app.request_delete_bookmark()
	var other: Array = Store.read_file(path).items
	other.append(app.capture_bookmark("External"))
	Store.write_file(path, other)
	app.confirm_delete_bookmark()
	app.bookmark_delete_dialog.hide()
	check(Store.read_file(path).items.size() == 3 and "重新选择" in app.bookmark_message.text, "Changed file cancels stale deletion")
	app.bookmark_list.select(0)
	app.request_delete_bookmark()
	app.bookmark_delete_dialog.confirmed.emit()
	app.bookmark_delete_dialog.hide()
	check(Store.read_file(path).items.size() == 2 and Store.read_file(path).items[0].name == "Beta", "Confirmed deletion removes only selected record")
	check(app.capture_bookmark("state") == before, "Management does not change observation")
	app.reload_bookmarks()
	app.bookmark_list.select(0)
	other = Store.read_file(path).items
	other[0].name = "Externally renamed"
	Store.write_file(path, other)
	app.bookmark_name.text = "Stale rename"
	app.rename_selected_bookmark()
	check(Store.read_file(path).items[0].name == "Externally renamed", "Stale rename preserves external change")
	var legacy: Array = Store.read_file(path).items
	legacy[1].name = legacy[0].name
	Store.write_file(path, legacy)
	app.reload_bookmarks()
	app.bookmark_list.select(1)
	app.bookmark_name.text = "Unique"
	app.rename_selected_bookmark()
	check(Store.read_file(path).items[1].name == "Unique", "Existing version 1 duplicate names remain manageable")
	var live: Dictionary = app.capture_bookmark("unchanged")
	var external: Array = Store.read_file(path).items
	external[1].fov = 30
	Store.write_file(path, external)
	app.restore_selected_bookmark()
	check(app.capture_bookmark("unchanged") == live and "重新选择" in app.bookmark_message.text, "Stale restore refreshes without changing observation")
	app.bookmark_list.select(1)
	app.restore_selected_bookmark()
	check(app.camera.fov == 30, "Reselection restores updated record")
	var saved_text := FileAccess.get_file_as_string(path)
	DirAccess.make_dir_absolute(path + ".tmp")
	check(Store.edit_file(path, app.bookmarks, 0, "Fail write", false) != OK, "Write failure returned")
	check(FileAccess.get_file_as_string(path) == saved_text, "Write failure preserves original file")
	DirAccess.remove_absolute(path + ".tmp")
	var corrupt := FileAccess.open(path, FileAccess.WRITE)
	corrupt.store_string("broken")
	corrupt.close()
	app.bookmark_list.select(0)
	live = app.capture_bookmark("unchanged")
	app.restore_selected_bookmark()
	check(app.capture_bookmark("unchanged") == live and "无法读取" in app.bookmark_message.text, "Corrupt file blocks restore without changing observation")
	check(Store.edit_file(path, app.bookmarks, 0, "", true) == ERR_FILE_CORRUPT and FileAccess.get_file_as_string(path) == "broken", "Corrupt file preserved")
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)
	print("Bookmark management failures: ", failures)
	quit(failures)
