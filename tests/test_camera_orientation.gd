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
	print("Camera orientation failures: ", failures)
	quit(failures)
