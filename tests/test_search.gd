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
	app.visit("Moon")
	app._process(0)
	var before: Array = app.local_offset.duplicate()
	app.search_input.text = "北极星"
	app.search_input.text_submitted.emit(app.search_input.text)
	var star: Dictionary = Search.find(app.stars, "Polaris")[0].star
	var direction: Vector3 = Observation.observe(star, app.observer).direction
	check(direction.dot(-app.camera.basis.z) > 0.99999, "Search points camera at star")
	check(app.local_offset == before and app.anchor == "Moon", "Search preserves observer")
	check(not app.tracking_button.button_pressed, "Anchor tracking cannot override search")
	check(app.details.text.contains("Polaris"), "Search displays catalog details")
	app.search_target("地球")
	app._process(0)
	check(app.solar_renderer.bodies.Earth.position.normalized().dot(-app.camera.basis.z) > 0.99999, "Body search points at Earth")
	app.search_target("al")
	check(app.matches.size() > 1 and app.search_results.visible, "Ambiguous names offer choice")
	app.search_results.item_selected.emit(0)
	check(app.details.text.contains(app.matches[0].name), "Choice opens matching details")
	app.simulation_clock.set_utc("2025-01-01T00:00:00Z")
	var old_basis: Basis = app.camera.basis
	app.search_target("月球")
	check(app.camera.basis == old_basis and app.search_message.text.contains("超出"), "Unsupported ephemeris refuses navigation")
	print("Search regression failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
