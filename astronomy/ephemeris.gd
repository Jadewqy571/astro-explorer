extends RefCounted
## Bounded geometric J2000 states. Use scalar doubles until rendering conversion.
var data: Dictionary

func _init() -> void:
	data = JSON.parse_string(FileAccess.get_file_as_string("res://data/ephemeris.json"))

func position(key: String, unix_seconds: float) -> Array:
	if not is_finite(unix_seconds) or unix_seconds < data.start_unix or unix_seconds > data.end_unix:
		return []
	var samples: Array = data.states[key]
	var interval: float = (unix_seconds - data.start_unix) / data.step_seconds
	var index := mini(int(floor(interval)), samples.size() - 2)
	var u := interval - index
	var a: Array = samples[index]
	var b: Array = samples[index + 1]
	var result: Array = []
	for axis in range(3):
		result.append((2*u*u*u-3*u*u+1)*a[axis] + (u*u*u-2*u*u+u)*data.step_seconds*a[axis+3] + (-2*u*u*u+3*u*u)*b[axis] + (u*u*u-u*u)*data.step_seconds*b[axis+3])
	return result

func distance_km(vector: Array) -> float:
	return sqrt(vector[0]*vector[0] + vector[1]*vector[1] + vector[2]*vector[2])
