extends Node3D
var interface_layer: CanvasLayer
var immersive := false
var photo_requested := false
var photographing := false
var photo_dir := "user://photos"
var photo_result := ""
var guide = preload("res://ui/star_guide.gd").new()
const CameraOrientation = preload("res://ui/camera_orientation.gd")
const TargetStatus = preload("res://ui/target_status.gd")
const HorizonMarkers = preload("res://ui/horizon_markers.gd")
var horizon_markers: Control
var grid_toggle: CheckButton
var show_directions: CheckButton
const QuickHelp = preload("res://ui/quick_help.gd")
var onboarding_path := "user://onboarding.cfg"
var help_tab: ScrollContainer
const StarObservation = preload("res://astronomy/star_observation.gd")
const SimulationClock = preload("res://astronomy/simulation_clock.gd")
var simulation_clock = SimulationClock.new()
var time_label: Label
var time_input: LineEdit
var hour_buttons: Array[Button] = []
var lunar_demo: Button
var day_buttons: Array[Button] = []
var time_message: Label
var recover_date_button: Button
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
var observation_status: Label
var bookmark_delete_dialog: ConfirmationDialog
var pending_bookmarks: Array = []
var pending_bookmark_index := -1
var target_status: Label
var tracking_applied := false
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
const LunarSurface = preload("res://astronomy/lunar_surface.gd")
const BookmarkStore = preload("res://astronomy/bookmark_store.gd")
var lunar_surface = LunarSurface.new()
var surface_mode := false
var surface_frame: Dictionary = {}
var latitude := 0.0
var longitude := 0.0
var height_m := 2.0
var surface_rotation := Basis.IDENTITY
var ground: ColorRect
var latitude_input: SpinBox
var longitude_input: SpinBox
var height_input: SpinBox
var surface_info: Label
var bookmark_name: LineEdit
var bookmark_list: ItemList
var bookmark_message: Label
var bookmarks: Array = []
var bookmark_path := "user://observations.json"
var rates: OptionButton
var tabs: TabContainer
var help_label: Label
var surface_presets: OptionButton

var camera: Camera3D
var material: ShaderMaterial
var observer := Vector3.ZERO
var speed := 0.5
var captured := false
var dragging := false
var drag_pending := Vector2.ZERO
var drag_started := false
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
	interface_layer = layer
	add_child(layer)
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei", "Noto Sans CJK SC", "sans-serif"])
	var ground_layer := CanvasLayer.new()
	ground_layer.layer = 0
	add_child(ground_layer)
	ground = ColorRect.new()
	ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ground.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ground.material = ShaderMaterial.new()
	ground.material.shader = load("res://lunar_ground.gdshader")
	ground.hide()
	ground_layer.add_child(ground)
	var ui := Control.new()
	ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.theme = Theme.new()
	ui.theme.default_font = font
	ui.theme.default_font_size = 16
	layer.add_child(ui)
	horizon_markers = HorizonMarkers.new()
	ui.add_child(horizon_markers)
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
	observation_status = Label.new()
	observation_status.position = Vector2(24, 540)
	observation_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(observation_status)
	target_status = Label.new()
	target_status.position = Vector2(24, 510)
	target_status.size.x = 750
	target_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	target_status.mouse_filter = Control.MOUSE_FILTER_PASS
	ui.add_child(target_status)
	var help := Label.new()
	help_label = help
	help.text = "先选右侧观测入口，目标会自动居中放大\n滚轮：放大 / 缩小　左键拖动星空　右键环顾\n按住右键时 WASD 移动，空格 / Ctrl 升降　R：重新对准　F：查星"
	help.position = Vector2(24, 625)
	ui.add_child(help)
	var reticle := Label.new()
	reticle.text = "+"
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	ui.add_child(reticle)
	tabs = TabContainer.new()
	tabs.position = Vector2(806, 20)
	tabs.size = Vector2(450, 680)
	ui.add_child(tabs)
	var scroll := ScrollContainer.new()
	scroll.name = "观测控制"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var time_panel := VBoxContainer.new()
	scroll.add_child(time_panel)
	time_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	time_panel.custom_minimum_size.x = 420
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
	for direction in [-1, 1]:
		var hour := Button.new()
		hour.text = "前一小时" if direction < 0 else "后一小时"
		hour.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hour.pressed.connect(shift_hour.bind(direction))
		day_row.add_child(hour)
		hour_buttons.append(hour)
	time_panel.add_child(day_row)
	var photo := Button.new()
	photo.text = "无界面拍照 F12 · 沉浸模式 F10"
	photo.pressed.connect(func(): photo_requested = true)
	time_panel.add_child(photo)
	var folder := Button.new()
	folder.text = "打开照片文件夹"
	folder.pressed.connect(func():
		DirAccess.make_dir_recursive_absolute(photo_dir)
		OS.shell_open(ProjectSettings.globalize_path(photo_dir)))
	time_panel.add_child(folder)
	recover_date_button = Button.new()
	recover_date_button.text = "回到可用观测日期并暂停"
	recover_date_button.tooltip_text = "选择离当前时间最近的有效日期；月面使用星历与姿态的共同范围"
	recover_date_button.pressed.connect(recover_observation_date)
	time_panel.add_child(recover_date_button)
	pause_button = CheckButton.new()
	pause_button.text = "暂停时间"
	pause_button.toggled.connect(func(value: bool): simulation_clock.paused = value)
	time_panel.add_child(pause_button)
	rates = OptionButton.new()
	for value in [1, 60, 3600, 86400]:
		rates.add_item("时间流速 ×%d" % value, value)
	rates.item_selected.connect(func(index: int): simulation_clock.rate = rates.get_item_id(index))
	time_panel.add_child(rates)
	time_message = Label.new()
	time_message.text = "星历范围 2026-01-01 至 2028-01-01 UTC"
	time_panel.add_child(time_message)
	ephemeris_label = Label.new()
	time_panel.add_child(ephemeris_label)
	solar_status = Label.new()
	time_panel.add_child(solar_status)
	build_surface_controls()
	build_bookmark_controls()
	ui.add_child(guide)
	guide.build(self, tabs)
	help_tab = QuickHelp.build(tabs, onboarding_path, ephemeris.data.start_unix, ephemeris.data.end_unix)
	if QuickHelp.should_open(onboarding_path):
		tabs.current_tab = help_tab.get_index()
	if "--solar-check" in OS.get_cmdline_user_args():
		simulation_clock.set_utc("2026-11-15T00:00:00Z")
		time_input.text = simulation_clock.utc_text()
		simulation_clock.paused = true
		visit("Earth" if "--earth-check" in OS.get_cmdline_user_args() else "Moon")
		zoom_slider.value = 8
	if "--surface-check" in OS.get_cmdline_user_args():
		simulation_clock.set_utc("2026-11-15T00:00:00Z")
		simulation_clock.paused = true
		longitude_input.value = 80
		enter_surface()
		look_surface("西")
		tabs.current_tab = 1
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

