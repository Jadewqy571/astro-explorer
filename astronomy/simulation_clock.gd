extends RefCounted
## POSIX seconds for UTC display/control. SPICE must perform UTC -> ET conversion later.
## This clock excludes leap-second labels and is not a TT/TDB ephemeris clock.
const MIN_UNIX_SECONDS := -2208988800.0 # 1900-01-01T00:00:00Z
const MAX_UNIX_SECONDS := 4133980799.0 # 2100-12-31T23:59:59Z
var unix_seconds: float = Time.get_unix_time_from_system()
var rate := 1.0
var paused := false

func advance(delta: float) -> void:
	if paused or not is_finite(delta) or delta < 0.0 or not is_finite(rate):
		return
	var step := delta * rate
	if not is_finite(step):
		return
	var candidate := unix_seconds + step
	unix_seconds = clampf(candidate, MIN_UNIX_SECONDS, MAX_UNIX_SECONDS)
	if (step > 0.0 and candidate >= MAX_UNIX_SECONDS) or (step < 0.0 and candidate <= MIN_UNIX_SECONDS):
		paused = true

func utc_text() -> String:
	return Time.get_datetime_string_from_unix_time(int(floor(unix_seconds))) + "Z"

func shift_day(direction: int) -> bool:
	if direction != -1 and direction != 1:
		return false
	var candidate := unix_seconds + direction * 86400.0
	if candidate < MIN_UNIX_SECONDS or candidate > MAX_UNIX_SECONDS:
		return false
	unix_seconds = candidate
	return true

func set_utc(text: String) -> bool:
	var pattern := RegEx.new()
	pattern.compile("^[0-9]{4}-[0-9]{2}-[0-9]{2}T[0-9]{2}:[0-9]{2}:[0-9]{2}Z$")
	if pattern.search(text) == null:
		return false
	var value := text.trim_suffix("Z")
	var parts := Time.get_datetime_dict_from_datetime_string(value, false)
	if parts.is_empty() or parts.year < 1900 or parts.year > 2100:
		return false
	if parts.month < 1 or parts.month > 12 or parts.hour > 23 or parts.minute > 59 or parts.second > 59:
		return false
	var days := [31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if parts.year % 4 == 0 and (parts.year % 100 != 0 or parts.year % 400 == 0):
		days[1] = 29
	if parts.day < 1 or parts.day > days[parts.month - 1]:
		return false
	var candidate := Time.get_unix_time_from_datetime_string(value)
	if Time.get_datetime_string_from_unix_time(candidate) != value:
		return false
	unix_seconds = float(candidate)
	return true
