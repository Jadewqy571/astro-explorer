extends Control
var labels: Array[Label] = []

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for title in ["北", "东", "南", "西"]:
		var label := Label.new()
		label.text = title
		label.add_theme_color_override("font_color", Color(0.7, 0.85, 1.0))
		label.add_theme_color_override("font_outline_color", Color.BLACK)
		label.add_theme_constant_override("outline_size", 4)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
		labels.append(label)

func update_view(camera: Camera3D, frame: Dictionary, enabled: bool) -> void:
	for label in labels:
		label.hide()
	if not enabled or frame.is_empty():
		return
	var axes: Array = [frame.north, frame.east, -frame.north, -frame.east]
	var sine: float = frame.horizon_sine
	var bounds := camera.get_viewport().get_visible_rect()
	for index in range(4):
		var ray: Vector3 = axes[index] * sqrt(1.0 - sine*sine) + frame.up*sine
		var point := camera.global_position + ray * 10.0
		if camera.is_position_behind(point):
			continue
		var screen := camera.unproject_position(point)
		var label := labels[index]
		label.position = screen - Vector2(label.size.x / 2.0, label.size.y + 4.0)
		if bounds.encloses(Rect2(label.position, label.size)):
			label.show()
