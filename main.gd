extends Node3D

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
	add_child(camera)
	# Equatorial XYZ -> Godot (Y, Z, X), a right-handed cyclic permutation.
	camera.look_at(Vector3(0.966, -0.259, 0.0))
	var catalog = JSON.parse_string(FileAccess.get_file_as_string("res://data/stars.json"))
	stars = catalog.stars
	var mesh := ImmediateMesh.new()
	mesh.surface_begin(Mesh.PRIMITIVE_POINTS)
	for star in stars:
		mesh.surface_set_color(star_color(star.ci))
		mesh.surface_set_uv(Vector2(star.mag, 1.0 if star.distance_known else 0.0))
		mesh.surface_add_vertex(to_scene(star.position))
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
	if "--capture" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("user://preview.png")
		print("Preview saved to ", OS.get_user_data_dir())
		get_tree().quit()

func to_scene(values: Array) -> Vector3:
	return Vector3(values[1], values[2], values[0])

func star_color(index: float) -> Color:
	return Color(0.65, 0.78, 1.0).lerp(Color(1.0, 0.65, 0.35), clampf((index + 0.3) / 2.3, 0, 1))

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_LEFT:
			captured = true
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP:
			speed = minf(speed * 2, 100)
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			speed = maxf(speed / 2, 0.000001)
	if event is InputEventMouseMotion and captured:
		camera.rotate_y(-event.relative.x * 0.002)
		camera.rotate_object_local(Vector3.RIGHT, -event.relative.y * 0.002)
		camera.basis = camera.basis.orthonormalized()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE:
				captured = false
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_R: observer = Vector3.ZERO
			KEY_F: inspect_star()
			KEY_EQUAL, KEY_PLUS: limit = minf(limit + 0.5, 14)
			KEY_MINUS: limit = maxf(limit - 0.5, 0)

func axis(positive: Key, negative: Key) -> float:
	return float(Input.is_physical_key_pressed(positive)) - float(Input.is_physical_key_pressed(negative))

func _process(delta: float) -> void:
	if captured:
		var movement := Vector3(axis(KEY_D, KEY_A), axis(KEY_SPACE, KEY_CTRL), axis(KEY_S, KEY_W))
		observer += camera.basis * movement.limit_length() * speed * minf(delta, 0.1)
	material.set_shader_parameter("observer_pc", observer)
	material.set_shader_parameter("limiting_magnitude", limit)
	hud.text = "ASTRO EXPLORER  /  0.1\n%d real stars — HYG 4.1 / J2000\nDistance from Sun: %.3f pc   Speed: %.6f pc/s\nMagnitude limit: %.1f   FPS: %d" % [stars.size(), observer.length(), speed, limit, Engine.get_frames_per_second()]

func inspect_star() -> void:
	var best := 0.999
	var selected: Dictionary = {}
	var selected_distance := 0.0
	for star in stars:
		var relative := to_scene(star.position)
		if star.distance_known:
			relative -= observer
		var alignment := relative.normalized().dot(-camera.basis.z)
		if alignment > best:
			best = alignment
			selected = star
			selected_distance = relative.length()
	if selected.is_empty():
		details.text = "No catalog star within 2.56 degrees of center."
	else:
		var distance_text := "Distance unavailable; fixed sky direction"
		if selected.distance_known:
			distance_text = "Observer distance: %.3f pc (catalog estimate)" % selected_distance
		details.text = "%s / HYG %d\nRA %.5f h  Dec %.5f deg\nCatalog V magnitude %.2f\n%s" % [selected.name, selected.id, selected.ra_hours, selected.dec_degrees, selected.mag, distance_text]
