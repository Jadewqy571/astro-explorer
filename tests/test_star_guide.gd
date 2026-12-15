extends SceneTree
func _initialize() -> void:
	run.call_deferred()
func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.tabs.current_tab = 3
	var guide = app.guide
	if guide.catalog.size() != 28:
		quit(1)
		return
	app.search_target("牛郎星")
	guide.set_first()
	app.search_target("织女星")
	guide._process(0)
	print(guide.result.text)
	if not "34.1952°" in guide.result.text:
		quit(1)
		return
	for index in range(3,6):
		guide.group.select(index)
		guide.focus_group()
		for path in guide.PATHS[index]:
			for id in path:
				if not guide.catalog.has(id):
					quit(1)
					return
	guide.group.select(0)
	guide.focus_group()
	await process_frame
	if "--preview" in OS.get_cmdline_user_args():
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("user://guide_preview.png")
	quit(0 if app.selected_target.star.id == 26246 and "猎户座" in app.details.text else 1)
