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
	check("未选择目标" in app.target_status.text, "Free exploration starts without a target")
	app.visit("Moon")
	app._process(0)
	check("目标：地球" in app.target_status.text and "持续对准" in app.target_status.text, "Preset reports implicit Earth target")
	var mouse := InputEventMouseButton.new()
	mouse.button_index = MOUSE_BUTTON_RIGHT
	mouse.pressed = true
	app._unhandled_input(mouse)
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(10, 0)
	app._unhandled_input(motion)
	app._process(0)
	check("自由环顾" in app.target_status.text, "Manual look interrupts tracking")
	app.reset_observation()
	app._process(0)
	check("持续对准" in app.target_status.text, "Reset restores preset tracking")
	app.simulation_clock.rate = 60
	app.simulation_clock.paused = false
	app._process(1)
	check("00:01:00" in app.observation_status.text and "×60" in app.observation_status.text and "时间运行中" in app.observation_status.text, "Status follows live clock and rate")
	app.simulation_clock.paused = true
	app.enter_surface()
	app._process(0)
	check("未选择目标" in app.target_status.text, "Surface entry clears implicit target")
	app.search_target("地球")
	app._process(0)
	check("目标：地球" in app.target_status.text and "不代表目标可见" in app.target_status.text, "Surface tracking does not claim visibility")
	for index in range(app.tabs.get_tab_count()):
		app.tabs.current_tab = index
		app._process(0)
		check(app.observation_status.is_visible_in_tree(), "Status remains visible across tabs")
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app._process(0)
	check("超出星历范围" in app.observation_status.text and "恒星固定 J2000" in app.observation_status.text, "Invalid coverage does not claim stellar evolution")
	check(app.observation_status.modulate != Color.WHITE, "Invalid coverage highlighted")
	check("对准暂不可用" in app.target_status.text and "目标：地球" in app.target_status.text, "Invalid date retains target without claiming tracking")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app._process(0)
	check("星历有效" in app.observation_status.text and app.observation_status.modulate == Color.WHITE, "Coverage recovery clears warning")
	check("持续对准" in app.target_status.text, "Tracking resumes after date recovery")
	app.visit("Stars")
	app.selected_target = {"kind": "body", "name": "Sun"}
	app.tracking_button.button_pressed = true
	app._process(0)
	check("对准暂不可用" in app.target_status.text, "Undefined direction inside Sun is not reported as tracking")
	app.search_target("Sirius")
	app._process(0)
	check("Sirius" in app.target_status.text and "持续对准" in app.target_status.text, "Stellar target tracked")
	app.simulation_clock.set_utc("2028-01-01T00:00:00Z")
	app._process(0)
	check("持续对准" in app.target_status.text, "Free stellar tracking does not require solar ephemeris")
	await process_frame
	check(app.observation_status.get_rect().end.y < app.help_label.position.y, "Status does not overlap help")
	check(app.observation_status.get_rect().end.x < app.tabs.position.x, "Status does not overlap controls")
	check(app.target_status.get_rect().end.y < app.observation_status.position.y, "Target status does not overlap clock")
	if "--capture-status" in OS.get_cmdline_user_args():
		app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
		app.longitude_input.value = 80
		app.enter_surface()
		app.search_target("地球")
		app.tabs.current_tab = 1
		app._process(0)
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://target_status_preview.png")
	print("Observation status failures: ", failures)
	quit(failures)