func shift_hour(direction: int) -> void:
	var stamp: float = simulation_clock.unix_seconds + direction * 3600.0
	if direction not in [-1, 1] or stamp < SimulationClock.MIN_UNIX_SECONDS or stamp > SimulationClock.MAX_UNIX_SECONDS:
		time_message.text = "超出时钟范围，时间未改变"
		return
	simulation_clock.unix_seconds = stamp
	time_input.text = simulation_clock.utc_text()
	time_input.release_focus()
	time_message.text = "已移动一小时"
	_process(0)

func recover_observation_date() -> void:
	var start: float = ephemeris.data.start_unix
	var end: float = ephemeris.data.end_unix
	if surface_mode:
		start = maxf(start, lunar_surface.data.start_unix)
		end = minf(end, lunar_surface.data.end_unix)
	if not is_finite(start) or not is_finite(end) or start > end:
		time_message.text = "当前数据没有共同有效日期，观测保持原样"
		return
	start = maxf(start, SimulationClock.MIN_UNIX_SECONDS)
	end = minf(end, SimulationClock.MAX_UNIX_SECONDS)
	if start > end:
		time_message.text = "缓存日期超出程序支持的 1900–2100 年，观测保持原样"
		return
	simulation_clock.unix_seconds = clampf(simulation_clock.unix_seconds, start, end)
	simulation_clock.paused = true
	time_input.text = simulation_clock.utc_text()
	time_input.release_focus()
	release_mouse()
	_process(0)
	time_message.text = "已回到可用观测日期并暂停；时间倍率保持不变"

func set_travel_speed(index: int) -> void:
	local_speed = [10.0, 100.0, 1000.0][index]
	speed = [0.01, 0.1, 1.0][index]

func release_mouse() -> void:
	dragging = false
	captured = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func set_immersive(enabled: bool) -> void:
	immersive = enabled
	release_mouse()
	var focused := get_viewport().gui_get_focus_owner()
	if focused != null:
		focused.release_focus()
	interface_layer.visible = not immersive and not photographing

