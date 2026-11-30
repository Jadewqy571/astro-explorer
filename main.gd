extends Node3D
const StarObservation = preload("res://astronomy/star_observation.gd")
const SimulationClock = preload("res://astronomy/simulation_clock.gd")
var simulation_clock = SimulationClock.new()
var time_label: Label
var time_input: LineEdit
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
	DisplayServer.window_set_title("Astro Explorer — HYG real stars")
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
	hud = Label.new()
	hud.position = Vector2(24, 20)
	hud.add_theme_font_size_override("font_size", 18)
	layer.add_child(hud)
	details = Label.new()
	details.position = Vector2(24, 160)
	layer.add_child(details)
	var help := Label.new()
	help.text = "Click: mouse look | Esc: release | WASD: fly | Space/Ctrl: rise/fall\nWheel: travel speed | R: Sun origin | F: inspect center star | +/-: magnitude limit\nJ2000 catalog snapshot | distances in parsecs | brightness/color approximated"
	help.position = Vector2(24, 625)
	layer.add_child(help)
	var reticle := Label.new()
	reticle.text = "+"
	reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	layer.add_child(reticle)
	var time_panel := VBoxContainer.new()
	time_panel.position = Vector2(800, 20)
	time_panel.custom_minimum_size.x = 450
	layer.add_child(time_panel)
	time_label = Label.new()
	time_panel.add_child(time_label)
	time_input = LineEdit.new()
	time_input.text = simulation_clock.utc_text()
	time_input.placeholder_text = "YYYY-MM-DDTHH:MM:SSZ"
	time_input.text_submitted.connect(apply_utc)
	time_panel.add_child(time_input)
	var apply := Button.new()
	apply.text = "Set UTC (1900–2100)"
	apply.pressed.connect(func(): apply_utc(time_input.text))
	time_panel.add_child(apply)
	pause_button = CheckButton.new()
	pause_button.text = "Pause simulation clock"
	pause_button.toggled.connect(func(value: bool): simulation_clock.paused = value)
	time_panel.add_child(pause_button)
	var rates := OptionButton.new()
	for value in [1, 60, 3600, 86400]:
		rates.add_item("Time speed ×%d" % value, value)
	rates.item_selected.connect(func(index: int): simulation_clock.rate = rates.get_item_id(index))
	time_panel.add_child(rates)
	time_message = Label.new()
	time_message.text = "Stars remain at catalog epoch J2000."
	time_panel.add_child(time_message)
	ephemeris_label = Label.new()
	time_panel.add_child(ephemeris_label)
	for title in ["Earth", "Moon", "Stars"]:
		var destination := Button.new()
		destination.text = "Near " + title if title != "Stars" else "Return to star exploration"
		destination.pressed.connect(visit.bind(title))
		time_panel.add_child(destination)
	var zoom_label := Label.new()
	zoom_label.text = "Field of view (degrees)"
	time_panel.add_child(zoom_label)
	var zoom := HSlider.new()
	zoom.min_value = 2
	zoom.max_value = 90
	zoom.value = camera.fov
	zoom.value_changed.connect(func(value: float): camera.fov = value)
	time_panel.add_child(zoom)
	solar_status = Label.new()
	time_panel.add_child(solar_status)
	if "--solar-check" in OS.get_cmdline_user_args():
		simulation_clock.set_utc("2026-11-15T00:00:00Z")
		time_input.text = simulation_clock.utc_text()
		simulation_clock.paused = true
		visit("Earth" if "--earth-check" in OS.get_cmdline_user_args() else "Moon")
		zoom.value = 8
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://preview.png")
		print("Preview saved to ", OS.get_user_data_dir())
		get_tree().quit()

func star_color(index: float) -> Color:
	return Color(0.65, 0.78, 1.0).lerp(Color(1.0, 0.65, 0.35), clampf((index + 0.3) / 2.3, 0, 1))

