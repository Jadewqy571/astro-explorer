extends SceneTree
var app
func press(code: Key) -> void:
	var key := InputEventKey.new()
	key.keycode = code
	key.pressed = true
	app._input(key)
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.start_lunar_demo()
	app.grid_toggle.button_pressed = true
	press(KEY_F10)
	app._process(0)
	if app.interface_layer.visible or not app.ground.visible or app.ground.material.get_shader_parameter("grid_enabled"):
		quit(1)
		return
	press(KEY_ESCAPE)
	if not app.interface_layer.visible:
		quit(1)
		return
	if "--photo" in OS.get_cmdline_user_args():
		app.photo_dir = "user://photo_test"
		press(KEY_F12)
		await process_frame
		await process_frame
		await process_frame
		var base: String = app.photo_result
		if base.is_empty() or not app.interface_layer.visible or not FileAccess.file_exists(base+".png"):
			quit(1)
			return
		var data = JSON.parse_string(FileAccess.get_file_as_string(base+".json"))
		print(ProjectSettings.globalize_path(base))
		if data.utc != "2026-11-15T00:00:00Z" or data.lon != 80 or data.target_name != "Earth":
			quit(1)
			return
	quit(0)