func capture_photo() -> void:
	photo_requested = false
	photographing = true
	interface_layer.hide()
	ground.material.set_shader_parameter("grid_enabled", false)
	var metadata := capture_bookmark("photo")
	metadata["utc"] = simulation_clock.utc_text()
	metadata["frame"] = "J2000 / local surface rotation when surface=true"
	await RenderingServer.frame_post_draw
	var pixels := get_viewport().get_texture().get_image()
	photographing = false
	interface_layer.visible = not immersive
	ground.material.set_shader_parameter("grid_enabled", grid_toggle.button_pressed and not immersive and not photographing)
	var base := photo_dir + "/" + str(int(Time.get_unix_time_from_system())) + "_" + str(Time.get_ticks_usec())
	var error := DirAccess.make_dir_recursive_absolute(photo_dir)
	if error == OK:
		error = pixels.save_png(base + ".png")
	if error == OK:
		var file := FileAccess.open(base + ".json", FileAccess.WRITE)
		if file != null:
			file.store_string(JSON.stringify(metadata, "  "))
			file.flush()
			error = file.get_error()
			file.close()
		else:
			error = FileAccess.get_open_error()
	photo_result = base if error == OK else ""
	time_message.text = "已保存照片和观测数据" if error == OK else "照片或观测数据保存失败 " + error_string(error)
	DisplayServer.window_set_title("Astro Explorer · " + time_message.text)

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F10 or (immersive and event.keycode == KEY_ESCAPE):
			set_immersive(not immersive)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_F12:
			if not photographing:
				photo_requested = true
			get_viewport().set_input_as_handled()
			return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F1:
		release_mouse()
		set_immersive(false)
		tabs.current_tab = help_tab.get_index()
		get_viewport().set_input_as_handled()
	# Only start on unhandled sky presses. Continue across panels until release.
	if dragging and event is InputEventMouseMotion:
		var movement := Vector2(event.relative)
		if not drag_started:
			drag_pending += movement
			if drag_pending.length() < 4.0:
				return
			drag_started = true
			movement = drag_pending
		var radians_per_pixel := 2.0 * tan(deg_to_rad(camera.fov) / 2.0) / get_viewport().get_visible_rect().size.y
		rotate_view(movement * radians_per_pixel)
		get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		dragging = false
	# Release even if the pointer is over a UI control.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and not event.pressed and captured:
		release_mouse()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		release_mouse()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			var focused := get_viewport().gui_get_focus_owner()
			if focused != null:
				focused.release_focus()
			if event.button_index == MOUSE_BUTTON_LEFT:
				dragging = not captured
				drag_pending = Vector2.ZERO
				drag_started = false
				return
			dragging = false
			captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_slider.value /= 1.15
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_slider.value *= 1.15
	if event is InputEventMouseMotion and captured:
		rotate_view(-event.relative * (0.002 * camera.fov / 70.0))
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				release_mouse()
			KEY_R: reset_observation()
			KEY_F: inspect_star()
			KEY_EQUAL, KEY_PLUS: limit = minf(limit + 0.5, 14)
			KEY_MINUS: limit = maxf(limit - 0.5, 0)

func rotate_view(angles: Vector2) -> void:
	tracking_button.button_pressed = false
	camera.rotate(surface_frame.up if surface_mode and not surface_frame.is_empty() else Vector3.UP, angles.x)
	camera.rotate_object_local(Vector3.RIGHT, angles.y)
	camera.basis = camera.basis.orthonormalized()
	if surface_mode and not surface_frame.is_empty():
		surface_rotation = local_surface_basis().inverse() * camera.basis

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
	observation_status.text = "UTC %s\n%s · 时间倍率 ×%d\n%s · 恒星固定 J2000" % [
		simulation_clock.utc_text(), "已暂停" if simulation_clock.paused else "时间运行中",
		int(simulation_clock.rate), "超出星历范围：太阳系天体已隐藏" if world_positions.is_empty() else "太阳系星历有效"]
	observation_status.modulate = Color(1.0, 0.75, 0.4) if world_positions.is_empty() else Color.WHITE
	if captured and not surface_mode:
		var movement := Vector3(axis(KEY_D, KEY_A), axis(KEY_SPACE, KEY_CTRL), axis(KEY_S, KEY_W))
		var direction := camera.basis * movement.limit_length()
		if anchor.is_empty():
			observer += direction * speed * minf(delta, 0.1)
		elif not world_positions.is_empty():
			var displacement := direction * local_speed * minf(delta, 0.1)
			local_offset = Solar.add(local_offset, [displacement.z, displacement.x, displacement.y])
	tracking_applied = false
	update_solar_view()
	if surface_mode and surface_frame.is_empty():
		observation_status.text = observation_status.text.replace("太阳系星历有效", "月球姿态无效：月面观测暂停")
		observation_status.modulate = Color(1.0, 0.75, 0.4)
	if not selected_target.is_empty():
		aim_result(selected_target, false)
	update_target_status()
	update_surface_overlay()
	horizon_markers.update_view(camera, surface_frame, surface_mode and show_directions.button_pressed)
	material.set_shader_parameter("observer_pc", observer)
	material.set_shader_parameter("limiting_magnitude", limit)
	hud.text = "星空探索\n%d 颗真实恒星 · HYG / J2000\n移动速度 %.2f pc/s · 视野 %.1f°" % [stars.size(), speed, camera.fov]
	if not anchor.is_empty():
		hud.text = "%s附近观测\n移动速度 %.0f km/s · 视野 %.1f°\n左键拖动星空 · 按 R 重新对准" % [BODY_NAMES[anchor], local_speed, camera.fov]
	if surface_mode:
		hud.text = "月面观星 · 固定地点\n纬度 %.2f° / 经度 %.2f° · 高度 %.1f m\n视野 %.1f° · 球面地平线" % [latitude, longitude, height_m, camera.fov]
		help_label.text = "月面模式：固定地点观测，随月球自转\n左键拖动星空 · 滚轮缩放 · 方位按钮查看东南西北\n换地点请打开“月面地点”；离开月面请选择观测入口"
	else:
		help_label.text = "先选右侧观测入口，目标会自动居中放大\n滚轮：放大 / 缩小　左键拖动星空　右键环顾\n按住右键时 WASD 移动，空格 / Ctrl 升降　R：重新对准　F：查星"

	if photo_requested and not photographing:
		capture_photo()

