extends RefCounted
const Solar = preload("res://astronomy/solar_view.gd")
const RADIUS_KM := 1737.4
var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/lunar_orientation.json"))

func frame(stamp: float, latitude: float, longitude: float, height_m: float = 2.0) -> Dictionary:
	if not is_finite(stamp) or stamp < data.start_unix or stamp > data.end_unix:
		return {}
	if not is_finite(latitude) or not is_finite(longitude) or not is_finite(height_m) or absf(latitude) > 90 or absf(longitude) > 180 or height_m < 0 or height_m > 10000:
		return {}
	var interval: float = (stamp - data.start_unix) / data.step_seconds
	var index := mini(int(interval), data.quaternions_xyzw.size() - 2)
	var a: Array = data.quaternions_xyzw[index]
	var b: Array = data.quaternions_xyzw[index+1]
	var rotation := Basis(Quaternion(a[0], a[1], a[2], a[3]).normalized().slerp(Quaternion(b[0], b[1], b[2], b[3]).normalized(), interval-index))
	var lat := deg_to_rad(latitude)
	var lon := deg_to_rad(longitude)
	var up := Vector3(cos(lat)*cos(lon), cos(lat)*sin(lon), sin(lat))
	var east := Vector3(-sin(lon), cos(lon), 0)
	var north := up.cross(east)
	up = rotation * up
	east = rotation * east
	north = rotation * north
	var radius := RADIUS_KM + height_m / 1000.0
	return {"offset": [float(up.x)*radius, float(up.y)*radius, float(up.z)*radius],
		"up": Solar.scene([up.x,up.y,up.z]).normalized(),
		"east": Solar.scene([east.x,east.y,east.z]).normalized(),
		"north": Solar.scene([north.x,north.y,north.z]).normalized(),
		"horizon_sine": -sqrt(maxf(0.0, 1.0-pow(RADIUS_KM/radius, 2)))}

static func horizontal(direction: Vector3, local_frame: Dictionary) -> Vector2:
	var ray := direction.normalized()
	return Vector2(rad_to_deg(asin(clampf(ray.dot(local_frame.up), -1, 1))),
		fposmod(rad_to_deg(atan2(ray.dot(local_frame.east), ray.dot(local_frame.north))), 360))

static func disk_status(clearance_deg: float, radius_deg: float) -> String:
	if clearance_deg <= -radius_deg:
		return "全部遮挡"
	if clearance_deg < radius_deg:
		return "部分遮挡"
	return "地平线上方"

static func lit_fraction(to_sun: Vector3, to_observer: Vector3) -> float:
	return (1.0 + clampf(to_sun.normalized().dot(to_observer.normalized()), -1, 1)) * 0.5
