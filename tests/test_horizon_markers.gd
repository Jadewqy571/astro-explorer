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
	await process_frame
	for index in range(4):
		app.look_surface(["北", "东", "南", "西"][index])
		app._process(0)
		var label: Label = app.horizon_markers.labels[index]
		check(label.visible, "Facing cardinal direction shows correct label")
		check(absf(label.position.x + label.size.x/2 - root.get_visible_rect().size.x/2) < 2, "Direction projects to horizontal center")
		check(not app.horizon_markers.labels[(index+2)%4].visible, "Opposite direction hidden")
	app.show_directions.button_pressed = false
	app._process(0)
	for label in app.horizon_markers.labels:
		check(not label.visible, "Toggle hides all markers")
	app.show_directions.button_pressed = true
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app._process(0)
	for label in app.horizon_markers.labels:
		check(not label.visible, "Invalid date hides markers")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app._process(0)
	check(app.horizon_markers.labels[3].visible, "Valid date restores markers")
	if "--capture-directions" in OS.get_cmdline_user_args():
		app.tabs.current_tab = 1
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://directions_preview.png")
	app.visit("Stars")
	app._process(0)
	for label in app.horizon_markers.labels:
		check(not label.visible, "Leaving surface hides markers")
	print("Horizon marker failures: ", failures)
	quit(failures)