func update_target_status() -> void:
	target_status.text = TargetStatus.describe(selected_target, anchor, surface_mode, tracking_button.button_pressed, tracking_applied, BODY_NAMES)
	target_status.tooltip_text = target_status.text

func inspect_star() -> void:
	if surface_mode and surface_frame.is_empty():
		details.text = "月面数据无效，恒星查询暂停"
		return
	var horizon_up: Vector3 = surface_frame.up if surface_mode and not surface_frame.is_empty() else Vector3.ZERO
	var horizon_sine: float = surface_frame.horizon_sine if surface_mode and not surface_frame.is_empty() else -1.0
	var result := StarObservation.pick(stars, observer, -camera.basis.z, limit, horizon_up, horizon_sine)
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

	var identity: String = guide.identify(int(selected.id))
	if not identity.is_empty():
		details.text += "\n" + identity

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
	if surface_mode and surface_frame.is_empty():
		details.text = "月面数据无效，目标对准暂停"
		return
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
		var up: Vector3 = surface_frame.up if surface_mode and not surface_frame.is_empty() else Vector3.UP
		camera.look_at(direction, CameraOrientation.safe_up(direction, up))
		tracking_applied = true
		if surface_mode and not surface_frame.is_empty():
			surface_rotation = local_surface_basis().inverse() * camera.basis
	if surface_mode and not surface_frame.is_empty():
		var angles := LunarSurface.horizontal(direction, surface_frame)
		details.text += "\n高度角 %.2f° · 方位角 %.2f°" % [angles.x, angles.y]
		if direction.dot(surface_frame.up) < surface_frame.horizon_sine:
			details.text += "\n目标中心位于地平线下"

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
		surface_mode = false
		ground.hide()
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
	surface_mode = false
	ground.hide()
	anchor = title
	clear_target()
	var other := "Earth" if title == "Moon" else "Moon"
	var toward := Solar.scene(Solar.subtract(positions[other], positions[title])).normalized()
	var offset: Vector3 = toward * (Solar.RADII[title] + 500.0)
	local_offset = [float(offset.z), float(offset.x), float(offset.y)]
	camera.look_at(toward, CameraOrientation.safe_up(toward, Vector3.UP))
	zoom_slider.value = 8 if title == "Moon" else 2
	tracking_button.button_pressed = true
	details.text = ""

func reset_observation() -> void:
	if not selected_target.is_empty():
		aim_result(selected_target)
	elif surface_mode:
		surface_rotation = Basis.IDENTITY
		zoom_slider.value = 70
	else:
		visit("Stars" if anchor.is_empty() else anchor)

