extends RefCounted
const ALIASES := {"天狼星": "Sirius", "北极星": "Polaris", "织女星": "Vega", "参宿四": "Betelgeuse", "太阳": "Sun", "地球": "Earth", "月球": "Moon"}

static func find(stars: Array, query: String) -> Array:
	var term := query.strip_edges()
	if term.is_empty():
		return []
	term = str(ALIASES.get(term, term)).to_lower()
	var matches: Array = []
	for body in ["Sun", "Earth", "Moon"]:
		if body.to_lower() == term:
			return [{"kind": "body", "name": body}]
	for star in stars:
		var name: String = star.name
		if name.to_lower() == term or ("hyg " + str(int(star.id))) == term:
			return [{"kind": "star", "name": name, "star": star}]
		if name.to_lower().contains(term):
			matches.append({"kind": "star", "name": name, "star": star})
	matches.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	return matches
