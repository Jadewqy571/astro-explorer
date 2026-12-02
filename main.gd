extends Node3D
const StarObservation = preload("res://astronomy/star_observation.gd")
const SimulationClock = preload("res://astronomy/simulation_clock.gd")
var simulation_clock = SimulationClock.new()
var time_label: Label
var time_input: LineEdit
var day_buttons: Array[Button] = []
var time_message: Label
var pause_button: CheckButton
const Ephemeris = preload("res://astronomy/ephemeris.gd")
var ephemeris = Ephemeris.new()
var ephemeris_label: Label
const Solar = preload("res://astronomy/solar_view.gd")
const SolarRenderer = preload("res://solar_renderer.gd")
var solar_renderer: Node3D
var anchor := ""
var local_offset: Array = [0.0, 0.0, 0.0]
var local_speed := 100.0
var solar_status: Label
var world_positions: Dictionary = {}
var zoom_slider: HSlider
var tracking_button: CheckButton
var speed_choice: OptionButton
const BODY_NAMES := {"Earth": "地球", "Moon": "月球", "Sun": "太阳"}
const CatalogSearch = preload("res://astronomy/catalog_search.gd")
var search_input: LineEdit
var search_results: OptionButton
var search_message: Label
var matches: Array = []
var selected_target: Dictionary = {}

var camera: Camera3D
var material: ShaderMaterial
var observer := Vector3.ZERO
var speed := 0.5
var captured := false
var hud: Label
var details: Label
var stars: Array
var limit := 6.5