func update_solar_view() -> void:
	if world_positions.is_empty():
		solar_renderer.update_view({}, [])
		solar_status.text = "超出星历范围，天体已隐藏"
		surface_frame = {}
		ground.hide()
		return
	var observer_km: Array = [float(observer.z)*Solar.PC_KM, float(observer.x)*Solar.PC_KM, float(observer.y)*Solar.PC_KM]
	if surface_mode:
		surface_frame = lunar_surface.frame(simulation_clock.unix_seconds, latitude, longitude, height_m)
		if surface_frame.is_empty():
			solar_renderer.update_view({}, [])
			ground.hide()
			surface_info.text = "月球姿态超出范围，月面观测暂停"
			solar_status.text = "月面位置不可用，天体已隐藏"
			return
		local_offset = surface_frame.offset
		camera.basis = local_surface_basis() * surface_rotation
	if not anchor.is_empty():
		observer_km = Solar.add(world_positions[anchor], local_offset)
		# Keep the local observer outside all solid surfaces, including after time jumps.
		for title in world_positions:
			var relative := Solar.scene(Solar.subtract(observer_km, world_positions[title]))
			var minimum: float = Solar.RADII[title] + 10.0
			if not surface_mode and relative.length() < minimum:
				var normal := relative.normalized() if relative.length() > 0.0 else Vector3.UP
				var corrected := normal * minimum
				observer_km = Solar.add(world_positions[title], [float(corrected.z), float(corrected.x), float(corrected.y)])
		local_offset = Solar.subtract(observer_km, world_positions[anchor])
		observer = Solar.scene([observer_km[0]/Solar.PC_KM, observer_km[1]/Solar.PC_KM, observer_km[2]/Solar.PC_KM])
	var spin := TAU * fposmod(0.779057273264 + 1.0027378119113545 * ((simulation_clock.unix_seconds - 946728000.0) / 86400.0), 1.0)
	solar_renderer.bodies.Earth.material_override.set_shader_parameter("meridian", float(spin))
	var frame := lunar_surface.frame(simulation_clock.unix_seconds, 0, 0)
	solar_renderer.bodies.Moon.material_override.set_shader_parameter("oriented", not frame.is_empty())
	if not frame.is_empty():
		solar_renderer.bodies.Moon.material_override.set_shader_parameter("axes", Basis(frame.up, frame.east, frame.north))
	var geometry: Dictionary = solar_renderer.update_view(world_positions, observer_km, "Moon" if surface_mode else "")
	if not surface_mode and selected_target.is_empty() and not anchor.is_empty() and tracking_button.button_pressed:
		var target := "Earth" if anchor == "Moon" else "Moon"
		if geometry.has(target):
			camera.look_at(geometry[target].direction, CameraOrientation.safe_up(geometry[target].direction, Vector3.UP))
			tracking_applied = true
	solar_status.text = "天体视直径"
	for title in ["Earth", "Moon", "Sun"]:
		if geometry.has(title):
			solar_status.text += "\n%s  %.3f°" % [BODY_NAMES[title], geometry[title].angular_degrees]
func build_surface_controls() -> void:
	var panel := VBoxContainer.new()
	panel.name = "月面地点"
	panel.add_theme_constant_override("separation", 5)
	tabs.add_child(panel)
	var description := Label.new()
	description.text = "月球球面观测 · IAU_MOON\n纬度北正南负，经度东正西负\n月面模式固定地点；左键拖动星空、滚轮缩放"
	panel.add_child(description)
	lunar_demo = Button.new()
	lunar_demo.text = "月面看地球 · 2026-11-15 UTC（暂停）"
	lunar_demo.pressed.connect(start_lunar_demo)
	panel.add_child(lunar_demo)
	var presets := OptionButton.new()
	surface_presets = presets
	presets.add_item("选择预设地点，或输入自定义坐标")
	for title in ["近侧赤道（0°，0°）", "近侧东缘（0°，80°E）", "背面赤道（0°，180°）", "北纬 45°（45°N，0°）"]:
		presets.add_item(title)
	panel.add_child(presets)
	latitude_input = surface_number(panel, "纬度（度）", -90, 90, 0, 0.1)
	longitude_input = surface_number(panel, "经度（度）", -180, 180, 0, 0.1)
	height_input = surface_number(panel, "眼睛距平均球面高度（米）", 0, 10000, 2, 0.1)
	presets.item_selected.connect(func(index: int):
		if index == 0:
			return
		latitude_input.value = [0,0,0,45][index-1]
		longitude_input.value = [0,80,180,0][index-1]
		presets.select(index))
	latitude_input.value_changed.connect(func(_value: float): presets.select(0))
	longitude_input.value_changed.connect(func(_value: float): presets.select(0))
	var enter := Button.new()
	enter.text = "进入这个月面地点"
	enter.pressed.connect(enter_surface)
	panel.add_child(enter)
	var directions := HBoxContainer.new()
	for bearing in ["北", "东", "南", "西", "天顶"]:
		var button := Button.new()
		button.text = bearing
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.pressed.connect(look_surface.bind(bearing))
		directions.add_child(button)
	panel.add_child(directions)
	var earth_button := Button.new()
	earth_button.text = "对准地球并查看高度角"
	earth_button.pressed.connect(func(): search_target("地球"))
	panel.add_child(earth_button)
	surface_info = Label.new()
	show_directions = CheckButton.new()
	show_directions.text = "显示地平方向标记"
	show_directions.button_pressed = true
	var switches := HBoxContainer.new()
	panel.add_child(switches)
	switches.add_child(show_directions)
	grid_toggle = CheckButton.new()
	grid_toggle.text = "15° 地平网格"
	switches.add_child(grid_toggle)
	surface_info.text = "先选择地点，再点击进入\n采用平均球面，无山地与大气\n姿态与星历覆盖 2026-01 至 2028-01"
	panel.add_child(surface_info)

