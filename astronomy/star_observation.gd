extends RefCounted
## J2000 catalog observation in parsecs. Keep the distance floor in sync with stars.gdshader.
const MIN_DISTANCE_PC := 0.000001

static func to_scene(values: Array) -> Vector3:
	return Vector3(values[1], values[2], values[0])

static func observe(star: Dictionary, observer: Vector3) -> Dictionary:
	var position := to_scene(star.position)
	var relative := position
	var magnitude: float = star.mag
	if star.distance_known:
		relative -= observer
		magnitude += 5.0 * log(maxf(relative.length(), MIN_DISTANCE_PC) / maxf(position.length(), MIN_DISTANCE_PC)) / log(10.0)
	return {"direction": relative.normalized(), "distance": relative.length(), "magnitude": magnitude}

static func pick(stars: Array, observer: Vector3, forward: Vector3, limit: float, horizon_up := Vector3.ZERO, horizon_sine := -1.0) -> Dictionary:
	var best := 0.999
	var selected: Dictionary = {}
	for star in stars:
		var observation := observe(star, observer)
		if observation.magnitude > limit:
			continue
		if observation.direction.dot(horizon_up) < horizon_sine:
			continue
		var alignment: float = observation.direction.dot(forward.normalized())
		if alignment > best:
			best = alignment
			selected = {"star": star, "observation": observation}
	return selected
