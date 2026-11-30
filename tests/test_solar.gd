extends SceneTree
const Solar = preload("res://astronomy/solar_view.gd")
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
	app.simulation_clock.paused = true
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.visit("Moon")
	app._process(0.0)
	check(app.anchor == "Moon", "Moon entry")
	check(abs(Solar.scene(app.local_offset).length() - 2237.4) < 0.01, "Moon entry altitude 500 km")
	var earth: MeshInstance3D = app.solar_renderer.bodies.Earth
	check(earth.visible and earth.position.normalized().dot(-app.camera.basis.z) > 0.9999, "Earth centered from Moon entry")
	var ratio := earth.scale.x / earth.position.length()
	check(ratio > 0.014 and ratio < 0.020, "Earth angular radius near Moon")
	check(app.solar_renderer.bodies.Sun.visible, "Sun rendered")
	var initial := earth.position
	var initial_light: Vector3 = earth.material_override.get_shader_parameter("sun_direction")
	app.time_input.text = "2026-11-22T00:00:00Z"
	app.time_input.text_submitted.emit(app.time_input.text)
	app._process(0.0)
	check(earth.position.distance_to(initial) > 0.1, "Date changes body direction")
	check(initial_light.distance_to(earth.material_override.get_shader_parameter("sun_direction")) > 0.01, "Date changes solar illumination")
	app.pause_button.button_pressed = false
	app.simulation_clock.rate = 86400
	var stamp: float = app.simulation_clock.unix_seconds
	app._process(1.0)
	check(app.simulation_clock.unix_seconds == stamp + 86400, "Time acceleration through normal frame update")
	app.pause_button.button_pressed = true
	stamp = app.simulation_clock.unix_seconds
	app._process(1.0)
	check(app.simulation_clock.unix_seconds == stamp, "Pause control stops time")
	app.visit("Earth")
	app._process(0.0)
	check(abs(Solar.scene(app.local_offset).length() - 6871.0) < 0.01, "Earth entry altitude 500 km")
	check(app.solar_renderer.bodies.Moon.position.normalized().dot(-app.camera.basis.z) > 0.9999, "Moon centered from Earth entry")
	app.local_offset = [0.0, 0.0, 0.0]
	app._process(0.0)
	check(Solar.scene(app.local_offset).length() >= 6380.9, "Observer prevented from entering surface")
	app.simulation_clock.set_utc("2025-01-01T00:00:00Z")
	app._process(0.0)
	for body in app.solar_renderer.bodies.values():
		check(not body.visible, "Out-of-coverage body hidden")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app._process(0.0)
	check(earth.visible, "Coverage recovery")
	app.visit("Stars")
	check(app.anchor.is_empty() and app.observer == Vector3.ZERO, "Star navigation restored")
	var geometry := Solar.geometry([100000000.0, 0.0, 0.0], [99990000.0, 0.0, 0.0], 1000.0)
	check(abs(geometry.angular_degrees - 11.47834095) < 0.00001, "Angular diameter analytic reference")
	check(geometry.direction == Vector3.BACK, "Coordinate basis mapping")
	print("Solar integration failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