func surface_number(panel: Control, title: String, minimum: float, maximum: float, value: float, step: float) -> SpinBox:
	var label := Label.new()
	label.text = title
	panel.add_child(label)
	var input := SpinBox.new()
	input.min_value = minimum
	input.max_value = maximum
	input.step = step
	input.value = value
	panel.add_child(input)
	return input

func local_surface_basis() -> Basis:
	return Basis(surface_frame.east, surface_frame.up, -surface_frame.north).orthonormalized()

func start_lunar_demo() -> void:
	var stamp := Time.get_unix_time_from_datetime_string("2026-11-15T00:00:00")
	if Solar.positions(ephemeris, stamp).is_empty() or lunar_surface.frame(stamp, 0, 80).is_empty():
		time_message.text = "示例日期缺少星历或姿态数据"
		surface_info.text = time_message.text
		return
	simulation_clock.unix_seconds = stamp
	simulation_clock.paused = true
	time_input.text = simulation_clock.utc_text()
	latitude_input.value = 0
	longitude_input.value = 80
	height_input.value = 2
	surface_presets.select(2)
	enter_surface()
	search_target("地球")
	zoom_slider.value = 25
	_process(0)

func enter_surface() -> void:
	if Solar.positions(ephemeris, simulation_clock.unix_seconds).is_empty():
		surface_info.text = "日期超出位置星历范围，请先修改观测时间"
		return
	var next_frame := lunar_surface.frame(simulation_clock.unix_seconds, latitude_input.value, longitude_input.value, height_input.value)
	if next_frame.is_empty():
		surface_info.text = "日期超出覆盖范围，请先修改观测时间"
		return
	release_mouse()
	clear_target()
	latitude = latitude_input.value
	longitude = longitude_input.value
	height_m = height_input.value
	surface_mode = true
	surface_frame = next_frame
	anchor = "Moon"
	local_offset = next_frame.offset
	surface_rotation = Basis.IDENTITY.rotated(Vector3.RIGHT, deg_to_rad(15))
	tracking_button.button_pressed = false
	zoom_slider.value = 70
	world_positions = Solar.positions(ephemeris, simulation_clock.unix_seconds)
	update_solar_view()
	update_surface_overlay()

func look_surface(bearing: String) -> void:
	if not surface_mode or surface_frame.is_empty():
		surface_info.text = "请先进入月面地点"
		return
	tracking_button.button_pressed = false
	var direction: Vector3 = {"北":surface_frame.north,"东":surface_frame.east,"南":-surface_frame.north,"西":-surface_frame.east,"天顶":surface_frame.up}[bearing]
	camera.look_at(direction, surface_frame.north if bearing == "天顶" else surface_frame.up)
	surface_rotation = local_surface_basis().inverse() * camera.basis

func update_surface_overlay() -> void:
	ground.visible = surface_mode and not surface_frame.is_empty() and not world_positions.is_empty()
	if not ground.visible:
		if surface_mode and world_positions.is_empty():
			surface_info.text = "星历超出范围，请在观测控制页恢复日期"
		return
	ground.material.set_shader_parameter("grid_enabled", grid_toggle.button_pressed and not immersive and not photographing)
	ground.material.set_shader_parameter("east_direction", surface_frame.east)
	ground.material.set_shader_parameter("north_direction", surface_frame.north)
	ground.material.set_shader_parameter("camera_basis", camera.basis)
	ground.material.set_shader_parameter("up_direction", surface_frame.up)
	ground.material.set_shader_parameter("horizon_sine", surface_frame.horizon_sine)
	ground.material.set_shader_parameter("tangent_half_fov", tan(deg_to_rad(camera.fov) / 2))
	var size := get_viewport().get_visible_rect().size
	ground.material.set_shader_parameter("aspect", size.x / size.y)
	var angles := LunarSurface.horizontal(-camera.basis.z, surface_frame)
	surface_info.text = "月面 %.2f°%s / %.2f°%s · %.1f m\n朝向 %.1f°（北 0°，东 90°）\n仰角 %.1f° · 球面地平线 %.3f°\n平均球面，无山地；IAU_MOON 姿态" % [absf(latitude), "S" if latitude < 0 else ("N" if latitude > 0 else ""), absf(longitude), "W" if longitude < 0 else ("E" if longitude > 0 else ""), height_m, angles.y, angles.x, rad_to_deg(asin(surface_frame.horizon_sine))]
	for title in ["Earth", "Sun"]:
		var relative := Solar.scene(Solar.subtract(Solar.subtract(world_positions[title], world_positions.Moon), local_offset))
		var horizontal := LunarSurface.horizontal(relative, surface_frame)
		var radius := rad_to_deg(asin(float(Solar.RADII[title]) / relative.length()))
		var clearance := horizontal.x - rad_to_deg(asin(surface_frame.horizon_sine))
		var visibility := LunarSurface.disk_status(clearance, radius)
		surface_info.text += "\n%s 高度 %.2f° / 方位 %.2f° · %s" % [BODY_NAMES[title], horizontal.x, horizontal.y, visibility]
		if title == "Earth":
			var sunlight := Solar.scene(Solar.subtract(world_positions.Sun, world_positions.Earth))
			var fraction := LunarSurface.lit_fraction(sunlight, -relative)
			surface_info.text += "\n地球亮面占比约 %.1f%%（未计食）" % (100 * fraction)

