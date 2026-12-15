extends Control
const Obs = preload("res://astronomy/star_observation.gd")
const Search = preload("res://astronomy/catalog_search.gd")
const GROUPS = ["猎户座 · 主星", "大熊座 · 北斗七星", "夏季大三角 · 跨星座", "冬季大三角", "冬季六边形", "仙后座 · W 形"]
const PATHS = [[[27919,25273,25865,24378,27298,26662,27919],[25865,26246,26662]],[[53905,53754,57828,59592,53905],[59592,62757,65173,67088]],[[90979,97338,101767,90979]],[[32263,37173,27919,32263]],[[32263,37173,37718,24549,21368,24378,32263]],[[744,3172,4417,6672,8867]]]
const CENTERS = [26246,59592,90979,27919,27919,4417]
var app
var catalog := {}
var names := CheckButton.new()
var lines := CheckButton.new()
var group := OptionButton.new()
var first := {}
var result := Label.new()

func build(scene, tabs: TabContainer) -> void:
	app = scene
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for star in app.stars:
		if int(star.id) in Search.CHINESE:
			catalog[int(star.id)] = star
	var panel := VBoxContainer.new()
	panel.name = "识星"
	panel.add_theme_constant_override("separation", 12)
	tabs.add_child(panel)
	for title in GROUPS:
		group.add_item(title)
	panel.add_child(group)
	names.text = "标注中文亮星名"
	lines.text = "显示所选星群连线"
	panel.add_child(names)
	panel.add_child(lines)
	add_action(panel, "对准所选星群并显示连线", focus_group)
	var hint := Label.new()
	hint.text = "连线为辨认示意，不是星座边界。\n月面下方的星点不标注。\n\n测量两颗恒星的角距离\n先搜索第一颗恒星，再点击下方按钮。\n接着搜索另一颗恒星，或按 F 选星。"
	panel.add_child(hint)
	add_action(panel, "将当前恒星设为起点", set_first)
	add_action(panel, "清除测量", func(): first = {}; result.text = "")
	result.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(result)

func add_action(panel: Control, title: String, action: Callable) -> void:
	var button := Button.new()
	button.text = title
	button.pressed.connect(action)
	panel.add_child(button)

func focus_group() -> void:
	app.search_target("HYG %d" % CENTERS[group.selected])
	app.zoom_slider.value = 85 if group.selected >= 2 else 55
	names.button_pressed = true
	lines.button_pressed = true

func set_first() -> void:
	if app.selected_target.get("kind") != "star":
		first = {}
		result.text = "请先选中一颗恒星"
		return
	first = app.selected_target.star

func _process(_delta: float) -> void:
	if not first.is_empty():
		result.text = "起点 · " + first.name + "\n请选择第二颗恒星"
		if app.surface_mode and app.surface_frame.is_empty():
			result.text = "月面数据无效，测量暂停"
		elif app.selected_target.get("kind") == "star":
			var second: Dictionary = app.selected_target.star
			var a: Vector3 = Obs.observe(first, app.observer).direction
			var b: Vector3 = Obs.observe(second, app.observer).direction
			if a.is_zero_approx() or b.is_zero_approx():
				result.text = "目标方向未定义"
			elif first.id != second.id:
				result.text = "%s ↔ %s\n角距离 %.4f°" % [first.name, second.name, rad_to_deg(a.angle_to(b))]
	queue_redraw()

func _draw() -> void:
	if app == null or (not names.button_pressed and not lines.button_pressed):
		return
	if app.surface_mode and app.surface_frame.is_empty():
		return
	var points := {}
	var bounds := get_viewport_rect()
	for id in catalog:
		var observed := Obs.observe(catalog[id], app.observer)
		var ray: Vector3 = observed.direction
		if observed.magnitude > app.limit or ray.is_zero_approx() or app.camera.is_position_behind(ray):
			continue
		if app.surface_mode and ray.dot(app.surface_frame.up) < app.surface_frame.horizon_sine:
			continue
		var pos: Vector2 = app.camera.unproject_position(ray)
		if bounds.has_point(pos):
			points[id] = pos
	if lines.button_pressed:
		for path in PATHS[group.selected]:
			for i in range(1,path.size()):
				if points.has(path[i-1]) and points.has(path[i]):
					draw_line(points[path[i-1]], points[path[i]], Color(0.38,0.71,0.96,0.6),1.3,true)
	if names.button_pressed:
		var used := []
		for id in points:
			for offset in [Vector2(6,-19),Vector2(-58,2),Vector2(6,3),Vector2(-58,-20)]:
				var box := Rect2(points[id]+offset, Vector2(50,20))
				if not bounds.encloses(box) or box.end.x > app.tabs.position.x:
					continue
				var overlaps := false
				for other in used:
					if box.intersects(other):
						overlaps = true
				if not overlaps:
					used.append(box)
					draw_string(get_theme_default_font(),box.position+Vector2(0,16),Search.CHINESE[id],HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color(0.81,0.9,1))
					break

static func identify(id: int) -> String:
	for index in range(PATHS.size()):
		for path in PATHS[index]:
			if id in path:
				return Search.CHINESE[id] + " · " + GROUPS[index]
	return Search.CHINESE.get(id, "")
