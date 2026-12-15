extends RefCounted
const CHINESE := {27919:"参宿四",25273:"参宿五",25865:"参宿三",26246:"参宿二",26662:"参宿一",24378:"参宿七",27298:"参宿六",53905:"天枢",53754:"天璇",57828:"天玑",59592:"天权",62757:"玉衡",65173:"开阳",67088:"摇光",90979:"织女星",97338:"牛郎星",101767:"天津四",32263:"天狼星",11734:"北极星",37173:"南河三",37718:"北河三",24549:"五车二",21368:"毕宿五",744:"王良一",3172:"王良四",4417:"策",6672:"阁道三",8867:"阁道二"}
const ALIASES := {"天狼星": "Sirius", "北极星": "Polaris", "织女星": "Vega", "参宿四": "Betelgeuse", "太阳": "Sun", "地球": "Earth", "月球": "Moon"}

static func find(stars: Array, query: String) -> Array:
	var term := query.strip_edges()
	if term.is_empty():
		return []
	if not ALIASES.has(term) and CHINESE.find_key(term) != null:
		term = "HYG %d" % CHINESE.find_key(term)
	term = str(ALIASES.get(term, term)).to_lower()
	var matches: Array = []
	var exact_matches: Array = []
	for body in ["Sun", "Earth", "Moon"]:
		if body.to_lower() == term:
			return [{"kind": "body", "name": body}]
	for star in stars:
		var name: String = star.name
		if ("hyg " + str(int(star.id))) == term:
			return [{"kind": "star", "name": name, "star": star}]
		if name.to_lower() == term:
			exact_matches.append({"kind": "star", "name": name, "star": star})
		elif name.to_lower().contains(term):
			matches.append({"kind": "star", "name": name, "star": star})
	if not exact_matches.is_empty():
		exact_matches.sort_custom(func(a, b): return a.star.id < b.star.id)
		return exact_matches
	matches.sort_custom(func(a, b): return a.name.naturalnocasecmp_to(b.name) < 0)
	return matches