func build_bookmark_controls() -> void:
	var panel := VBoxContainer.new()
	panel.name = "观测书签"
	panel.add_theme_constant_override("separation", 12)
	tabs.add_child(panel)
	var label := Label.new()
	label.text = "保存地点、时间、视角、目标和跟踪状态\n书签保存在本机，下次打开仍可恢复"
	panel.add_child(label)
	bookmark_name = LineEdit.new()
	bookmark_name.placeholder_text = "为这次观测起个名字"
	bookmark_name.max_length = 80
	panel.add_child(bookmark_name)
	var save := Button.new()
	save.text = "保存当前观测"
	save.pressed.connect(save_bookmark)
	panel.add_child(save)
	bookmark_list = ItemList.new()
	bookmark_list.custom_minimum_size = Vector2(400, 300)
	panel.add_child(bookmark_list)
	var restore := Button.new()
	restore.text = "恢复选中的观测"
	restore.pressed.connect(restore_selected_bookmark)
	panel.add_child(restore)
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	var rename := Button.new()
	rename.text = "用输入名称重命名"
	rename.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rename.pressed.connect(rename_selected_bookmark)
	actions.add_child(rename)
	var remove := Button.new()
	remove.text = "删除选中书签…"
	remove.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	remove.pressed.connect(request_delete_bookmark)
	actions.add_child(remove)
	bookmark_delete_dialog = ConfirmationDialog.new()
	bookmark_delete_dialog.title = "确认删除书签"
	bookmark_delete_dialog.ok_button_text = "删除"
	bookmark_delete_dialog.cancel_button_text = "取消"
	bookmark_delete_dialog.get_label().autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bookmark_delete_dialog.get_label().custom_minimum_size.x = 420
	bookmark_delete_dialog.confirmed.connect(confirm_delete_bookmark)
	bookmark_delete_dialog.canceled.connect(func(): pending_bookmark_index = -1; pending_bookmarks = [])
	panel.add_child(bookmark_delete_dialog)
	bookmark_message = Label.new()
	bookmark_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(bookmark_message)
	reload_bookmarks()

func reload_bookmarks() -> void:
	var result := BookmarkStore.read_file(bookmark_path)
	bookmark_list.clear()
	bookmarks = result.items
	if not result.ok:
		bookmark_message.text = "书签文件无法读取，已保留原文件"
		return
	for item in bookmarks:
		bookmark_list.add_item(item.name + " · " + Time.get_datetime_string_from_unix_time(int(item.stamp)))

func capture_bookmark(title: String) -> Dictionary:
	var rotation := surface_rotation.get_rotation_quaternion() if surface_mode else camera.basis.get_rotation_quaternion()
	return {"name": title, "stamp": simulation_clock.unix_seconds, "rate": simulation_clock.rate, "paused": simulation_clock.paused,
		"anchor": anchor, "observer": [float(observer.x),float(observer.y),float(observer.z)], "offset": local_offset.duplicate(),
		"rotation": [rotation.x,rotation.y,rotation.z,rotation.w], "fov": camera.fov, "limit": limit,
		"speed": speed, "local_speed": local_speed, "surface": surface_mode, "lat": latitude, "lon": longitude, "height": height_m,
		"tracking": tracking_button.button_pressed, "target_kind": selected_target.get("kind", ""),
		"target_name": selected_target.get("name", ""), "target_id": selected_target.get("star", {}).get("id", 0)}

func save_bookmark() -> void:
	var title := bookmark_name.text.strip_edges()
	if title.is_empty():
		bookmark_message.text = "请填写书签名称"
		return
	var stored := BookmarkStore.read_file(bookmark_path)
	if not stored.ok:
		bookmark_message.text = "书签文件无法读取，原文件已保留"
		return
	var items: Array = stored.items
	if BookmarkStore.name_exists(items, title):
		bookmark_message.text = "名称已存在，请换一个名称"
		return
	items.append(capture_bookmark(title))
	var error := BookmarkStore.write_file(bookmark_path, items)
	if error != OK:
		bookmark_message.text = "保存失败：" + error_string(error)
		return
	reload_bookmarks()
	bookmark_list.select(bookmarks.size()-1)
	bookmark_message.text = "已保存：" + title

