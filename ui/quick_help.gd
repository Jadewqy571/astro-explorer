extends RefCounted
## Local onboarding preference. Written only on explicit acknowledgement.
static func should_open(path: String) -> bool:
	var config := ConfigFile.new()
	if config.load(path) != OK:
		return true
	var value: Variant = config.get_value("help", "acknowledged", false)
	return not value is bool or not value

static func acknowledge(path: String) -> Error:
	var config := ConfigFile.new()
	config.set_value("help", "acknowledged", true)
	return config.save(path)

static func coverage_text(start: float, end: float) -> String:
	return "%s 至 %s UTC" % [Time.get_datetime_string_from_unix_time(int(start)).replace("T", " "), Time.get_datetime_string_from_unix_time(int(end)).replace("T", " ")]

static func build(tabs: TabContainer, path: String, start: float, end: float) -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.name = "操作帮助"
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tabs.add_child(scroll)
	var panel := VBoxContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_constant_override("separation", 14)
	scroll.add_child(panel)
	var instructions := Label.new()
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	instructions.text = "欢迎来到 Astro Explorer\n\n第一次月面观星\n1. 在“观测控制”设置范围内的 UTC 日期。\n2. 打开“月面地点”，选择地点，点击进入。\n3. 点击“对准地球并查看高度角”。\n4. 在“观测书签”命名并保存，下次可以恢复。\n\n环顾与缩放\n左键拖动星空，松开停止。右键按住可连续环顾。\n滚轮：缩放视野。R：重新对准当前目标。\n\n移动与查询\n自由探索和近天体模式：按住右键时 WASD 移动，空格/Ctrl 升降。\n月面模式：固定地点，使用方位按钮环顾；更换地点请修改经纬度并重新进入。\nF：查询准星附近恒星；+/-：调整星等范围。\nEsc：释放鼠标。F1：随时打开本页。\n\n科学范围\n太阳系星历：{coverage}。恒星固定 J2000；月面为平均球面。对准目标不保证目标可见。"
	instructions.text = instructions.text.replace("{coverage}", coverage_text(start, end))
	panel.add_child(instructions)
	for index in range(3):
		var button := Button.new()
		button.text = ["打开观测控制", "打开月面地点", "打开观测书签"][index]
		button.pressed.connect(func(): tabs.current_tab = index)
		panel.add_child(button)
	var message := Label.new()
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	panel.add_child(message)
	var done := Button.new()
	done.name = "Acknowledge"
	done.text = "开始观测（下次不自动打开帮助）"
	done.pressed.connect(func():
		if acknowledge(path) == OK:
			tabs.current_tab = 0
		else:
			message.text = "无法保存引导设置，仍可使用上方入口观测。")
	panel.add_child(done)
	return scroll
