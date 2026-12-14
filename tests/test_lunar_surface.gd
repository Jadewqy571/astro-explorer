extends SceneTree
const Lunar = preload("res://astronomy/lunar_surface.gd")
const Solar = preload("res://astronomy/solar_view.gd")
const Ephemeris = preload("res://astronomy/ephemeris.gd")
const Observation = preload("res://astronomy/star_observation.gd")
var failures := 0

func check(condition: bool, message: String) -> void:
	if not condition:
		push_error(message)
		failures += 1

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var lunar = Lunar.new()
	var ephemeris = Ephemeris.new()
	for reference in lunar.data.references:
		var frame: Dictionary = lunar.frame(reference.stamp, reference.lat, reference.lon)
		check(Solar.scene(Solar.subtract(frame.offset, reference.offset)).length() < 0.002, "Surface offset agrees with direct SPICE within 2 m")
		check(absf(frame.up.dot(frame.east)) < 0.000001 and absf(frame.up.dot(frame.north)) < 0.000001, "Local frame orthogonal")
		var moon: Array = ephemeris.position("moon_earth", reference.stamp)
		var earth: Array = ephemeris.position("earth_sun", reference.stamp)
		var vectors := {"earth": Solar.subtract([0,0,0], Solar.add(moon, frame.offset)), "sun": Solar.subtract([0,0,0], Solar.add(Solar.add(earth,moon), frame.offset))}
		for title in vectors:
			var angles := Lunar.horizontal(Solar.scene(vectors[title]), frame)
			var expected: Array = reference[title+"_horizontal"]
			check(absf(angles.x-expected[0]) < 0.001 and absf(wrapf(angles.y-expected[1],-180,180)) < 0.001, "Horizontal coordinates match SPICE reference within .001 degrees")
		var diameter := rad_to_deg(2*asin(6371.0/Solar.scene(vectors.earth).length()))
		check(absf(diameter-reference.earth_diameter_deg) < 0.00001, "Earth diameter matches direct SPICE")
	check(lunar.frame(lunar.data.start_unix-1,0,0).is_empty(), "Reject out-of-coverage date")
	check(lunar.frame(lunar.data.start_unix,91,0).is_empty(), "Reject invalid latitude")
	var hidden_star := {"position": [0,-1,-1], "mag": 1, "distance_known": false}
	check(Observation.pick([hidden_star],Vector3.ZERO,Vector3(-1,-1,0).normalized(),6.5,Vector3.UP,-0.001).is_empty(), "Ground-occluded star cannot be picked")
	for latitude in [-90,0,90]:
		var frame: Dictionary = lunar.frame(lunar.data.start_unix,latitude,0)
		check(is_finite(frame.north.x) and frame.north.length() > 0.99, "Pole frame remains finite")
	var app = load("res://main.tscn").instantiate()
	root.add_child(app)
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app.simulation_clock.paused = true
	app.enter_surface()
	app._process(0)
	check(app.surface_mode and app.ground.visible and not app.solar_renderer.bodies.Moon.visible, "Surface horizon replaces Moon disk")
	check(absf(Solar.scene(app.local_offset).length()-1737.402) < 0.001, "Surface mode avoids 10 km orbit clamp")
	app.look_surface("东")
	check((-app.camera.basis.z).dot(app.surface_frame.east) > 0.99999, "East button faces local east")
	app.day_buttons[1].pressed.emit()
	app._process(0)
	check((-app.camera.basis.z).dot(app.surface_frame.east) > 0.99999, "Local camera follows lunar rotation")
	app.search_target("地球")
	app._process(0)
	check(app.details.text.contains("高度角"), "Selected target reports local altitude")
	app.longitude_input.value = 180
	app.enter_surface()
	app.search_target("地球")
	app._process(0)
	check(app.details.text.contains("地平线下"), "Far-side Earth center is below horizon")
	app.simulation_clock.set_utc("2025-01-01T00:00:00Z")
	app._process(0)
	check(not app.ground.visible, "Invalid date hides horizon")
	app.simulation_clock.set_utc("2026-11-15T00:00:00Z")
	app._process(0)
	check(app.ground.visible, "Coverage recovery restores surface")
	for sample in [[-12.5,-80,"12.50°S / 80.00°W"], [45,80,"45.00°N / 80.00°E"], [0,0,"0.00° / 0.00° ·"]]:
		app.latitude_input.value = sample[0]
		app.longitude_input.value = sample[1]
		app.enter_surface()
		app._process(0)
		check(sample[2] in app.surface_info.text, "Surface panel displays correct hemisphere")
		check(app.latitude == sample[0] and app.longitude == sample[1], "Signed coordinates preserved")
	app.visit("Stars")
	app._process(0)
	check(not app.surface_mode and not app.ground.visible, "Leaving surface removes horizon")
	print("Lunar surface failures: ", failures)
	app.queue_free()
	quit(1 if failures else 0)