func rename_selected_bookmark() -> void:
	var selected := bookmark_list.get_selected_items()
	if selected.is_empty():
		bookmark_message.text = "请先选择一个书签"
		return
	finish_bookmark_edit(BookmarkStore.edit_file(bookmark_path, bookmarks, selected[0], bookmark_name.text, false), "已重命名", selected[0])

func request_delete_bookmark() -> void:
	var selected := bookmark_list.get_selected_items()
	if selected.is_empty():
		bookmark_message.text = "请先选择一个书签"
		return
	release_mouse()
	pending_bookmarks = bookmarks.duplicate(true)
	pending_bookmark_index = selected[0]
	bookmark_delete_dialog.dialog_text = "删除“%s”？\n只删除这条书签，不改变当前观测。" % bookmarks[selected[0]].name
	bookmark_delete_dialog.popup_centered(Vector2i(500, 160))

func confirm_delete_bookmark() -> void:
	if pending_bookmark_index < 0:
		return
	var error := BookmarkStore.edit_file(bookmark_path, pending_bookmarks, pending_bookmark_index, "", true)
	pending_bookmark_index = -1
	pending_bookmarks = []
	finish_bookmark_edit(error, "已删除书签")

func finish_bookmark_edit(error: Error, success: String, selected: int = -1) -> void:
	if error == ERR_BUSY:
		reload_bookmarks()
		bookmark_message.text = "文件已被其他操作修改，已刷新；请重新选择书签"
	elif error == ERR_ALREADY_EXISTS:
		bookmark_message.text = "名称已存在，请换一个名称"
	elif error == ERR_INVALID_PARAMETER:
		bookmark_message.text = "请选择书签并填写 1–80 字的名称"
	elif error != OK:
		bookmark_message.text = "修改失败：" + error_string(error)
	else:
		reload_bookmarks()
		if selected >= 0 and selected < bookmarks.size():
			bookmark_list.select(selected)
		bookmark_message.text = success

func restore_selected_bookmark() -> void:
	var selected := bookmark_list.get_selected_items()
	if selected.is_empty():
		bookmark_message.text = "请先选择一个书签"
		return
	var current := BookmarkStore.read_file(bookmark_path)
	if not current.ok:
		bookmark_message.text = "书签文件无法读取，当前观测保持原样"
		return
	if current.items != bookmarks:
		reload_bookmarks()
		bookmark_message.text = "文件已被其他操作修改，已刷新；请重新选择书签"
		return
	restore_bookmark(bookmarks[selected[0]])

func restore_bookmark(item: Dictionary) -> bool:
	if not BookmarkStore.valid(item):
		bookmark_message.text = "书签内容无效，当前观测保持原样"
		return false
	if item.surface and lunar_surface.frame(item.stamp, item.lat, item.lon, item.height).is_empty():
		bookmark_message.text = "书签日期超出月球姿态范围，当前观测保持原样"
		return false
	if (item.surface or not item.anchor.is_empty() or item.target_kind == "body") and Solar.positions(ephemeris, item.stamp).is_empty():
		bookmark_message.text = "书签日期超出当前星历覆盖范围"
		return false
	var target: Dictionary = {}
	if item.target_kind == "star":
		var found := CatalogSearch.find(stars, "HYG %d" % item.target_id)
		if found.is_empty():
			bookmark_message.text = "书签中的恒星在当前目录中不存在"
			return false
		target = found[0]
	elif item.target_kind == "body":
		target = {"kind":"body", "name":item.target_name}
	release_mouse()
	simulation_clock.unix_seconds = item.stamp
	simulation_clock.rate = item.rate
	simulation_clock.paused = item.paused
	anchor = item.anchor
	observer = Vector3(item.observer[0],item.observer[1],item.observer[2])
	local_offset = item.offset.duplicate()
	surface_mode = item.surface
	latitude = item.lat
	longitude = item.lon
	height_m = item.height
	latitude_input.value = latitude
	longitude_input.value = longitude
	height_input.value = height_m
	var q: Array = item.rotation
	var basis := Basis(Quaternion(q[0],q[1],q[2],q[3]).normalized())
	surface_rotation = basis
	camera.basis = basis
	zoom_slider.value = item.fov
	limit = item.limit
	speed = item.speed
	local_speed = item.local_speed
	for index in range(3):
		if is_equal_approx(local_speed, [10.0,100.0,1000.0][index]):
			speed_choice.select(index)
	rates.select([1,60,3600,86400].find(int(item.rate)))
	tracking_button.button_pressed = item.tracking
	selected_target = target
	details.text = ""
	search_message.text = ""
	search_results.hide()
	time_input.text = simulation_clock.utc_text()
	_process(0)
	bookmark_message.text = "已恢复：" + item.name
	return true
