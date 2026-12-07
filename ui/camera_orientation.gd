extends RefCounted
## Choose a non-collinear up vector for a nonzero look direction.
static func safe_up(direction: Vector3, preferred: Vector3) -> Vector3:
	var forward := direction.normalized()
	var up := preferred.normalized()
	if not up.is_zero_approx() and absf(forward.dot(up)) < 0.999:
		return up
	# The least aligned Cartesian axis remains safe even at lunar poles/zenith.
	var fallback := Vector3.RIGHT
	for axis in [Vector3.UP, Vector3.BACK]:
		if absf(forward.dot(axis)) < absf(forward.dot(fallback)):
			fallback = axis
	return fallback
