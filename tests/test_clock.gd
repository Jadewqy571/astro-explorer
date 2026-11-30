extends SceneTree
const Clock = preload("res://astronomy/simulation_clock.gd")
var failures := 0

func check(value: bool, message: String) -> void:
	if not value:
		push_error(message)
		failures += 1

func _init() -> void:
	var clock = Clock.new()
	check(clock.set_utc("1970-01-01T00:00:00Z") and clock.unix_seconds == 0, "Unix epoch")
	check(clock.set_utc("2000-02-28T23:59:59Z"), "Valid leap year")
	clock.advance(1)
	check(clock.utc_text() == "2000-02-29T00:00:00Z", "Leap day rollover")
	clock.paused = true
	clock.advance(100)
	check(clock.utc_text() == "2000-02-29T00:00:00Z", "Pause")
	clock.paused = false
	clock.rate = 86400
	clock.advance(1)
	check(clock.utc_text() == "2000-03-01T00:00:00Z", "Time multiplier")
	var before: float = clock.unix_seconds
	for invalid in ["1900-02-29T00:00:00Z", "2025-02-29T00:00:00Z", "2026-04-31T00:00:00Z", "2026-13-01T00:00:00Z", "2026-01-01T24:00:00Z", "2026-01-01T00:00:60Z", "2026-01-01T00:00:00", "garbage"]:
		check(not clock.set_utc(invalid) and clock.unix_seconds == before, "Reject invalid date without mutation: " + invalid)
	clock.advance(-1)
	check(clock.unix_seconds == before, "Reject negative frame delta")
	check(clock.set_utc("1969-12-31T23:59:59Z") and clock.unix_seconds == -1, "Pre-Unix epoch")
	clock.rate = 1
	clock.advance(0.25)
	check(clock.utc_text() == "1969-12-31T23:59:59Z", "Negative fractional seconds floor")
	check(clock.set_utc("2100-12-31T23:59:58Z"), "Upper boundary setup")
	clock.rate = 86400
	clock.advance(1)
	check(clock.utc_text() == "2100-12-31T23:59:59Z" and clock.paused, "Overshoot clamps and pauses at upper boundary")
	clock.advance(1)
	check(clock.utc_text() == "2100-12-31T23:59:59Z", "Boundary remains stable while paused")
	clock.paused = false
	clock.rate = -1
	clock.advance(1)
	check(clock.utc_text() == "2100-12-31T23:59:58Z" and not clock.paused, "Can advance away from boundary")
	clock.set_utc("1900-01-01T00:00:01Z")
	clock.advance(1)
	check(clock.utc_text() == "1900-01-01T00:00:00Z" and clock.paused, "Exact lower boundary pauses")
	clock.paused = false
	clock.rate = 1
	before = clock.unix_seconds
	for invalid_delta in [INF, NAN, -1.0]:
		clock.advance(invalid_delta)
		check(clock.unix_seconds == before, "Invalid delta leaves clock intact")
	for invalid_rate in [INF, NAN]:
		clock.rate = invalid_rate
		clock.advance(1)
		check(clock.unix_seconds == before, "Invalid rate leaves clock intact")
	clock.rate = 1e308
	clock.advance(1e308)
	check(clock.unix_seconds == before, "Multiplication overflow leaves clock intact")
	clock.rate = 0
	clock.advance(1)
	check(clock.unix_seconds == before and not clock.paused, "Zero rate at boundary does not force pause")
	print("Clock regression failures: ", failures)
	quit(1 if failures else 0)
