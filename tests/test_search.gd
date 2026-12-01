extends SceneTree
const Search = preload("res://astronomy/catalog_search.gd")
const Observation = preload("res://astronomy/star_observation.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.paused = true
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	check(Search.find(app.stars, "  sIrIuS ")[0].name == "Sirius", "Case-insensitive exact name")
	check(Search.find(app.stars, "天狼星")[0].star.id == 32263, "Chinese alias")
	check(Search.find(app.stars, "HYG 11734")[0].name == "Polaris", "Catalog ID")
	check(Search.find(app.stars, "").is_empty(), "Empty search")
	check(Search.find(app.stars, "zzzzzzzz").is_empty(), "Unknown search")
	check(Search.find(app.stars, "月球")[0].kind == "body", "Body alias")
	var duplicates := Search.find(app.stars, "p Eridani")
	check(duplicates.size() == 2, "Exact name preserves both real catalog components")
	check(duplicates[0].star.id == 7736 and duplicates[1].star.id == 118084, "Duplicate names have stable ID order")
	check(Search.find(app.stars, "HYG 118084").size() == 1, "Unique catalog ID remains unambiguous")
	app.search_target("p Eridani")
	check(app.search_results.visible and app.search_results.get_item_text(1).contains("118084"), "UI distinguishes same-name stars by ID")
	app.search_results.item_selected.emit(1)
	check(app.selected_target.star.id == 118084 and app.details.text.contains("118084"), "Second component can be selected and inspected")
	var sample := [{"name": "Pair B", "id": 3}, {"name": "Pair", "id": 2}, {"name": "Pair", "id": 1}]
	var exact := Search.find(sample, "pair")
	check(exact.size() == 2 and exact[0].star.id == 1, "Exact group takes precedence over partial match")
	app.visit("Moon")
	app._process(0)
	var before: Array = app.local_offset.duplicate()
	app.search_input.text = "北极星"
	app.search_input.text_submitted.emit(app.search_input.text)
	var star: Dictionary = Search.find(app.stars, "Polaris")[0].star
	var direction: Vector3 = Observation.observe(star, app.observer).direction
	check(direction.dot(-app.camera.basis.z) > 0.99999, "Search points camera at star")
	check(app.local_offset == before and app.anchor == "Moon", "Search preserves observer")
	check(app.tracking_button.button_pressed and app.selected_target.name == "Polaris", "Search tracks selected star")
	check(app.details.text.contains("Polaris"), "Search displays catalog details")
	app.search_target("地球")
	app._process(0)
	check(app.solar_renderer.bodies.Earth.position.normalized().dot(-app.camera.basis.z) > 0.99999, "Body search points at Earth")
	app.search_target("太阳")
	app.simulation_clock.set_utc("2026-11-22T00:00:00Z")
	app._process(0)
	check(app.solar_renderer.bodies.Sun.position.normalized().dot(-app.camera.basis.z) > 0.99999, "Date change follows searched Sun rather than default Earth")
	app.tracking_button.button_pressed = false
	app.camera.rotate_y(0.4)
	var manual_basis: Basis = app.camera.basis
	app._process(0)
	check(app.camera.basis == manual_basis, "Manual viewing leaves camera free")
	var offset: Array = app.local_offset.duplicate()
	app.reset_observation()
	check(app.local_offset == offset and app.selected_target.name == "Sun", "Reset recovers selected target without moving observer")
	app.visit("Stars")
	app.search_target("天狼星")
	app._process(0)
	var old_details: String = app.details.text
	app.observer += Vector3(1, 0, 0)
	app._process(0)
	check(app.details.text != old_details, "Star distance and magnitude refresh after movement")
	var sirius: Dictionary = Search.find(app.stars, "天狼星")[0].star
	check(Observation.observe(sirius, app.observer).direction.dot(-app.camera.basis.z) > 0.99999, "Star tracked after movement")
	app.search_target("zzzzzzzz")
	app._process(0)
	check(app.search_message.text.contains("未找到") and app.selected_target.name == "Sirius", "Live update preserves failed-search feedback and previous target")
	app.search_target("al")
	check(app.matches.size() > 1 and app.search_results.visible, "Ambiguous names offer choice")
	app.search_results.item_selected.emit(0)
	check(app.details.text.contains(app.matches[0].name), "Choice opens matching details")
	app.simulation_clock.set_utc("2025-01-01T00:00:00Z")
	var old_basis: Basis = app.camera.basis
	app.search_target("月球")
	check(app.camera.basis == old_basis and app.search_message.text.contains("超出"), "Unsupported ephemeris refuses navigation")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.visit("Moon")
	app.search_target("太阳")
	app.simulation_clock.set_utc("2025-01-01T00:00:00Z")
	app._process(0)
	check(app.details.text.contains("暂停") and app.selected_target.name == "Sun", "Expired coverage clears stale detail and remembers target")
	app.simulation_clock.set_utc("2026-11-16T00:00:00Z")
	app._process(0)
	check(app.details.text.contains("太阳") and app.solar_renderer.bodies.Sun.position.normalized().dot(-app.camera.basis.z) > 0.99999, "Coverage recovery resumes target")
	app.visit("Earth")
	check(app.selected_target.is_empty() and app.details.text.is_empty(), "Switching preset clears previous selection")
	print("Search regression failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
