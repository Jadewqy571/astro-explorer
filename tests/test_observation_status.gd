extends SceneTree
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.simulation_clock.paused = true
	app._process(0)
	check("2026-11-15T00:00:00" in app.observation_status.text, "Status shows simulation date")
	check("已暂停" in app.observation_status.text and "星历有效" in app.observation_status.text, "Pause and coverage visible")
	app.simulation_clock.rate = 60
	app.simulation_clock.paused = false
	app._process(1)
	check("00:01:00" in app.observation_status.text and "×60" in app.observation_status.text and "时间运行中" in app.observation_status.text, "Status follows live clock and rate")
	app.simulation_clock.paused = true
	app.enter_surface()
	for index in range(app.tabs.get_tab_count()):
		app.tabs.current_tab = index
		app._process(0)
		check(app.observation_status.is_visible_in_tree(), "Status remains visible across tabs")
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app._process(0)
	check("超出星历范围" in app.observation_status.text and "恒星固定 J2000" in app.observation_status.text, "Invalid coverage does not claim stellar evolution")
	check(app.observation_status.modulate != Color.WHITE, "Invalid coverage highlighted")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app._process(0)
	check("星历有效" in app.observation_status.text and app.observation_status.modulate == Color.WHITE, "Coverage recovery clears warning")
	await process_frame
	check(app.observation_status.get_rect().end.y < app.help_label.position.y, "Status does not overlap help")
	check(app.observation_status.get_rect().end.x < app.tabs.position.x, "Status does not overlap controls")
	print("Observation status failures: ", failures)
	quit(failures)
