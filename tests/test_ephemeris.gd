extends SceneTree
const Ephemeris = preload("res://astronomy/ephemeris.gd")
var failures := 0

func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1

func _init() -> void:
	var ephemeris = Ephemeris.new()
	for key in ["earth_sun", "moon_earth"]:
		var reference: Array = ephemeris.data.reference[key]
		var actual: Array = ephemeris.position(key, ephemeris.data.start_unix + 1234)
		var error := 0.0
		for axis in range(3):
			error += pow(actual[axis] - reference[axis], 2)
		check(sqrt(error) < 0.01, key + " interpolation agrees with SPICE within 10 m")
		for stamp in [ephemeris.data.start_unix, ephemeris.data.end_unix]:
			check(ephemeris.position(key, stamp).size() == 3, "Endpoints supported")
		for stamp in [ephemeris.data.start_unix - 1, ephemeris.data.end_unix + 1, NAN]:
			check(ephemeris.position(key, stamp).is_empty(), "Unsupported time rejected")
	print("Ephemeris regression failures: ", failures)
	quit(1 if failures else 0)
