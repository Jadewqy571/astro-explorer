extends SceneTree
const Observation = preload("res://astronomy/star_observation.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _init() -> void:
	var faint := {"position": [-10.0, 0.0, 0.0], "mag": 8.0, "distance_known": true}
	var bright := {"position": [-10.0, 0.1, 0.0], "mag": 4.0, "distance_known": true}
	var picked := Observation.pick([faint, bright], Vector3.ZERO, Vector3.FORWARD, 6.5)
	check(not picked.is_empty() and picked.star == bright, "Hidden star must not mask visible neighbor")
	check(Observation.pick([faint], Vector3.ZERO, Vector3.FORWARD, 6.5).is_empty(), "Hidden star must not be selected")
	check(not Observation.pick([faint], Vector3(0, 0, -9), Vector3.FORWARD, 6.5).is_empty(), "Approaching star must update apparent magnitude")
	check(is_equal_approx(Observation.observe(faint, Vector3(0, 0, -9)).magnitude, 3.0), "Tenfold approach must brighten by five magnitudes")
	check(not Observation.pick([faint], Vector3.ZERO, Vector3.FORWARD, 8.0).is_empty(), "Magnitude threshold must be inclusive")
	check(Observation.pick([bright], Vector3.ZERO, Vector3.BACK, 6.5).is_empty(), "Behind-camera star must be excluded")
	faint.distance_known = false
	check(is_equal_approx(Observation.observe(faint, Vector3(0, 0, -9)).magnitude, 8.0), "Unknown distance must retain catalog magnitude")
	check(Observation.observe(faint, Vector3.ONE).direction == Vector3.FORWARD, "Unknown distance must retain direction")
	print("Observation regression checks: 8, failures: ", failures)
	quit(1 if failures else 0)
