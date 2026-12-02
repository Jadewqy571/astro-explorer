extends RefCounted
const VERSION := 1

static func finite_array(value: Variant, count: int) -> bool:
	if not value is Array or value.size() != count:
		return false
	for number in value:
		if not (number is float or number is int) or not is_finite(float(number)):
			return false
	return true

static func valid(item: Variant) -> bool:
	if not item is Dictionary:
		return false
	for key in ["name", "anchor", "target_kind", "target_name"]:
		if not item.get(key) is String:
			return false
	if item.name.strip_edges().is_empty() or item.name.length() > 80 or item.anchor not in ["", "Earth", "Moon"]:
		return false
	for key in ["stamp", "rate", "fov", "limit", "speed", "local_speed", "lat", "lon", "height", "target_id"]:
		var value: Variant = item.get(key)
		if not (value is float or value is int) or not is_finite(float(value)):
			return false
	for key in ["paused", "tracking", "surface"]:
		if not item.get(key) is bool:
			return false
	if item.stamp < -2208988800.0 or item.stamp > 4133980799.0 or float(item.rate) not in [1.0,60.0,3600.0,86400.0] or item.fov < 2 or item.fov > 90 or item.limit < 0 or item.limit > 14:
		return false
	if absf(item.lat) > 90 or absf(item.lon) > 180 or item.height < 0 or item.height > 10000 or item.speed <= 0 or item.local_speed <= 0:
		return false
	if item.surface and item.anchor != "Moon":
		return false
	if not finite_array(item.get("observer"), 3) or not finite_array(item.get("offset"), 3) or not finite_array(item.get("rotation"), 4):
		return false
	for component in item.observer:
		if absf(component) > 1e10:
			return false
	for component in item.offset:
		if absf(component) > 1e15:
			return false
	var q: Array = item.rotation
	var norm: float = q[0]*q[0]+q[1]*q[1]+q[2]*q[2]+q[3]*q[3]
	return absf(norm-1) < 0.001 and item.target_kind in ["", "star", "body"] and (item.target_kind != "body" or item.target_name in ["Earth","Moon","Sun"])

static func read_file(path: String) -> Dictionary:
	var source := path
	if not FileAccess.file_exists(source) and FileAccess.file_exists(path + ".bak"):
		source = path + ".bak"
	if not FileAccess.file_exists(source):
		return {"ok": true, "items": []}
	var parser := JSON.new()
	if parser.parse(FileAccess.get_file_as_string(source)) != OK:
		return {"ok": false, "items": []}
	var parsed: Variant = parser.data
	if not parsed is Dictionary or parsed.get("version") != VERSION or not parsed.get("items") is Array:
		return {"ok": false, "items": []}
	for item in parsed.items:
		if not valid(item):
			return {"ok": false, "items": []}
	return {"ok": true, "items": parsed.items}

static func write_file(path: String, items: Array) -> Error:
	for item in items:
		if not valid(item):
			return ERR_INVALID_DATA
	if not read_file(path).ok:
		return ERR_FILE_CORRUPT
	var file := FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify({"version": VERSION, "items": items}))
	file.flush()
	var error := file.get_error()
	file.close()
	if error != OK:
		return error
	if FileAccess.file_exists(path):
		if FileAccess.file_exists(path + ".bak"):
			error = DirAccess.remove_absolute(path + ".bak")
			if error != OK:
				return error
		error = DirAccess.rename_absolute(path, path + ".bak")
		if error != OK:
			return error
	return DirAccess.rename_absolute(path + ".tmp", path)
