extends SceneTree
const Clock = preload("res://astronomy/simulation_clock.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var clock = Clock.new()
	clock.set_utc("2000-02-28T12:34:56Z")
	clock.unix_seconds += 0.25
	clock.paused = true
	clock.rate = 3600
	var original: float = clock.unix_seconds
	check(clock.shift_day(1) and clock.utc_text() == "2000-02-29T12:34:56Z", "Leap day and time of day")
	check(clock.shift_day(-1) and clock.unix_seconds == original, "Round trip preserves fractional seconds")
	check(clock.paused and clock.rate == 3600, "Pause and multiplier unchanged")
	check(not clock.shift_day(0) and clock.unix_seconds == original, "Reject invalid step")
	clock.set_utc("2100-12-31T12:00:00Z")
	check(not clock.shift_day(1) and clock.utc_text() == "2100-12-31T12:00:00Z", "Upper boundary leaves state intact")
	clock.set_utc("1900-01-01T12:00:00Z")
	check(not clock.shift_day(-1) and clock.utc_text() == "1900-01-01T12:00:00Z", "Lower boundary leaves state intact")
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.set_utc("2026-11-30T12:34:56Z")
	app.simulation_clock.paused = true
	app.visit("Moon")
	app.search_target("太阳")
	app.day_buttons[1].pressed.emit()
	app._process(0)
	check(app.time_input.text == "2026-12-01T12:34:56Z", "Button crosses month and updates input")
	check(app.selected_target.name == "Sun" and app.solar_renderer.bodies.Sun.position.normalized().dot(-app.camera.basis.z) > 0.99999, "Day button retains target tracking")
	app.simulation_clock.set_utc("2027-01-01T12:00:00Z")
	app._process(0)
	check(not app.solar_renderer.bodies.Sun.visible, "Outside cache hides bodies")
	app.day_buttons[0].pressed.emit()
	app._process(0)
	check(app.solar_renderer.bodies.Sun.visible, "Previous day returns to cache coverage")
	print("Day navigation regression failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
