extends RefCounted
## Pure presentation: does not move the camera or change tracking intent.
static func describe(selected_target: Dictionary, anchor: String, surface_mode: bool, tracking_requested: bool, tracking_applied: bool, body_names: Dictionary) -> String:
	var title := ""
	if not selected_target.is_empty():
		title = body_names[selected_target.name] if selected_target.kind == "body" else str(selected_target.name)
		if title.is_empty() and selected_target.kind == "star":
			title = "HYG %d" % selected_target.star.id
	elif not surface_mode and not anchor.is_empty():
		title = "地球" if anchor == "Moon" else "月球"
	var state := "未选择目标 · 可搜索天体"
	if not title.is_empty():
		if not tracking_requested:
			state = "自由环顾 · 按 R 恢复对准"
		elif tracking_applied:
			state = "持续对准（不代表目标可见）"
		else:
			state = "对准暂不可用：方向或星历无效"
	return state if title.is_empty() else "目标：%s · %s" % [title, state]
