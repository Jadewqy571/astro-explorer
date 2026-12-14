extends SceneTree
const Orientation = preload("res://ui/camera_orientation.gd")
var failures := 0
func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var camera := Camera3D.new()
	root.add_child(camera)
	for direction in [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.FORWARD, Vector3.BACK, Vector3(1, 0.0001, 0).normalized(), Vector3(1,2,3).normalized()]:
		for preferred in [direction, -direction, Vector3.ZERO, Vector3.UP]:
			var up := Orientation.safe_up(direction, preferred)
			check(absf(direction.dot(up)) < 0.999, "Fallback cannot be collinear")
			camera.look_at(direction, up)
			check(camera.basis.is_finite() and absf(camera.basis.determinant()-1) < 0.00001, "Camera basis remains a proper rotation")
			check((-camera.basis.z).is_equal_approx(direction), "Camera still aims at target")
	check(Orientation.safe_up(Vector3.FORWARD, Vector3.UP) == Vector3.UP, "Normal viewing preserves preferred up")
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.simulation_clock.paused = true
	app.visit("Earth")
	var solar = load("res://astronomy/solar_view.gd")
	var positions: Dictionary = solar.positions(app.ephemeris, app.simulation_clock.unix_seconds)
	# Place observer 10,000 km below the Moon along scene UP (J2000 Z).
	app.local_offset = solar.subtract(solar.subtract(positions.Moon, [0.0,0.0,10000.0]), positions.Earth)
	app._process(0)
	check(app.tracking_applied and app.camera.basis.is_finite(), "Implicit Moon tracking remains valid at pole direction")
	check((-app.camera.basis.z).dot(Vector3.UP) > 0.99999, "Implicit tracking points up without degeneracy")
	print("Camera orientation failures: ", failures)
	quit(failures)