func _ready() -> void:
	DisplayServer.window_set_title("Astro Explorer — 中文观测")
	camera = Camera3D.new()
	camera.far = 200.0
	camera.near = 0.00001
	add_child(camera)
	solar_renderer = SolarRenderer.new()
	add_child(solar_renderer)
	# Equatorial XYZ -> Godot (Y, Z, X), a right-handed cyclic permutation.
	camera.look_at(Vector3(0.966, -0.259, 0.0))
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/stars.json"))
	stars = catalog.stars
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_POINTS)
	for star in stars:
		mesh.surface_set_color(star_color(star.ci))
		mesh.surface_set_uv(Vector2(star.mag, 1.0 if star.distance_known else 0.0))
		mesh.surface_add_vertex(StarObservation.to_scene(star.position))
	mesh.surface_end()
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.custom_aabb = AABB(Vector3(-200, -200, -200), Vector3(400, 400, 400))
	material = ShaderMaterial.new()
	material.shader = load("res://stars.gdshader")
	instance.material_override = material
	add_child(instance)
	var layer := CanvasLayer.new()
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Theme.new()
	ui.theme.default_font = font
	ui.theme.default_font_size = 16
	layer.add_child(ui)
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 18)
	ui.add_child(hud)
	details = Label.new()
	details.position = Vector2(24, 228)
	ui.add_child(details)
	var search_row := HBoxContainer.new()
	search_row.position = Vector2(24, 112)
	ui.add_child(search_row)
	search_input = LineEdit.new()
	search_input.custom_minimum_size.x = 310
	search_input.placeholder_text = "天狼星 / 北极星 / 月球 / 英文名"
	search_input.text_submitted.connect(search_target)
	search_row.add_child(search_input)
	var search_button := Button.new()
	search_button.text = "搜索并对准"
	search_button.pressed.connect(func(): search_target(search_input.text))
	search_row.add_child(search_button)
	search_results = OptionButton.new()
	search_results.position = Vector2(24, 154)
	search_results.custom_minimum_size.x = 430
	search_results.item_selected.connect(func(index: int): aim_result(matches[index]))
	search_results.hide()
	ui.add_child(search_results)
	search_message = Label.new()
	search_message.position = Vector2(24, 195)
	ui.add_child(search_message)
	var help := Label.new()
	help.text = "先选右侧观测入口，目标会自动居中放大\n滚轮：放大 / 缩小　按住右键拖动：环顾　松开：操作面板\n按住右键时 WASD 移动，空格 / Ctrl 升降　R：重新对准　F：查星"
	help.position = Vector2(24, 625)
	ui.add_child(help)
	var reticle := Label.new()
	reticle.text = "+"
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ui.add_child(reticle)
	var time_panel := VBoxContainer.new()
	ui.add_child(time_panel)
	time_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	time_panel.position = Vector2(826, 20)
	time_panel.custom_minimum_size.x = 430
	time_panel.add_theme_constant_override("separation", 6)
	for title in ["Moon", "Earth", "Stars"]:
		var destination := Button.new()
		destination.text = {"Moon": "去月球附近，看地球", "Earth": "去地球附近，看月球", "Stars": "自由探索恒星"}[title]
		destination.custom_minimum_size.y = 36
		destination.pressed.connect(visit.bind(title))
		time_panel.add_child(destination)
	tracking_button = CheckButton.new()
	tracking_button.text = "持续对准目标（拖动视角后关闭）"
	time_panel.add_child(tracking_button)
	var reset_view := Button.new()
	reset_view.text = "找不到目标？重新对准并放大  ·  R"
	reset_view.pressed.connect(reset_observation)
	time_panel.add_child(reset_view)
	var zoom_label := Label.new()
	zoom_label.text = "放大 ← 视野 → 缩小（也可滚轮调整）"
	time_panel.add_child(zoom_label)
	zoom_slider = HSlider.new()
	zoom_slider.min_value = 2
	zoom_slider.max_value = 90
	zoom_slider.step = 0.1
	zoom_slider.value = camera.fov
	zoom_slider.value_changed.connect(func(value: float): camera.fov = value)
	time_panel.add_child(zoom_slider)
	speed_choice = OptionButton.new()
	for title in ["慢速移动", "常速移动", "快速移动"]:
		speed_choice.add_item(title)
	speed_choice.item_selected.connect(set_travel_speed)
	time_panel.add_child(speed_choice)
	set_travel_speed(0)
	time_label = Label.new()
	time_panel.add_child(time_label)
	time_input = LineEdit.new()
	time_input.text = simulation_clock.utc_text()
	time_input.placeholder_text = "YYYY-MM-DDTHH:MM:SSZ"
	time_input.text_submitted.connect(apply_utc)
	time_panel.add_child(time_input)
	var apply := Button.new()
	apply.text = "应用 UTC 日期（格式：年-月-日T时:分:秒Z）"
	apply.pressed.connect(func(): apply_utc(time_input.text))
	time_panel.add_child(apply)
	var day_row := HBoxContainer.new()
	for direction in [-1, 1]:
		var button := Button.new()
		button.text = "前一天" if direction == -1 else "后一天"
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.tooltip_text = "从当前模拟时间移动一天，保持时分秒、暂停与时间倍率"
		button.pressed.connect(shift_observation_day.bind(direction))
		day_row.add_child(button)
		day_buttons.append(button)
	time_panel.add_child(day_row)
	pause_button = CheckButton.new()
	pause_button.text = "暂停时间"
	pause_button.toggled.connect(func(value: bool): simulation_clock.paused = value)
	time_panel.add_child(pause_button)
	var rates := OptionButton.new()
	for value in [1, 60, 3600, 86400]:
		rates.add_item("时间流速 ×%d" % value, value)
	rates.item_selected.connect(func(index: int): simulation_clock.rate = rates.get_item_id(index))
	time_panel.add_child(rates)
	time_message = Label.new()
	time_message.text = "星历范围 2026-11-01 至 2027-01-01 UTC"
	time_panel.add_child(time_message)
	ephemeris_label = Label.new()
	time_panel.add_child(ephemeris_label)
	solar_status = Label.new()
	time_panel.add_child(solar_status)
	if "--solar-check" in OS.get_cmdline_user_args():
		simulation_clock.set_utc("2026-11-15T00:00:00Z")
		time_input.text = simulation_clock.utc_text()
		simulation_clock.paused = true
		visit("Earth" if "--earth-check" in OS.get_cmdline_user_args() else "Moon")
		zoom_slider.value = 8
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://preview.png")
		print("Preview saved to ", OS.get_user_data_dir())
		get_tree().quit()

func star_color(index: float) -> Color:
	return Color(0.65, 0.78, 1.0).lerp(Color(1.0, 0.65, 0.35), clampf((index + 0.3) / 2.3, 0, 1))

func apply_utc(value: String) -> void:
	if simulation_clock.set_utc(value):
		time_message.text = "日期已应用；恒星保持 J2000 目录位置"
		time_input.release_focus()
	else:
		time_message.text = "请输入有效 UTC，例如 2026-11-15T00:00:00Z"

func shift_observation_day(direction: int) -> void:
	if not simulation_clock.shift_day(direction):
		time_message.text = "日期移动超出 1900–2100 年范围"
		return
	time_input.text = simulation_clock.utc_text()
	time_input.release_focus()
	time_message.text = "已从当前模拟时间移动一天"

func set_travel_speed(index: int) -> void:
	local_speed = [10.0, 100.0, 1000.0][index]
	speed = [0.01, 0.1, 1.0][index]

func release_mouse() -> void:
	captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _input(event: InputEvent) -> void:
	# Release even if the pointer is over a UI control.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed:
		release_mouse()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_mouse()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null:
				focused.release_focus()
			captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_slider.value /= 1.15
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_slider.value *= 1.15
	if event is InputEventMouseMotion and captured:
		tracking_button.button_pressed = false
		var sensitivity := 0.002 * camera.fov / 70.0
		camera.rotate_y(-event.relative.x * sensitivity)
		camera.rotate_object_local(Vector3.RIGHT, -event.relative.y * sensitivity)
		camera.basis = camera.basis.orthonormalized()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				release_mouse()
			KEY_R: reset_observation()
			KEY_F: inspect_star()
			KEY_EQUAL, KEY_PLUS: limit = minf(limit + 0.5, 14)
			KEY_MINUS: limit = maxf(limit - 0.5, 0)

func axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _process(delta: float) -> void:
	simulation_clock.advance(delta)
	pause_button.set_pressed_no_signal(simulation_clock.paused)
	time_label.text = "UTC " + simulation_clock.utc_text() + ("  已暂停" if simulation_clock.paused else "")
	var moon: Array = ephemeris.position("moon_earth", simulation_clock.unix_seconds)
	if moon.is_empty():
		ephemeris_label.text = "日期超出星历范围，请修改 UTC 日期"
	else:
		var earth: Array = ephemeris.position("earth_sun", simulation_clock.unix_seconds)
		ephemeris_label.text = "地月距离 %.0f km · 日地距离 %.0f km" % [ephemeris.distance_km(moon), ephemeris.distance_km(earth)]
	world_positions = Solar.positions(ephemeris, simulation_clock.unix_seconds)
	if captured:
		var movement := Vector3(axis(KEY_D, KEY_A), axis(KEY_SPACE, KEY_CTRL), axis(KEY_S, KEY_W))
		var direction := camera.basis * movement.limit_length()
		if anchor.is_empty():
			observer += direction * speed * minf(delta, 0.1)
		elif not world_positions.is_empty():
			var displacement := direction * local_speed * minf(delta, 0.1)
			local_offset = Solar.add(local_offset, [displacement.z, displacement.x, displacement.y])
	update_solar_view()
	if not selected_target.is_empty():
		aim_result(selected_target, false)
	material.set_shader_parameter("observer_pc", observer)
	material.set_shader_parameter("limiting_magnitude", limit)
	hud.text = "星空探索\n%d 颗真实恒星 · HYG / J2000\n移动速度 %.2f pc/s · 视野 %.1f°" % [stars.size(), speed, camera.fov]
	if not anchor.is_empty():
		hud.text = "%s附近观测\n移动速度 %.0f km/s · 视野 %.1f°\n%s" % [BODY_NAMES[anchor], local_speed, camera.fov, "目标保持居中" if tracking_button.button_pressed else "自由环顾 · 按 R 找回目标"]

func inspect_star() -> void:
	var result := StarObservation.pick(stars, observer, -camera.basis.z, limit)
	if result.is_empty():
		details.text = "准星附近 2.56° 内没有满足亮度条件的恒星"
	else:
		selected_target = {"kind": "star", "name": result.star.name, "star": result.star}
		show_star(result.star, result.observation)

func show_star(selected: Dictionary, observation: Dictionary) -> void:
	var distance_text := "距离未知，保持目录方向"
	if selected.distance_known:
		distance_text = "距观察者 %.3f pc（目录估计）" % observation.distance
	details.text = "%s / HYG %d\n赤经 %.5f h · 赤纬 %.5f°\n目录星等 %.2f · 当前星等 %.2f\n%s" % [selected.name, selected.id, selected.ra_hours, selected.dec_degrees, selected.mag, observation.magnitude, distance_text]

func search_target(query: String) -> void:
	matches = CatalogSearch.find(stars, query)
	search_results.clear()
	search_results.visible = matches.size() > 1
	if matches.is_empty():
		search_message.text = "未找到目标，请输入英文名或 HYG 编号"
		return
	for result in matches:
		var title: String = result.name
		if result.kind == "star":
			title += " · HYG %d" % result.star.id
		search_results.add_item(title)
	if matches.size() == 1:
		aim_result(matches[0])
	else:
		search_results.add_item("请选择目标（%d 个结果）" % matches.size())
		search_results.select(matches.size())
		search_results.set_item_disabled(matches.size(), true)
		search_message.text = "找到多个结果，请从下拉框选择"

