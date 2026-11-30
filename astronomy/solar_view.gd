extends RefCounted
const PC_KM := 30856775814913.67
const RADII := {"Sun": 695700.0, "Earth": 6371.0, "Moon": 1737.4}

static func add(a: Array, b: Array) -> Array:
	return [a[0]+b[0], a[1]+b[1], a[2]+b[2]]

static func subtract(a: Array, b: Array) -> Array:
	return [a[0]-b[0], a[1]-b[1], a[2]-b[2]]

static func scene(a: Array) -> Vector3:
	return Vector3(a[1], a[2], a[0])

static func positions(ephemeris: RefCounted, stamp: float) -> Dictionary:
	var earth: Array = ephemeris.position("earth_sun", stamp)
	if earth.is_empty():
		return {}
	return {"Sun": [0.0, 0.0, 0.0], "Earth": earth, "Moon": add(earth, ephemeris.position("moon_earth", stamp))}

static func geometry(center: Array, observer: Array, radius: float) -> Dictionary:
	# Subtract in double precision before converting to the render vector.
	var relative := scene(subtract(center, observer))
	var distance := relative.length()
	if distance <= radius:
		return {}
	return {"direction": relative / distance, "distance": distance,
		"ratio": radius / distance, "angular_degrees": rad_to_deg(2.0 * asin(radius / distance))}
