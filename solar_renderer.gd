extends Node3D
const Solar = preload("res://astronomy/solar_view.gd")
var bodies: Dictionary = {}

func _ready() -> void:
	var colors := {"Sun": Color(1, 0.94, 0.75), "Earth": Color(0.15, 0.45, 0.8), "Moon": Color(0.65, 0.63, 0.6)}
	for title in Solar.RADII:
		var body := MeshInstance3D.new()
		var sphere := SphereMesh.new()
		sphere.radius = 1.0
		sphere.height = 2.0
		sphere.radial_segments = 96
		sphere.rings = 48
		body.mesh = sphere
		var material := ShaderMaterial.new()
		material.shader = load("res://solar_body.gdshader")
		material.set_shader_parameter("body_color", colors[title])
		material.set_shader_parameter("luminous", title == "Sun")
		if title != "Sun":
			material.set_shader_parameter("earth", title == "Earth")
			var path := "res://data/" + str(title).to_lower() + ".jpg"
			if FileAccess.file_exists(path):
				var image := Image.load_from_file(path)
				if image != null:
					image.generate_mipmaps()
					material.set_shader_parameter("atlas", ImageTexture.create_from_image(image))
					material.set_shader_parameter("mapped", true)
		body.material_override = material
		add_child(body)
		bodies[title] = body

func update_view(positions: Dictionary, observer: Array, hidden_body: String = "") -> Dictionary:
	for body in bodies.values():
		body.hide()
	var visible_bodies: Array = []
	var geometry: Dictionary = {}
	for title in positions:
		if title == hidden_body:
			continue
		var item := Solar.geometry(positions[title], observer, Solar.RADII[title])
		if item.is_empty():
			continue
		item["title"] = title
		visible_bodies.append(item)
		geometry[title] = item
	visible_bodies.sort_custom(func(a, b): return a.distance < b.distance)
	# Angularly correct shells preserve front-to-back order for separated bodies.
	# Each farther shell starts beyond the previous sphere's far surface.
	var far_surface := 1.0
	for item in visible_bodies:
		var shell: float = (far_surface + 1.0) / (1.0 - item.ratio)
		var body: MeshInstance3D = bodies[item.title]
		body.position = item.direction * shell
		body.scale = Vector3.ONE * shell * item.ratio
		far_surface = shell * (1.0 + item.ratio)
		if item.title != "Sun":
			body.material_override.set_shader_parameter("sun_direction", -Solar.scene(positions[item.title]).normalized())
		body.show()
	# Keep all opaque bodies ahead of the stellar shell at radius 100.
	var factor := minf(1.0, 50.0 / far_surface)
	for body in bodies.values():
		body.position *= factor
		body.scale *= factor
	return geometry