func apply_utc(value: String) -> void:
	if simulation_clock.set_utc(value):
		time_message.text = "UTC set. Stars remain at catalog epoch J2000."
		time_input.release_focus()
	else:
		time_message.text = "Enter valid UTC: YYYY-MM-DDTHH:MM:SSZ"

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 2, 100)
			local_speed = minf(local_speed * 2, 100000)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 2, 0.000001)
			local_speed = maxf(local_speed / 2, 0.1)
	if event is InputEventMouseMotion and captured:
		camera.rotate_y(-event.relative.x * 0.002)
		camera.rotate_object_local(Vector3.RIGHT, -event.relative.y * 0.002)
		camera.basis = camera.basis.orthonormalized()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				captured = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_R: visit("Stars")
			KEY_F: inspect_star()
			KEY_EQUAL, KEY_PLUS: limit = minf(limit + 0.5, 14)
			KEY_MINUS: limit = maxf(limit - 0.5, 0)

func axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _process(delta: float) -> void:
	simulation_clock.advance(delta)
	pause_button.set_pressed_no_signal(simulation_clock.paused)
	time_label.text = "Simulation UTC  " + simulation_clock.utc_text() + ("  [Paused]" if simulation_clock.paused else "")
	var moon: Array = ephemeris.position("moon_earth", simulation_clock.unix_seconds)
	if moon.is_empty():
		ephemeris_label.text = "Ephemeris outside cache coverage\n2026-11-01 to 2027-01-01 UTC"
	else:
		var earth: Array = ephemeris.position("earth_sun", simulation_clock.unix_seconds)
		ephemeris_label.text = "DE440s / J2000 geometric positions\nEarth–Moon: %.3f km\nSun–Earth: %.3f km" % [ephemeris.distance_km(moon), ephemeris.distance_km(earth)]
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
	material.set_shader_parameter("observer_pc", observer)
	material.set_shader_parameter("limiting_magnitude", limit)
	hud.text = "ASTRO EXPLORER  /  0.1\n%d real stars — HYG 4.1 / J2000\nDistance from Sun: %.3f pc   Speed: %.6f pc/s\nMagnitude limit: %.1f   FPS: %d" % [stars.size(), observer.length(), speed, limit, Engine.get_frames_per_second()]
	if not anchor.is_empty():
		hud.text = "ASTRO EXPLORER / SOLAR VIEW\n%d real stars — HYG 4.1 / J2000\nFollowing %s | Speed %.1f km/s\nMagnitude limit: %.1f   FPS: %d" % [stars.size(), anchor, local_speed, limit, Engine.get_frames_per_second()]

func inspect_star() -> void:
	var result := StarObservation.pick(stars, observer, -camera.basis.z, limit)
	if result.is_empty():
		details.text = "No visible catalog star within 2.56 degrees of center."
	else:
		var selected: Dictionary = result.star
		var observation: Dictionary = result.observation
		var distance_text := "Distance unavailable; fixed sky direction"
		if selected.distance_known:
			distance_text = "Observer distance: %.3f pc (catalog estimate)" % observation.distance
		details.text = "%s / HYG %d\nRA %.5f h  Dec %.5f deg\nCatalog V %.2f | Observed V %.2f\n%s" % [selected.name, selected.id, selected.ra_hours, selected.dec_degrees, selected.mag, observation.magnitude, distance_text]

func visit(title: String) -> void:
	if title == "Stars":
		anchor = ""
		observer = Vector3.ZERO
		return
	var positions := Solar.positions(ephemeris, simulation_clock.unix_seconds)
	if positions.is_empty():
		solar_status.text = "Select a date within ephemeris coverage."
		return
	anchor = title
	var other := "Earth" if title == "Moon" else "Moon"
	var toward := Solar.scene(Solar.subtract(positions[other], positions[title])).normalized()
	var offset: Vector3 = toward * (Solar.RADII[title] + 500.0)
	local_offset = [float(offset.z), float(offset.x), float(offset.y)]
	camera.look_at(toward, Vector3.UP)
	details.text = ""

func update_solar_view() -> void:
	if world_positions.is_empty():
		solar_renderer.update_view({}, [])
		solar_status.text = "Solar bodies hidden: outside cache coverage."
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
	solar_status.text = "Star exploration" if anchor.is_empty() else "Following %s | %.1f km/s" % [anchor, local_speed]
	for title in ["Earth", "Moon", "Sun"]:
		if geometry.has(title):
			solar_status.text += "\n%s diameter %.3f°" % [title, geometry[title].angular_degrees]