func aim_result(result: Dictionary, initial: bool = true) -> void:
	if not initial and not anchor.is_empty() and world_positions.is_empty():
		details.text = "日期超出星历范围，目标资料暂停更新"
		return
	var direction: Vector3
	if result.kind == "star":
		var observation := StarObservation.observe(result.star, observer)
		direction = observation.direction
		if direction.is_zero_approx():
			if initial:
				search_message.text = "观察者与目标重合，请先移动"
			if not initial:
				details.text = "目标方向未定义"
			return
		show_star(result.star, observation)
		if initial:
			limit = maxf(limit, minf(14.0, observation.magnitude + 0.1))
			zoom_slider.value = 20
		if initial:
			search_message.text = "当前目标：%s · 资料实时更新" % result.name
		if observation.magnitude > limit:
			details.text += "\n当前亮度低于显示范围"
	else:
		var positions := Solar.positions(ephemeris, simulation_clock.unix_seconds)
		if positions.is_empty():
			if initial:
				search_message.text = "该日期超出太阳系星历范围"
			if not initial:
				details.text = "目标资料暂停更新，返回覆盖范围后恢复"
			return
		var observer_km: Array = [float(observer.z)*Solar.PC_KM, float(observer.x)*Solar.PC_KM, float(observer.y)*Solar.PC_KM]
		if not anchor.is_empty():
			observer_km = Solar.add(positions[anchor], local_offset)
		var geometry := Solar.geometry(positions[result.name], observer_km, Solar.RADII[result.name])
		if geometry.is_empty():
			if initial:
				search_message.text = "位于目标内部，请先选择右侧观测入口"
			if not initial:
				details.text = "目标方向未定义"
			return
		direction = geometry.direction
		if initial:
			zoom_slider.value = clampf(geometry.angular_degrees * 4, 2, 90)
		details.text = "%s\n距中心 %.0f km\n视直径 %.3f°\nDE440s · J2000 几何位置" % [BODY_NAMES[result.name], geometry.distance, geometry.angular_degrees]
		if initial:
			search_message.text = "当前目标：%s · 资料实时更新" % BODY_NAMES[result.name]
	if initial:
		selected_target = result
		release_mouse()
		search_input.release_focus()
		tracking_button.button_pressed = true
	if tracking_button.button_pressed:
		camera.look_at(direction, Vector3.RIGHT if absf(direction.dot(Vector3.UP)) > 0.999 else Vector3.UP)

func clear_target() -> void:
	selected_target = {}
	details.text = ""
	search_message.text = ""
	search_results.hide()

func visit(title: String) -> void:
	release_mouse()
	speed_choice.select(0)
	set_travel_speed(0)
	if title == "Stars":
		clear_target()
		anchor = ""
		observer = Vector3.ZERO
		tracking_button.button_pressed = false
		zoom_slider.value = 70
		camera.look_at(Vector3(0.966, -0.259, 0.0))
		return
	var positions := Solar.positions(ephemeris, simulation_clock.unix_seconds)
	if positions.is_empty():
		solar_status.text = "请先设置星历范围内的日期"
		return
	anchor = title
	clear_target()
	var other := "Earth" if title == "Moon" else "Moon"
	var toward := Solar.scene(Solar.subtract(positions[other], positions[title])).normalized()
	var offset: Vector3 = toward * (Solar.RADII[title] + 500.0)
	local_offset = [float(offset.z), float(offset.x), float(offset.y)]
	camera.look_at(toward, Vector3.UP)
	zoom_slider.value = 8 if title == "Moon" else 2
	tracking_button.button_pressed = true
	details.text = ""

func reset_observation() -> void:
	if not selected_target.is_empty():
		aim_result(selected_target)
	else:
		visit("Stars" if anchor.is_empty() else anchor)

func update_solar_view() -> void:
	if world_positions.is_empty():
		solar_renderer.update_view({}, [])
		solar_status.text = "超出星历范围，天体已隐藏"
		return
	var observer_km: Array = [float(observer.z)*Solar.PC_KM, float(observer.x)*Solar.PC_KM, float(observer.y)*Solar.PC_KM]
	if not anchor.is_empty():
		observer_km = Solar.add(world_positions[anchor], local_offset)
		# Keep the local observer outside all solid surfaces, including after time jumps.
		for title in world_positions:
			var relative := Solar.scene(Solar.subtract(observer_km, world_positions[title]))
			var minimum: float = Solar.RADII[title] + 10.0
			if relative.length() < minimum:
				var normal := relative.normalized() if relative.length() > 0.0 else Vector3.UP
				var corrected := normal * minimum
				observer_km = Solar.add(world_positions[title], [float(corrected.z), float(corrected.x), float(corrected.y)])
		local_offset = Solar.subtract(observer_km, world_positions[anchor])
		observer = Solar.scene([observer_km[0]/Solar.PC_KM, observer_km[1]/Solar.PC_KM, observer_km[2]/Solar.PC_KM])
	var geometry: Dictionary = solar_renderer.update_view(world_positions, observer_km)
	if selected_target.is_empty() and not anchor.is_empty() and tracking_button.button_pressed:
		var target := "Earth" if anchor == "Moon" else "Moon"
		if geometry.has(target):
			camera.look_at(geometry[target].direction, Vector3.UP)
	solar_status.text = "天体视直径"
	for title in ["Earth", "Moon", "Sun"]:
		if geometry.has(title):
			solar_status.text += "\n%s  %.3f°" % [BODY_NAMES[title], geometry[title].angular_degrees]
