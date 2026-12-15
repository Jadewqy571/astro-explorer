extends SceneTree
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
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.simulation_clock.paused = true
	app.visit("Moon")
	check(app.camera.fov == 8 and app.tracking_button.button_pressed, "Moon preset zooms and tracks")
	check(app.local_speed == 10 and not app.captured, "Entry resets speed and releases mouse")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_UP
	wheel.pressed = true
	app._unhandled_input(wheel)
	check(app.camera.fov < 8 and app.local_speed == 10, "Wheel zooms without changing speed")
	app.zoom_slider.value = 2
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	app._unhandled_input(wheel)
	check(app.camera.fov > 2, "Can zoom out from minimum FOV")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	app._unhandled_input(mouse)
	check(not app.captured, "Left click does not trap pointer")
	mouse.button_index = MOUSE_BUTTON_RIGHT
	app._unhandled_input(mouse)
	check(app.captured, "Right press enters look mode")
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(20, 10)
	app._unhandled_input(motion)
	check(not app.tracking_button.button_pressed, "Manual look releases target lock")
	mouse.pressed = false
	app._input(mouse)
	check(not app.captured and Input.mouse_mode == Input.MOUSE_MODE_VISIBLE, "Right release restores pointer")
	app.reset_observation()
	app.simulation_clock.paused = false
	app.simulation_clock.advance(86400)
	app.simulation_clock.paused = true
	app._process(0)
	check(app.tracking_button.button_pressed and app.solar_renderer.bodies.Earth.position.normalized().dot(-app.camera.basis.z) > 0.9999, "Reset restores target tracking")
	app.speed_choice.select(2)
	app.speed_choice.item_selected.emit(2)
	check(app.local_speed == 1000, "Explicit speed selector works")
	app.visit("Earth")
	check(app.camera.fov == 2 and app.local_speed == 10, "Earth preset fits Moon and resets speed")
	app.visit("Stars")
	check(app.camera.fov == 70 and not app.tracking_button.button_pressed, "Star preset restores wide view")
	app._unhandled_input(mouse) # released button must not recapture
	check(not app.captured, "Released mouse cannot enter look mode")
	app.enter_surface()
	app._process(0)
	var before: Basis = app.camera.basis
	mouse.button_index = MOUSE_BUTTON_LEFT
	mouse.pressed = true
	app._unhandled_input(mouse)
	motion.relative = Vector2(1, 0)
	app._input(motion)
	check(app.camera.basis.is_equal_approx(before), "Click jitter ignored")
	motion.relative = Vector2(60, 10)
	app._input(motion)
	var after: Basis = app.camera.basis
	mouse.pressed = false
	app._input(mouse)
	app._input(motion)
	app._process(0)
	check(app.surface_mode and not before.is_equal_approx(after) and after.is_equal_approx(app.camera.basis), "Lunar drag persists and stops on release")
	print("Control regression failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
